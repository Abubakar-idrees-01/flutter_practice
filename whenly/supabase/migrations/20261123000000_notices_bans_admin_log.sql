-- Staff tools, part 1:
--   * admin_log: a record of what staff (and the automatic rules) did
--   * notices: messages from Whenly to a user (warnings) or to everyone
--     (announcements), shown in the app and sent as push notifications
--   * account_bans: why and until when an account is banned. The ban itself
--     is auth.users.banned_until, which Supabase Auth enforces and which ends
--     by itself when the time runs out.

create function public.is_super_admin()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and app_role = 'super_admin'
  );
$$;

-- ---------------------------------------------------------------- admin log

create table public.admin_log (
  id bigint generated always as identity primary key,
  -- Null for automatic actions.
  actor_id uuid references public.profiles (id) on delete set null,
  action text not null,
  summary text not null,
  created_at timestamptz not null default now()
);
create index admin_log_created_idx on public.admin_log (created_at desc);

alter table public.admin_log enable row level security;
revoke all on public.admin_log from anon, authenticated;

create function public.log_admin(p_actor uuid, p_action text, p_summary text)
returns void
language sql security definer set search_path = ''
as $$
  insert into public.admin_log (actor_id, action, summary)
  values (p_actor, p_action, left(p_summary, 500));
$$;

-- ---------------------------------------------------------------- notices

create table public.notices (
  id bigint generated always as identity primary key,
  -- Null: an announcement for everyone.
  user_id uuid references public.profiles (id) on delete cascade,
  kind text not null check (kind in ('announcement', 'warning', 'info')),
  title text not null check (char_length(title) between 1 and 120),
  body text not null check (char_length(body) between 1 and 1500),
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now()
);
create index notices_user_idx on public.notices (user_id, created_at desc);

alter table public.notices enable row level security;
revoke all on public.notices from anon, authenticated;

-- Everything newer than this counts as unread.
alter table public.profiles
  add column notices_seen_at timestamptz not null default now();

-- Saves a notice and queues it as a push notification. p_user null sends it
-- to everyone.
create function public.send_notice(
  p_user uuid,
  p_kind text,
  p_title text,
  p_body text,
  p_by uuid
)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.notices (user_id, kind, title, body, created_by)
  values (p_user, p_kind, left(p_title, 120), left(p_body, 1500), p_by);

  insert into public.notification_outbox (user_id, kind, title, body)
  select u.id, 'notice', left(p_title, 120), left(p_body, 300)
  from (
    select p_user as id where p_user is not null
    union
    select distinct d.user_id from public.device_tokens d where p_user is null
  ) u;

  perform public.kick_push();
end;
$$;

-- The signed-in user's notices: their own, plus announcements from the last
-- 60 days.
create function public.my_notices()
returns table (
  id bigint,
  kind text,
  title text,
  body text,
  created_at timestamptz,
  unread boolean
)
language sql stable security definer set search_path = ''
as $$
  select n.id, n.kind, n.title, n.body, n.created_at,
         n.created_at > p.notices_seen_at
  from public.profiles p
  join public.notices n
    on n.user_id = p.id
    or (n.user_id is null and n.created_at > now() - interval '60 days')
  where p.id = (select auth.uid())
  order by n.created_at desc
  limit 100;
$$;

create function public.mark_notices_seen()
returns void
language sql security definer set search_path = ''
as $$
  update public.profiles set notices_seen_at = now()
  where id = (select auth.uid());
$$;

-- ---------------------------------------------------------------- bans

create table public.account_bans (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  reason text not null,
  -- 'infinity' for a permanent ban.
  banned_until timestamptz not null,
  banned_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.account_bans enable row level security;
revoke all on public.account_bans from anon, authenticated;

-- Bans made before this table existed.
insert into public.account_bans (user_id, reason, banned_until)
select u.id, 'Banned before ban reasons were recorded', u.banned_until
from auth.users u
join public.profiles p on p.id = u.id
where u.banned_until > now();

-- p_days null bans for good. Staff accounts cannot be banned: remove their
-- staff role first.
create function public.ban_account(
  p_user uuid,
  p_days int,
  p_reason text,
  p_by uuid
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_until timestamptz := case
    when p_days is null then 'infinity'::timestamptz
    else now() + make_interval(days => p_days) end;
begin
  if p_days is not null and p_days < 1 then
    raise exception 'A ban must last at least one day';
  end if;
  if not exists (select 1 from public.profiles where id = p_user) then
    raise exception 'Account not found';
  end if;
  if exists (select 1 from public.profiles
             where id = p_user and app_role <> 'user') then
    raise exception 'Staff accounts cannot be banned. Remove their staff role first.';
  end if;

  update auth.users set banned_until = v_until where id = p_user;

  insert into public.account_bans (user_id, reason, banned_until, banned_by)
  values (p_user, left(p_reason, 500), v_until, p_by)
  on conflict (user_id) do update
  set reason = excluded.reason, banned_until = excluded.banned_until,
      banned_by = excluded.banned_by, created_at = now();

  -- Shown when they can sign in again. No push: the phone is unlinked below.
  insert into public.notices (user_id, kind, title, body, created_by)
  values (
    p_user, 'warning', 'Your account was banned',
    'Reason: ' || left(p_reason, 500) || E'\n\n' ||
    case when p_days is null then 'This ban is permanent.'
         else 'The ban lasted ' || p_days || ' day' ||
              case when p_days = 1 then '' else 's' end ||
              '. Please follow the Whenly rules from now on.' end,
    p_by);

  delete from public.device_tokens where user_id = p_user;
end;
$$;

create function public.unban_account(p_user uuid, p_by uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  update auth.users set banned_until = null where id = p_user;
  delete from public.account_bans where user_id = p_user;
  perform public.send_notice(
    p_user, 'info', 'Your account is active again',
    'Your ban has been lifted. Please follow the Whenly rules.', p_by);
end;
$$;

-- ---------------------------------------------------------------- grants

revoke execute on all functions in schema public from public, anon;

grant execute on function
  public.is_super_admin(),
  public.my_notices(),
  public.mark_notices_seen()
  to authenticated;

-- Server-only.
revoke execute on function
  public.log_admin(uuid, text, text),
  public.send_notice(uuid, text, text, text, uuid),
  public.ban_account(uuid, int, text, uuid),
  public.unban_account(uuid, uuid)
  from authenticated;
