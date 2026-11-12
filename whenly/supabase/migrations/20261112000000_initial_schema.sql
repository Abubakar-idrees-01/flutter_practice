-- Whenly: initial schema.
--
-- Security model: every table has row level security on. Reads are allowed by
-- policies; sensitive writes (joining, roles, passwords) only happen inside
-- SECURITY DEFINER functions, so a modified client cannot bypass the rules.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------- types

create type public.app_role as enum ('user', 'moderator', 'super_admin');
create type public.plan_tier as enum ('free', 'pro');
create type public.group_visibility as enum ('public', 'private', 'hidden');
create type public.group_role as enum ('owner', 'admin', 'member', 'viewer');
create type public.task_priority as enum ('low', 'medium', 'high');
create type public.task_recurrence as enum ('none', 'daily', 'weekly', 'monthly');

-- ---------------------------------------------------------------- tables

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null default '' check (char_length(full_name) <= 80),
  avatar_url text,
  app_role public.app_role not null default 'user',
  plan public.plan_tier not null default 'free',
  created_at timestamptz not null default now()
);

create table public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 60),
  description text not null default '' check (char_length(description) <= 300),
  visibility public.group_visibility not null default 'private',
  members_can_create_tasks boolean not null default false,
  owner_id uuid not null references public.profiles (id),
  created_at timestamptz not null default now()
);

-- Password hash and invite code live apart from `groups` because non-members
-- can read `groups` rows (to discover public/private groups). Clients have no
-- access to this table at all.
create table public.group_secrets (
  group_id uuid primary key references public.groups (id) on delete cascade,
  password_hash text,
  invite_code text not null unique
    default encode(extensions.gen_random_bytes(8), 'hex')
);

create table public.group_members (
  group_id uuid not null references public.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role public.group_role not null default 'member',
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);
create index group_members_user_id_idx on public.group_members (user_id);

-- Failed password attempts, used to rate limit guessing.
create table public.group_join_attempts (
  id bigint generated always as identity primary key,
  group_id uuid not null references public.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  attempted_at timestamptz not null default now()
);
create index group_join_attempts_lookup_idx
  on public.group_join_attempts (user_id, group_id, attempted_at);

create table public.tasks (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups (id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  description text not null default '' check (char_length(description) <= 2000),
  priority public.task_priority not null default 'medium',
  due_at timestamptz,
  remind_at timestamptz,
  recurrence public.task_recurrence not null default 'none',
  -- null means the task is for every member of the group.
  assigned_to uuid references public.profiles (id) on delete set null,
  created_by uuid default auth.uid() references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index tasks_group_due_idx on public.tasks (group_id, due_at);
create index tasks_assigned_to_idx on public.tasks (assigned_to);

-- Per-member progress on a task (a group-wide task is done by each member).
create table public.task_states (
  task_id uuid not null references public.tasks (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  completed_at timestamptz,
  snoozed_until timestamptz,
  updated_at timestamptz not null default now(),
  primary key (task_id, user_id)
);
create index task_states_user_id_idx on public.task_states (user_id);

create table public.device_tokens (
  token text primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  platform text not null check (platform in ('android', 'ios', 'web')),
  updated_at timestamptz not null default now()
);
create index device_tokens_user_id_idx on public.device_tokens (user_id);

-- ---------------------------------------------------------------- helpers
-- SECURITY DEFINER so policies can look at membership without recursing into
-- the policies of `group_members` itself.

create function public.is_group_member(p_group_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.group_members
    where group_id = p_group_id and user_id = (select auth.uid())
  );
$$;

create function public.my_group_role(p_group_id uuid)
returns public.group_role
language sql stable security definer set search_path = ''
as $$
  select role from public.group_members
  where group_id = p_group_id and user_id = (select auth.uid());
$$;

create function public.shares_group_with(p_user_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.group_members mine
    join public.group_members theirs using (group_id)
    where mine.user_id = (select auth.uid()) and theirs.user_id = p_user_id
  );
$$;

create function public.can_create_task(p_group_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.group_members m
    join public.groups g on g.id = m.group_id
    where m.group_id = p_group_id
      and m.user_id = (select auth.uid())
      and (m.role in ('owner', 'admin')
           or (m.role = 'member' and g.members_can_create_tasks))
  );
$$;

-- True when the caller may mark the task done / snooze it: a non-viewer member
-- and the task is theirs or for everyone.
create function public.can_act_on_task(p_task_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.tasks t
    join public.group_members m
      on m.group_id = t.group_id and m.user_id = (select auth.uid())
    where t.id = p_task_id
      and m.role <> 'viewer'
      and (t.assigned_to is null or t.assigned_to = (select auth.uid()))
  );
$$;

create function public.can_view_task(p_task_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.tasks t
    join public.group_members m
      on m.group_id = t.group_id and m.user_id = (select auth.uid())
    where t.id = p_task_id
  );
$$;

-- ---------------------------------------------------------------- triggers

create function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, left(coalesce(new.raw_user_meta_data ->> 'full_name', ''), 80));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create function public.tasks_before_write()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    new.group_id := old.group_id;
    new.created_by := old.created_by;
    new.created_at := old.created_at;
    new.updated_at := now();
  end if;

  if new.assigned_to is not null
     and (tg_op = 'INSERT' or new.assigned_to is distinct from old.assigned_to)
     and not exists (
       select 1 from public.group_members
       where group_id = new.group_id and user_id = new.assigned_to
     ) then
    raise exception 'The assignee is not a member of this group';
  end if;

  return new;
end;
$$;

create trigger tasks_before_write
  before insert or update on public.tasks
  for each row execute function public.tasks_before_write();

create function public.touch_updated_at()
returns trigger
language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger task_states_touch
  before update on public.task_states
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------- RLS

alter table public.profiles enable row level security;
alter table public.groups enable row level security;
alter table public.group_secrets enable row level security;
alter table public.group_members enable row level security;
alter table public.group_join_attempts enable row level security;
alter table public.tasks enable row level security;
alter table public.task_states enable row level security;
alter table public.device_tokens enable row level security;

-- Nothing is available without logging in, and table privileges are granted
-- back narrowly: only what a policy below is meant to allow.
revoke all on all tables in schema public from anon, authenticated;

grant select on public.profiles to authenticated;
grant update (full_name, avatar_url) on public.profiles to authenticated;

grant select, delete on public.groups to authenticated;
grant update (name, description, members_can_create_tasks)
  on public.groups to authenticated;

grant select on public.group_members to authenticated;

grant select, insert, update, delete on public.tasks to authenticated;
grant select, insert, update, delete on public.task_states to authenticated;

-- profiles: yourself and people you share a group with.
create policy profiles_select on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or public.shares_group_with(id));

create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- groups: public and private groups can be discovered; hidden ones only by
-- their members.
create policy groups_select on public.groups
  for select to authenticated
  using (visibility in ('public', 'private') or public.is_group_member(id));

create policy groups_update_owner on public.groups
  for update to authenticated
  using (public.my_group_role(id) = 'owner')
  with check (public.my_group_role(id) = 'owner');

create policy groups_delete_owner on public.groups
  for delete to authenticated
  using (public.my_group_role(id) = 'owner');

-- group_members: only fellow members can see who is in a group.
create policy group_members_select on public.group_members
  for select to authenticated
  using (public.is_group_member(group_id));

-- tasks
create policy tasks_select on public.tasks
  for select to authenticated
  using (public.is_group_member(group_id));

create policy tasks_insert on public.tasks
  for insert to authenticated
  with check (
    created_by = (select auth.uid()) and public.can_create_task(group_id)
  );

create policy tasks_update on public.tasks
  for update to authenticated
  using (
    public.my_group_role(group_id) in ('owner', 'admin')
    or (created_by = (select auth.uid()) and public.can_create_task(group_id))
  )
  with check (
    public.my_group_role(group_id) in ('owner', 'admin')
    or (created_by = (select auth.uid()) and public.can_create_task(group_id))
  );

create policy tasks_delete on public.tasks
  for delete to authenticated
  using (
    public.my_group_role(group_id) in ('owner', 'admin')
    or (created_by = (select auth.uid()) and public.can_create_task(group_id))
  );

-- task_states: everyone in the group sees progress; you only change your own.
create policy task_states_select on public.task_states
  for select to authenticated
  using (public.can_view_task(task_id));

create policy task_states_insert on public.task_states
  for insert to authenticated
  with check (user_id = (select auth.uid()) and public.can_act_on_task(task_id));

create policy task_states_update on public.task_states
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and public.can_act_on_task(task_id));

create policy task_states_delete on public.task_states
  for delete to authenticated
  using (user_id = (select auth.uid()));

-- group_secrets, group_join_attempts, device_tokens: no policies and no
-- grants. They are only reachable through the functions below.

-- ---------------------------------------------------------------- RPC

create function public.create_group(
  p_name text,
  p_description text default '',
  p_visibility public.group_visibility default 'private',
  p_password text default null
)
returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_group uuid;
begin
  if v_user is null then
    raise exception 'Not signed in';
  end if;

  if p_visibility = 'private' then
    if p_password is null or char_length(p_password) < 6 then
      raise exception 'A private group needs a password of at least 6 characters';
    end if;
  else
    p_password := null;
  end if;

  insert into public.groups (name, description, visibility, owner_id)
  values (btrim(p_name), btrim(coalesce(p_description, '')), p_visibility, v_user)
  returning id into v_group;

  insert into public.group_secrets (group_id, password_hash)
  values (
    v_group,
    case when p_password is null then null
         else extensions.crypt(p_password, extensions.gen_salt('bf', 10)) end
  );

  insert into public.group_members (group_id, user_id, role)
  values (v_group, v_user, 'owner');

  return v_group;
end;
$$;

-- Returns a status instead of raising on a wrong password, so the failed
-- attempt is committed and counts toward the rate limit.
-- 'joined' | 'already_member' | 'not_found' | 'wrong_password' | 'too_many_attempts'
create function public.join_group(p_group_id uuid, p_password text default null)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_visibility public.group_visibility;
  v_hash text;
  v_recent int;
begin
  if v_user is null then
    raise exception 'Not signed in';
  end if;

  select visibility into v_visibility from public.groups where id = p_group_id;

  -- Hidden groups can only be joined with an invite code, and must look
  -- exactly like a group that does not exist.
  if v_visibility is null or v_visibility = 'hidden' then
    return 'not_found';
  end if;

  if exists (select 1 from public.group_members
             where group_id = p_group_id and user_id = v_user) then
    return 'already_member';
  end if;

  if v_visibility = 'private' then
    select count(*) into v_recent
    from public.group_join_attempts
    where group_id = p_group_id and user_id = v_user
      and attempted_at > now() - interval '15 minutes';

    if v_recent >= 5 then
      return 'too_many_attempts';
    end if;

    select password_hash into v_hash
    from public.group_secrets where group_id = p_group_id;

    if v_hash is null or p_password is null
       or extensions.crypt(p_password, v_hash) <> v_hash then
      insert into public.group_join_attempts (group_id, user_id)
      values (p_group_id, v_user);
      return 'wrong_password';
    end if;
  end if;

  insert into public.group_members (group_id, user_id, role)
  values (p_group_id, v_user, 'member');

  return 'joined';
end;
$$;

create function public.join_group_by_invite(p_code text)
returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_group uuid;
begin
  if v_user is null then
    raise exception 'Not signed in';
  end if;

  select group_id into v_group
  from public.group_secrets where invite_code = lower(btrim(p_code));

  if v_group is null then
    raise exception 'This invite code is not valid';
  end if;

  insert into public.group_members (group_id, user_id, role)
  values (v_group, v_user, 'member')
  on conflict do nothing;

  return v_group;
end;
$$;

create function public.get_invite_code(p_group_id uuid)
returns text
language plpgsql stable security definer set search_path = ''
as $$
begin
  if public.my_group_role(p_group_id) is null
     or public.my_group_role(p_group_id) not in ('owner', 'admin') then
    raise exception 'Only the owner or an admin can see the invite code';
  end if;

  return (select invite_code from public.group_secrets where group_id = p_group_id);
end;
$$;

create function public.regenerate_invite_code(p_group_id uuid)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_code text;
begin
  if public.my_group_role(p_group_id) is null
     or public.my_group_role(p_group_id) not in ('owner', 'admin') then
    raise exception 'Only the owner or an admin can reset the invite code';
  end if;

  update public.group_secrets
  set invite_code = encode(extensions.gen_random_bytes(8), 'hex')
  where group_id = p_group_id
  returning invite_code into v_code;

  return v_code;
end;
$$;

create function public.set_group_access(
  p_group_id uuid,
  p_visibility public.group_visibility,
  p_password text default null
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_has_hash boolean;
begin
  if public.my_group_role(p_group_id) is distinct from 'owner' then
    raise exception 'Only the owner can change group access';
  end if;

  if p_visibility = 'private' then
    select password_hash is not null into v_has_hash
    from public.group_secrets where group_id = p_group_id;

    if p_password is null and not coalesce(v_has_hash, false) then
      raise exception 'A private group needs a password';
    end if;
    if p_password is not null and char_length(p_password) < 6 then
      raise exception 'The password must be at least 6 characters';
    end if;

    if p_password is not null then
      update public.group_secrets
      set password_hash = extensions.crypt(p_password, extensions.gen_salt('bf', 10))
      where group_id = p_group_id;
    end if;
  else
    update public.group_secrets set password_hash = null
    where group_id = p_group_id;
  end if;

  update public.groups set visibility = p_visibility where id = p_group_id;
end;
$$;

create function public.leave_group(p_group_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if public.my_group_role(p_group_id) = 'owner' then
    raise exception 'The owner cannot leave the group. Delete it instead.';
  end if;

  delete from public.group_members
  where group_id = p_group_id and user_id = auth.uid();
end;
$$;

create function public.remove_member(p_group_id uuid, p_user_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_mine public.group_role := public.my_group_role(p_group_id);
  v_theirs public.group_role;
begin
  select role into v_theirs from public.group_members
  where group_id = p_group_id and user_id = p_user_id;

  if v_theirs is null then
    raise exception 'That person is not in this group';
  end if;

  if v_mine = 'owner' and v_theirs <> 'owner' then
    null;
  elsif v_mine = 'admin' and v_theirs in ('member', 'viewer') then
    null;
  else
    raise exception 'You are not allowed to remove this member';
  end if;

  delete from public.group_members
  where group_id = p_group_id and user_id = p_user_id;
end;
$$;

create function public.set_member_role(
  p_group_id uuid,
  p_user_id uuid,
  p_role public.group_role
)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if public.my_group_role(p_group_id) is distinct from 'owner' then
    raise exception 'Only the owner can change roles';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'You cannot change your own role';
  end if;
  if p_role = 'owner' then
    raise exception 'Ownership cannot be given away here';
  end if;

  update public.group_members set role = p_role
  where group_id = p_group_id and user_id = p_user_id;

  if not found then
    raise exception 'That person is not in this group';
  end if;
end;
$$;

-- A phone belongs to whoever is signed in on it right now, so the token moves
-- to the caller even if another account registered it before.
create function public.register_device_token(p_token text, p_platform text)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;

  insert into public.device_tokens (token, user_id, platform)
  values (p_token, auth.uid(), p_platform)
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        updated_at = now();
end;
$$;

create function public.unregister_device_token(p_token text)
returns void
language sql security definer set search_path = ''
as $$
  delete from public.device_tokens
  where token = p_token and user_id = (select auth.uid());
$$;

-- Functions are callable by everyone by default; limit them to signed-in users.
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;

-- ---------------------------------------------------------------- realtime

alter publication supabase_realtime
  add table public.groups, public.group_members, public.tasks, public.task_states;
