-- Account deletion, blocking people from a group, reporting, and the staff
-- tools to act on reports. Google Play requires the first three for apps
-- where people post their own content.

-- ---------------------------------------------------------------- blocking

create table public.group_bans (
  group_id uuid not null references public.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  banned_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (group_id, user_id)
);
alter table public.group_bans enable row level security;
revoke all on public.group_bans from anon, authenticated;

-- Replaces remove_member(uuid, uuid): p_block also stops them rejoining.
drop function public.remove_member(uuid, uuid);

create function public.remove_member(
  p_group_id uuid,
  p_user_id uuid,
  p_block boolean default false
)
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

  if p_block then
    insert into public.group_bans (group_id, user_id, banned_by)
    values (p_group_id, p_user_id, auth.uid())
    on conflict do nothing;
  end if;
end;
$$;

create function public.list_blocked_members(p_group_id uuid)
returns table (user_id uuid, full_name text, created_at timestamptz)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if coalesce(public.my_group_role(p_group_id) not in ('owner', 'admin'), true) then
    raise exception 'Only the owner or an admin can see blocked people';
  end if;
  return query
    select b.user_id, p.full_name, b.created_at
    from public.group_bans b
    join public.profiles p on p.id = b.user_id
    where b.group_id = p_group_id
    order by b.created_at desc;
end;
$$;

create function public.unblock_member(p_group_id uuid, p_user_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if coalesce(public.my_group_role(p_group_id) not in ('owner', 'admin'), true) then
    raise exception 'Only the owner or an admin can unblock people';
  end if;
  delete from public.group_bans
  where group_id = p_group_id and user_id = p_user_id;
end;
$$;

create or replace function public.join_group(p_group_id uuid, p_password text default null)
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

  -- A blocked person gets the same answer as for a group that is not there.
  if exists (select 1 from public.group_bans
             where group_id = p_group_id and user_id = v_user) then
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

create or replace function public.join_group_by_invite(p_code text)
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

  if v_group is null
     or exists (select 1 from public.group_bans
                where group_id = v_group and user_id = v_user) then
    raise exception 'This invite code is not valid';
  end if;

  insert into public.group_members (group_id, user_id, role)
  values (v_group, v_user, 'member')
  on conflict do nothing;

  return v_group;
end;
$$;

create or replace function public.search_groups(p_query text default '')
returns table (
  id uuid,
  name text,
  description text,
  visibility public.group_visibility,
  member_count int
)
language sql stable security definer set search_path = ''
as $$
  select
    g.id, g.name, g.description, g.visibility,
    (select count(*)::int from public.group_members x where x.group_id = g.id)
      as member_count
  from public.groups g
  where (select auth.uid()) is not null
    and g.visibility in ('public', 'private')
    and not exists (
      select 1 from public.group_members m
      where m.group_id = g.id and m.user_id = (select auth.uid())
    )
    and not exists (
      select 1 from public.group_bans b
      where b.group_id = g.id and b.user_id = (select auth.uid())
    )
    and (
      btrim(coalesce(p_query, '')) = ''
      or g.name ilike '%' || replace(replace(replace(btrim(p_query),
           '\', '\\'), '%', '\%'), '_', '\_') || '%'
    )
  order by member_count desc, lower(g.name)
  limit 30;
$$;


-- ---------------------------------------------------------------- reports

create type public.report_status as enum ('open', 'resolved', 'dismissed');

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.profiles (id) on delete set null,
  -- Kept as text too, so the record survives the group being deleted.
  group_id uuid references public.groups (id) on delete set null,
  group_name text not null,
  reported_user_id uuid references public.profiles (id) on delete set null,
  reason text not null check (char_length(reason) between 3 and 500),
  status public.report_status not null default 'open',
  resolution text,
  resolved_by uuid references public.profiles (id) on delete set null,
  resolved_at timestamptz,
  created_at timestamptz not null default now()
);
create index reports_status_idx on public.reports (status, created_at desc);

alter table public.reports enable row level security;
revoke all on public.reports from anon, authenticated;

create function public.is_staff()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid())
      and app_role in ('moderator', 'super_admin')
  );
$$;

-- Report a group, or (with p_user_id) one of its members.
create function public.submit_report(
  p_group_id uuid,
  p_reason text,
  p_user_id uuid default null
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_name text;
  v_visibility public.group_visibility;
  v_member boolean;
begin
  if v_user is null then
    raise exception 'Not signed in';
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    raise exception 'Please say what is wrong';
  end if;

  select name, visibility into v_name, v_visibility
  from public.groups where id = p_group_id;
  v_member := public.is_group_member(p_group_id);

  -- Only groups the caller can actually see; a hidden group they are not in
  -- must look like it does not exist.
  if v_name is null or (v_visibility = 'hidden' and not v_member) then
    raise exception 'Group not found';
  end if;

  if p_user_id is not null and (
       not v_member
       or p_user_id = v_user
       or not exists (select 1 from public.group_members
                      where group_id = p_group_id and user_id = p_user_id)) then
    raise exception 'You can only report another member of your group';
  end if;

  if (select count(*) from public.reports
      where reporter_id = v_user
        and created_at > now() - interval '1 day') >= 10 then
    raise exception 'You have sent many reports today. Please try again tomorrow.';
  end if;

  -- The same open report twice adds nothing.
  if exists (
    select 1 from public.reports
    where reporter_id = v_user and group_id = p_group_id and status = 'open'
      and reported_user_id is not distinct from p_user_id
  ) then
    return;
  end if;

  insert into public.reports (reporter_id, group_id, group_name, reported_user_id, reason)
  values (v_user, p_group_id, v_name, p_user_id, left(btrim(p_reason), 500));
end;
$$;

create function public.list_reports(p_status public.report_status default 'open')
returns table (
  id uuid,
  created_at timestamptz,
  reason text,
  status public.report_status,
  resolution text,
  group_id uuid,
  group_name text,
  member_count int,
  reporter_name text,
  reported_user_id uuid,
  reported_user_name text
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.is_staff() then
    raise exception 'Staff only';
  end if;
  return query
    select r.id, r.created_at, r.reason, r.status, r.resolution,
           r.group_id, r.group_name,
           (select count(*)::int from public.group_members m
            where m.group_id = r.group_id),
           rp.full_name, r.reported_user_id, tp.full_name
    from public.reports r
    left join public.profiles rp on rp.id = r.reporter_id
    left join public.profiles tp on tp.id = r.reported_user_id
    where r.status = p_status
    order by r.created_at desc
    limit 200;
end;
$$;

-- p_action: 'dismiss' | 'delete_group' | 'ban_user'
-- 'ban_user' bans the reported member, or the group's owner when the report
-- is about the group itself. A banned account can no longer sign in.
create function public.resolve_report(p_report_id uuid, p_action text)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_report public.reports;
  v_target uuid;
begin
  if not public.is_staff() then
    raise exception 'Staff only';
  end if;

  select * into v_report from public.reports where id = p_report_id for update;
  if not found then
    raise exception 'Report not found';
  end if;
  if v_report.status <> 'open' then
    raise exception 'This report is already closed';
  end if;

  if p_action = 'dismiss' then
    update public.reports
    set status = 'dismissed', resolution = 'Dismissed',
        resolved_by = auth.uid(), resolved_at = now()
    where id = p_report_id;
    return;
  end if;

  if p_action = 'ban_user' then
    v_target := coalesce(
      v_report.reported_user_id,
      (select owner_id from public.groups where id = v_report.group_id));
    if v_target is null then
      raise exception 'There is nobody left to ban for this report';
    end if;
    if exists (select 1 from public.profiles
               where id = v_target and app_role <> 'user') then
      raise exception 'Staff accounts cannot be banned here';
    end if;
    update auth.users set banned_until = 'infinity' where id = v_target;
    delete from public.device_tokens where user_id = v_target;
  elsif p_action = 'delete_group' then
    delete from public.groups where id = v_report.group_id;
  else
    raise exception 'Unknown action';
  end if;

  -- Every open report about the same thing is settled by this action.
  update public.reports
  set status = 'resolved',
      resolution = case p_action when 'ban_user' then 'Account banned'
                                 else 'Group deleted' end,
      resolved_by = auth.uid(), resolved_at = now()
  where status = 'open'
    and (id = p_report_id
         or (p_action = 'delete_group' and group_name = v_report.group_name
             and group_id is null)
         or (p_action = 'ban_user'
             and reported_user_id is not distinct from v_report.reported_user_id
             and group_id is not distinct from v_report.group_id));
end;
$$;

create function public.admin_stats()
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.is_staff() then
    raise exception 'Staff only';
  end if;
  return jsonb_build_object(
    'users', (select count(*) from public.profiles),
    'new_users_7d', (select count(*) from public.profiles
                     where created_at > now() - interval '7 days'),
    'groups', (select count(*) from public.groups),
    'tasks', (select count(*) from public.tasks),
    'phones', (select count(*) from public.device_tokens),
    'open_reports', (select count(*) from public.reports where status = 'open')
  );
end;
$$;

-- ---------------------------------------------------------------- delete account

-- Removes the caller and everything that is only theirs. Groups they own pass
-- to another member (an admin first, then the longest-standing member); a
-- group with nobody else in it is deleted.
create function public.delete_my_account()
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  r record;
  v_heir uuid;
begin
  if v_user is null then
    raise exception 'Not signed in';
  end if;

  for r in select id from public.groups where owner_id = v_user loop
    select user_id into v_heir
    from public.group_members
    where group_id = r.id and user_id <> v_user
    order by case role when 'admin' then 0 when 'member' then 1 else 2 end,
             joined_at
    limit 1;

    if v_heir is null then
      delete from public.groups where id = r.id;
    else
      update public.groups set owner_id = v_heir where id = r.id;
      update public.group_members set role = 'owner'
      where group_id = r.id and user_id = v_heir;
    end if;
  end loop;

  -- A task assigned only to this person would otherwise silently become a
  -- task for everyone once their profile is gone.
  delete from public.tasks where assigned_to = v_user;

  -- Cascades to the profile, memberships, progress and device tokens.
  delete from auth.users where id = v_user;
end;
$$;

-- ---------------------------------------------------------------- grants

revoke execute on all functions in schema public from public, anon;

grant execute on function
  public.remove_member(uuid, uuid, boolean),
  public.list_blocked_members(uuid),
  public.unblock_member(uuid, uuid),
  public.is_staff(),
  public.submit_report(uuid, text, uuid),
  public.list_reports(public.report_status),
  public.resolve_report(uuid, text),
  public.admin_stats(),
  public.delete_my_account()
  to authenticated;
