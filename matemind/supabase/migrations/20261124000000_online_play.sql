-- MateMind online play: players, friends, games, reactions and push.
--
-- Who can do what is decided here, never by the app:
--   * Tables are read-only for players (row level security). Every change
--     goes through a function below that checks the caller.
--   * Moves are checked for legality by the `game` edge function, which then
--     calls apply_move (server only). The clock is kept by the database.
--   * Push notifications: functions queue rows in notification_outbox and
--     kick the `push` edge function, which sends them through Firebase.

create extension if not exists pg_net with schema extensions;
create extension if not exists pg_cron with schema pg_catalog;

-- ---------------------------------------------------------------- players

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null
    constraint username_format check (username ~ '^[A-Za-z0-9_]{3,20}$'),
  rating int not null default 1200,
  games int not null default 0,
  wins int not null default 0,
  losses int not null default 0,
  draws int not null default 0,
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create unique index profiles_username_key on public.profiles (lower(username));

alter table public.profiles enable row level security;

create policy "players can see players" on public.profiles
  for select to authenticated using (true);

-- A new account gets the username it signed up with, or player_xxxxxxxx if
-- that name is missing, invalid or was taken a moment ago.
create function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_name text := new.raw_user_meta_data ->> 'username';
begin
  if v_name is null
     or v_name !~ '^[A-Za-z0-9_]{3,20}$'
     or exists (select 1 from public.profiles p
                where lower(p.username) = lower(v_name)) then
    v_name := 'player_' || substr(replace(new.id::text, '-', ''), 1, 8);
  end if;
  insert into public.profiles (id, username) values (new.id, v_name);
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create function public.username_available(p_name text)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select p_name ~ '^[A-Za-z0-9_]{3,20}$'
     and not exists (select 1 from public.profiles p
                     where lower(p.username) = lower(p_name));
$$;

-- Returns 'ok', 'invalid' or 'taken'.
create function public.set_username(p_name text)
returns text
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not signed in';
  end if;
  if p_name !~ '^[A-Za-z0-9_]{3,20}$' then
    return 'invalid';
  end if;
  if exists (select 1 from public.profiles p
             where lower(p.username) = lower(p_name) and p.id <> auth.uid()) then
    return 'taken';
  end if;
  update public.profiles set username = p_name where id = auth.uid();
  return 'ok';
exception when unique_violation then
  return 'taken';
end;
$$;

-- Called while the app is open so friends can see who is online.
create function public.touch_presence()
returns void
language sql security definer set search_path = ''
as $$
  update public.profiles set last_seen_at = now() where id = auth.uid();
$$;

-- Google Play requires apps with accounts to offer deletion in the app.
-- Profiles, friendships, games and tokens go with the account (cascade).
create function public.delete_my_account()
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not signed in';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

create function public.name_of(p_user uuid)
returns text
language sql stable security definer set search_path = ''
as $$
  select coalesce((select username from public.profiles where id = p_user),
                  'Someone');
$$;

-- ---------------------------------------------------------------- push

create table public.device_tokens (
  token text primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  platform text not null default 'android',
  updated_at timestamptz not null default now()
);

create table public.notification_outbox (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  game_id uuid,
  kind text not null,
  title text not null,
  body text not null,
  created_at timestamptz not null default now()
);

-- Server-only settings. The push secret is made inside the database, so it
-- never appears in source control.
create table public.internal_settings (
  key text primary key,
  value text not null
);

alter table public.device_tokens enable row level security;
alter table public.notification_outbox enable row level security;
alter table public.internal_settings enable row level security;
revoke all on public.device_tokens, public.notification_outbox,
  public.internal_settings from anon, authenticated;

insert into public.internal_settings (key, value) values
  ('push_url', 'https://yezwrgqoiohavcvxgtaw.supabase.co/functions/v1/push'),
  ('push_secret', encode(extensions.gen_random_bytes(24), 'hex'));

create function public.register_device_token(p_token text, p_platform text)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null or p_token is null or length(p_token) > 4096 then
    return;
  end if;
  insert into public.device_tokens (token, user_id, platform, updated_at)
  values (p_token, auth.uid(), coalesce(p_platform, 'android'), now())
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform,
        updated_at = now();
end;
$$;

create function public.unregister_device_token(p_token text)
returns void
language sql security definer set search_path = ''
as $$
  delete from public.device_tokens
  where token = p_token and user_id = auth.uid();
$$;

-- Asks the push function to deliver the outbox. Never raises: a push outage
-- must not stop a game.
create function public.kick_push()
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_url text;
  v_secret text;
begin
  select value into v_url from public.internal_settings where key = 'push_url';
  select value into v_secret from public.internal_settings where key = 'push_secret';
  perform net.http_post(
    url := v_url,
    body := '{}'::jsonb,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-secret', v_secret
    ),
    timeout_milliseconds := 30000
  );
exception when others then
  null;
end;
$$;

create function public.notify_user(
  p_user uuid,
  p_kind text,
  p_game uuid,
  p_title text,
  p_body text
)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if p_user is null then
    return;
  end if;
  insert into public.notification_outbox (user_id, game_id, kind, title, body)
  values (p_user, p_game, p_kind, p_title, p_body);
  perform public.kick_push();
end;
$$;

-- Hands pending notifications (with each user's device tokens) to the push
-- function and removes them in the same statement, so two overlapping runs
-- never send the same one twice.
create function public.claim_notifications(p_limit int default 200)
returns table (
  id bigint,
  user_id uuid,
  game_id uuid,
  kind text,
  title text,
  body text,
  tokens text[]
)
language sql security definer set search_path = ''
as $$
  with claimed as (
    delete from public.notification_outbox o
    where o.id in (
      select q.id from public.notification_outbox q
      order by q.id
      limit p_limit
      for update skip locked
    )
    returning o.*
  )
  select c.id, c.user_id, c.game_id, c.kind, c.title, c.body,
         coalesce(
           (select array_agg(d.token) from public.device_tokens d
            where d.user_id = c.user_id),
           '{}'::text[])
  from claimed c;
$$;

-- ---------------------------------------------------------------- friends

create table public.friendships (
  requester uuid not null references public.profiles (id) on delete cascade,
  addressee uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (requester, addressee),
  check (requester <> addressee)
);

-- One row per pair, whoever asked first.
create unique index friendships_pair on public.friendships
  (least(requester, addressee), greatest(requester, addressee));
create index friendships_addressee on public.friendships (addressee);

alter table public.friendships enable row level security;

create policy "players see their own friendships" on public.friendships
  for select to authenticated
  using (auth.uid() = requester or auth.uid() = addressee);

create function public.are_friends(p_a uuid, p_b uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester = p_a and f.addressee = p_b)
           or (f.requester = p_b and f.addressee = p_a))
  );
$$;

-- Returns 'sent', 'accepted' (they had already asked you), 'pending'
-- (you already asked), 'already', 'not_found', 'self' or 'too_many'.
create function public.add_friend(p_username text)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_other uuid;
  v_row public.friendships;
begin
  if v_me is null then
    raise exception 'not signed in';
  end if;
  select id into v_other from public.profiles
  where lower(username) = lower(trim(p_username));
  if v_other is null then
    return 'not_found';
  end if;
  if v_other = v_me then
    return 'self';
  end if;

  select * into v_row from public.friendships f
  where (f.requester = v_me and f.addressee = v_other)
     or (f.requester = v_other and f.addressee = v_me);
  if found then
    if v_row.status = 'accepted' then
      return 'already';
    end if;
    if v_row.requester = v_me then
      return 'pending';
    end if;
    update public.friendships set status = 'accepted'
    where requester = v_other and addressee = v_me;
    perform public.notify_user(v_other, 'friend', null,
      public.name_of(v_me) || ' is now your friend',
      'Challenge them to a game!');
    return 'accepted';
  end if;

  if (select count(*) from public.friendships
      where requester = v_me and status = 'pending') >= 50 then
    return 'too_many';
  end if;
  insert into public.friendships (requester, addressee) values (v_me, v_other);
  perform public.notify_user(v_other, 'friend_request', null,
    public.name_of(v_me) || ' wants to be friends',
    'Open MateMind to accept.');
  return 'sent';
end;
$$;

create function public.answer_friend(p_requester uuid, p_accept boolean)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
begin
  if p_accept then
    update public.friendships set status = 'accepted'
    where requester = p_requester and addressee = v_me and status = 'pending';
    if found then
      perform public.notify_user(p_requester, 'friend', null,
        public.name_of(v_me) || ' accepted your friend request',
        'Challenge them to a game!');
    end if;
  else
    delete from public.friendships
    where requester = p_requester and addressee = v_me and status = 'pending';
  end if;
end;
$$;

-- Also used to cancel a request you sent.
create function public.remove_friend(p_other uuid)
returns void
language sql security definer set search_path = ''
as $$
  delete from public.friendships
  where (requester = auth.uid() and addressee = p_other)
     or (requester = p_other and addressee = auth.uid());
$$;

-- ---------------------------------------------------------------- games

create table public.games (
  id uuid primary key default gen_random_uuid(),
  white uuid not null references public.profiles (id) on delete cascade,
  black uuid not null references public.profiles (id) on delete cascade,
  created_by uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'invited'
    check (status in ('invited', 'active', 'finished', 'declined',
                      'cancelled', 'aborted')),
  -- No clock when base_ms is null.
  base_ms int check (base_ms is null or base_ms between 60000 and 3600000),
  increment_ms int not null default 0 check (increment_ms between 0 and 60000),
  start_fen text not null
    default 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
  fen text not null
    default 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
  moves text[] not null default '{}',
  ply int not null default 0,
  -- Time left at the start of the current turn, and when that turn began.
  -- The clock starts after White's first move.
  white_ms int,
  black_ms int,
  turn_started_at timestamptz,
  draw_offer_by uuid,
  result text check (result in ('1-0', '0-1', '1/2-1/2')),
  -- Matches the app's EndReason names (checkmate, resignation, timeout, ...).
  reason text,
  white_rating_change int,
  black_rating_change int,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  finished_at timestamptz,
  check (white <> black)
);

create index games_white on public.games (white, updated_at desc);
create index games_black on public.games (black, updated_at desc);
create index games_active_timed on public.games (status)
  where status = 'active' and base_ms is not null;

alter table public.games enable row level security;

create policy "players see their games" on public.games
  for select to authenticated
  using (auth.uid() = white or auth.uid() = black);

create function public.white_to_move(p_fen text)
returns boolean
language sql immutable set search_path = ''
as $$
  select split_part(p_fen, ' ', 2) = 'w';
$$;

create function public.clock_label(p_base_ms int, p_increment_ms int)
returns text
language sql immutable set search_path = ''
as $$
  select case
    when p_base_ms is null then 'no clock'
    when p_increment_ms = 0 then (p_base_ms / 60000) || ' min'
    else (p_base_ms / 60000) || '|' || (p_increment_ms / 1000)
  end;
$$;

-- Challenge a friend. p_color is the challenger's colour: white, black or
-- random. Returns the new game's id.
create function public.challenge(
  p_opponent uuid,
  p_color text,
  p_base_ms int,
  p_increment_ms int
)
returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_white boolean;
  v_id uuid;
begin
  if v_me is null then
    raise exception 'not signed in';
  end if;
  if not public.are_friends(v_me, p_opponent) then
    raise exception 'you can only challenge friends';
  end if;
  if (select count(*) from public.games
      where created_by = v_me and status = 'invited') >= 20 then
    raise exception 'too many open challenges';
  end if;

  v_white := case p_color
    when 'white' then true
    when 'black' then false
    else random() < 0.5
  end;

  insert into public.games (white, black, created_by, base_ms, increment_ms)
  values (
    case when v_white then v_me else p_opponent end,
    case when v_white then p_opponent else v_me end,
    v_me,
    p_base_ms,
    coalesce(p_increment_ms, 0)
  )
  returning id into v_id;

  perform public.notify_user(p_opponent, 'challenge', v_id,
    public.name_of(v_me) || ' challenges you',
    'A game with ' || public.clock_label(p_base_ms, coalesce(p_increment_ms, 0))
      || '. Tap to answer.');
  return v_id;
end;
$$;

create function public.answer_challenge(p_game uuid, p_accept boolean)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  g public.games;
begin
  select * into g from public.games where id = p_game for update;
  if not found or g.status <> 'invited' or g.created_by = v_me
     or v_me not in (g.white, g.black) then
    raise exception 'this challenge is no longer open';
  end if;

  if p_accept then
    update public.games
    set status = 'active', white_ms = base_ms, black_ms = base_ms,
        updated_at = now()
    where id = p_game;
    perform public.notify_user(g.created_by, 'accepted', p_game,
      public.name_of(v_me) || ' accepted your challenge',
      'The game is on. Tap to play.');
  else
    update public.games set status = 'declined', updated_at = now()
    where id = p_game;
    perform public.notify_user(g.created_by, 'declined', p_game,
      public.name_of(v_me) || ' declined your challenge', 'Maybe next time.');
  end if;
end;
$$;

create function public.cancel_challenge(p_game uuid)
returns void
language sql security definer set search_path = ''
as $$
  update public.games set status = 'cancelled', updated_at = now()
  where id = p_game and created_by = auth.uid() and status = 'invited';
$$;

-- Ends a game, updates both ratings (Elo; new players move faster) and tells
-- the other player. Server only.
create function public.finish_game(
  p_game uuid,
  p_result text,
  p_reason text,
  p_actor uuid
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  g public.games;
  w public.profiles;
  b public.profiles;
  v_expected numeric;
  v_score numeric;
  v_dw int;
  v_db int;
  v_other uuid;
  v_title text;
  v_body text;
begin
  select * into g from public.games where id = p_game for update;
  if not found or g.status <> 'active' then
    return;
  end if;
  select * into w from public.profiles where id = g.white for update;
  select * into b from public.profiles where id = g.black for update;

  v_expected := 1 / (1 + power(10, (b.rating - w.rating) / 400.0));
  v_score := case p_result when '1-0' then 1 when '0-1' then 0 else 0.5 end;
  v_dw := round((case when w.games < 30 then 40 else 20 end)
                * (v_score - v_expected));
  v_db := round((case when b.games < 30 then 40 else 20 end)
                * (v_expected - v_score));

  update public.profiles
  set rating = greatest(100, rating + v_dw),
      games = games + 1,
      wins = wins + (v_score = 1)::int,
      losses = losses + (v_score = 0)::int,
      draws = draws + (v_score = 0.5)::int
  where id = w.id;
  update public.profiles
  set rating = greatest(100, rating + v_db),
      games = games + 1,
      wins = wins + (v_score = 0)::int,
      losses = losses + (v_score = 1)::int,
      draws = draws + (v_score = 0.5)::int
  where id = b.id;

  update public.games
  set status = 'finished', result = p_result, reason = p_reason,
      finished_at = now(), updated_at = now(), draw_offer_by = null,
      white_rating_change = v_dw, black_rating_change = v_db
  where id = p_game;

  -- Tell the player who did not cause the ending (a phone in the game sees
  -- it live; this is for a phone in a pocket).
  v_other := case when p_actor = g.white then g.black else g.white end;
  v_title := case
    when p_result = '1/2-1/2' then 'Draw against '
    when (p_result = '1-0') = (v_other = g.white) then 'You beat '
    else 'You lost to '
  end || public.name_of(case when v_other = g.white then g.black else g.white end);
  v_body := case p_reason
    when 'checkmate' then 'Checkmate.'
    when 'resignation' then public.name_of(p_actor) || ' resigned.'
    when 'agreement' then 'Draw agreed.'
    when 'timeout' then 'On time.'
    when 'timeoutNoMaterial' then 'Time ran out, but there was no mating material.'
    when 'stalemate' then 'Stalemate.'
    when 'threefoldRepetition' then 'Threefold repetition.'
    when 'fiftyMoveRule' then '50-move rule.'
    when 'insufficientMaterial' then 'Not enough pieces left to mate.'
    else 'Game over.'
  end;
  perform public.notify_user(v_other, 'finished', p_game, v_title, v_body);
end;
$$;

-- If the side to move has run out of time, ends the game. Returns the time
-- left in ms (> 0), 0 if the game just ended on time, or -1 if there is no
-- running clock. Server only (players use claim_timeout).
create function public.settle_timeout(p_game uuid, p_actor uuid)
returns int
language plpgsql security definer set search_path = ''
as $$
declare
  g public.games;
  v_white boolean;
  v_left int;
  v_has_material boolean;
begin
  select * into g from public.games where id = p_game for update;
  if not found or g.status <> 'active' or g.base_ms is null or g.ply = 0 then
    return -1;
  end if;
  v_white := public.white_to_move(g.fen);
  v_left := (case when v_white then g.white_ms else g.black_ms end)
            - (extract(epoch from now() - g.turn_started_at) * 1000)::int;
  if v_left > 0 then
    return v_left;
  end if;

  -- The winner needs at least one piece besides the king; otherwise draw.
  v_has_material := split_part(g.fen, ' ', 1)
                    ~ case when v_white then '[qrbnp]' else '[QRBNP]' end;
  update public.games
  set white_ms = case when v_white then 0 else white_ms end,
      black_ms = case when v_white then black_ms else 0 end
  where id = p_game;
  perform public.finish_game(
    p_game,
    case when not v_has_material then '1/2-1/2'
         when v_white then '0-1' else '1-0' end,
    case when v_has_material then 'timeout' else 'timeoutNoMaterial' end,
    coalesce(p_actor, case when v_white then g.black else g.white end)
  );
  return 0;
end;
$$;

-- A player's phone saw a clock reach zero. The database checks with its own
-- clock; see settle_timeout for the answer.
create function public.claim_timeout(p_game uuid)
returns int
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (select 1 from public.games
                 where id = p_game and auth.uid() in (white, black)) then
    return -1;
  end if;
  return public.settle_timeout(p_game, auth.uid());
end;
$$;

-- Saves a move that the game edge function has already checked. p_fen and
-- the result come from that check. Returns 'ok', 'flagged' (the mover's time
-- had already run out), 'stale', 'not_your_turn' or 'not_active'.
-- Server only.
create function public.apply_move(
  p_game uuid,
  p_actor uuid,
  p_ply int,
  p_uci text,
  p_fen text,
  p_result text,
  p_reason text
)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  g public.games;
  v_white boolean;
  v_left int;
  v_elapsed int;
begin
  select * into g from public.games where id = p_game for update;
  if not found or g.status <> 'active' then
    return 'not_active';
  end if;
  if g.ply <> p_ply then
    return 'stale';
  end if;
  v_white := public.white_to_move(g.fen);
  if p_actor <> (case when v_white then g.white else g.black end) then
    return 'not_your_turn';
  end if;

  v_left := case when v_white then g.white_ms else g.black_ms end;
  if g.base_ms is not null and g.ply >= 1 then
    -- Up to 300 ms of each move is network delay, not thinking.
    v_elapsed := greatest(0,
      (extract(epoch from now() - g.turn_started_at) * 1000)::int - 300);
    v_left := v_left - v_elapsed;
    if v_left <= 0 then
      perform public.settle_timeout(p_game, null);
      return 'flagged';
    end if;
    v_left := v_left + g.increment_ms;
  end if;

  update public.games
  set moves = moves || p_uci,
      ply = ply + 1,
      fen = p_fen,
      white_ms = case when v_white then v_left else white_ms end,
      black_ms = case when v_white then black_ms else v_left end,
      turn_started_at = now(),
      -- Moving instead of answering declines the opponent's draw offer.
      draw_offer_by = case when draw_offer_by = p_actor then draw_offer_by end,
      updated_at = now()
  where id = p_game;

  if p_result is not null then
    perform public.finish_game(p_game, p_result, p_reason, p_actor);
  elsif g.base_ms is null then
    -- Games without a clock can last days: tell the other player it is
    -- their turn.
    perform public.notify_user(
      case when v_white then g.black else g.white end, 'your_move', p_game,
      'Your move against ' || public.name_of(p_actor),
      public.name_of(p_actor) || ' has played. Tap to answer.');
  end if;
  return 'ok';
end;
$$;

create function public.resign(p_game uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  g public.games;
begin
  select * into g from public.games where id = p_game;
  if not found or g.status <> 'active' or auth.uid() not in (g.white, g.black) then
    return;
  end if;
  perform public.finish_game(p_game,
    case when auth.uid() = g.white then '0-1' else '1-0' end,
    'resignation', auth.uid());
end;
$$;

-- Before both players have moved, either one can call the game off with no
-- rating change.
create function public.abort_game(p_game uuid)
returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  g public.games;
begin
  select * into g from public.games where id = p_game for update;
  if not found or g.status <> 'active' or g.ply >= 2
     or auth.uid() not in (g.white, g.black) then
    return false;
  end if;
  update public.games
  set status = 'aborted', finished_at = now(), updated_at = now()
  where id = p_game;
  perform public.notify_user(
    case when auth.uid() = g.white then g.black else g.white end,
    'aborted', p_game,
    public.name_of(auth.uid()) || ' called off the game',
    'No rating change.');
  return true;
end;
$$;

-- Offer a draw. If the opponent has already offered one, it is a draw.
create function public.offer_draw(p_game uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  g public.games;
begin
  select * into g from public.games where id = p_game for update;
  if not found or g.status <> 'active' or auth.uid() not in (g.white, g.black) then
    return;
  end if;
  if g.draw_offer_by is not null and g.draw_offer_by <> auth.uid() then
    perform public.finish_game(p_game, '1/2-1/2', 'agreement', auth.uid());
    return;
  end if;
  update public.games set draw_offer_by = auth.uid(), updated_at = now()
  where id = p_game;
end;
$$;

create function public.answer_draw(p_game uuid, p_accept boolean)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  g public.games;
begin
  select * into g from public.games where id = p_game for update;
  if not found or g.status <> 'active' or auth.uid() not in (g.white, g.black)
     or g.draw_offer_by is null or g.draw_offer_by = auth.uid() then
    return;
  end if;
  if p_accept then
    perform public.finish_game(p_game, '1/2-1/2', 'agreement', auth.uid());
  else
    update public.games set draw_offer_by = null, updated_at = now()
    where id = p_game;
  end if;
end;
$$;

-- ---------------------------------------------------------------- reactions

-- Only the app's fixed emojis and phrases: no free text, so nothing needs
-- moderating. Keep in sync with lib/game/reactions.dart.
create function public.is_allowed_reaction(p_body text)
returns boolean
language sql immutable set search_path = ''
as $$
  select p_body = any (array[
    '👍', '😮', '😂', '🔥', '🤔', '😅', '😎', '🙏',
    'Good luck!', 'Nice move!', 'Oops…', 'Well played', 'Good game', 'Thanks!'
  ]);
$$;

create table public.game_reactions (
  id bigint generated always as identity primary key,
  game_id uuid not null references public.games (id) on delete cascade,
  sender uuid not null references public.profiles (id) on delete cascade,
  body text not null check (public.is_allowed_reaction(body)),
  created_at timestamptz not null default now()
);

create index game_reactions_game on public.game_reactions (game_id, id);

alter table public.game_reactions enable row level security;

create policy "players see reactions in their games" on public.game_reactions
  for select to authenticated
  using (exists (select 1 from public.games g
                 where g.id = game_id and auth.uid() in (g.white, g.black)));

-- Returns false if it was not sent (not your game, unknown reaction, or more
-- than 5 in 10 seconds).
create function public.send_reaction(p_game uuid, p_body text)
returns boolean
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_allowed_reaction(p_body)
     or not exists (select 1 from public.games g
                    where g.id = p_game and auth.uid() in (g.white, g.black)
                      and g.status in ('active', 'finished'))
     or (select count(*) from public.game_reactions r
         where r.sender = auth.uid()
           and r.created_at > now() - interval '10 seconds') >= 5 then
    return false;
  end if;
  insert into public.game_reactions (game_id, sender, body)
  values (p_game, auth.uid(), p_body);
  return true;
end;
$$;

-- ---------------------------------------------------------------- live updates

alter publication supabase_realtime
  add table public.games, public.friendships, public.game_reactions;

-- ---------------------------------------------------------------- upkeep

-- Every minute: end games whose player to move has run out of time and left
-- (with 5 s grace for a phone that is about to claim it), drop old
-- challenges and reactions, and retry stuck notifications.
create function public.run_maintenance()
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  r record;
begin
  for r in
    select g.id from public.games g
    where g.status = 'active' and g.base_ms is not null and g.ply > 0
      and g.turn_started_at
          + make_interval(secs => (case when public.white_to_move(g.fen)
                                        then g.white_ms else g.black_ms end)
                                  / 1000.0 + 5)
          < now()
  loop
    perform public.settle_timeout(r.id, null);
  end loop;

  update public.games set status = 'cancelled', updated_at = now()
  where status = 'invited' and created_at < now() - interval '2 days';

  -- Accepted but White never moved: 3 minutes with a clock, a day without.
  -- (Once White has moved, Black's clock runs.)
  update public.games set status = 'aborted', finished_at = now(),
         updated_at = now()
  where status = 'active'
    and ((ply = 0 and base_ms is not null
          and updated_at < now() - interval '3 minutes')
         or (ply < 2 and updated_at < now() - interval '1 day'));

  delete from public.game_reactions where created_at < now() - interval '2 days';
  delete from public.notification_outbox where created_at < now() - interval '1 day';

  if exists (select 1 from public.notification_outbox) then
    perform public.kick_push();
  end if;
end;
$$;

select cron.schedule('matemind-maintenance', '* * * * *',
  $$select public.run_maintenance()$$);

-- ---------------------------------------------------------------- grants

revoke execute on all functions in schema public from public, anon;

grant execute on function
  public.username_available(text)
  to anon, authenticated;

grant execute on function
  public.set_username(text),
  public.touch_presence(),
  public.delete_my_account(),
  public.register_device_token(text, text),
  public.unregister_device_token(text),
  public.add_friend(text),
  public.answer_friend(uuid, boolean),
  public.remove_friend(uuid),
  public.challenge(uuid, text, int, int),
  public.answer_challenge(uuid, boolean),
  public.cancel_challenge(uuid),
  public.claim_timeout(uuid),
  public.resign(uuid),
  public.abort_game(uuid),
  public.offer_draw(uuid),
  public.answer_draw(uuid, boolean),
  public.send_reaction(uuid, text)
  to authenticated;

-- Used inside row checks and policies, harmless to call.
grant execute on function
  public.is_allowed_reaction(text),
  public.white_to_move(text),
  public.clock_label(int, int)
  to authenticated;

-- Server only: not callable from the app.
revoke execute on function
  public.handle_new_user(),
  public.name_of(uuid),
  public.kick_push(),
  public.notify_user(uuid, text, uuid, text, text),
  public.claim_notifications(int),
  public.are_friends(uuid, uuid),
  public.finish_game(uuid, text, text, uuid),
  public.settle_timeout(uuid, uuid),
  public.apply_move(uuid, uuid, int, text, text, text, text),
  public.run_maintenance()
  from authenticated;
