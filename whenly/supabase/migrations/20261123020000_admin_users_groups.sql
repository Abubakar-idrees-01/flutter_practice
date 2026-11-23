-- Staff tools, part 3: find users and groups, ban and unban, staff roles,
-- direct warnings, announcements and the admin history.
--
-- Moderators and the super admin can use everything here, except: changing
-- staff roles, sending announcements and reading the history, which only the
-- super admin can do.

-- "%text%" for ILIKE, with the user's own % and _ taken literally.
create function public.like_pattern(p_query text)
returns text
language sql immutable set search_path = ''
as $$
  select '%' || replace(replace(replace(btrim(coalesce(p_query, '')),
           '\', '\\'), '%', '\%'), '_', '\_') || '%';
$$;

create function public.require_staff()
returns void
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.is_staff() then
    raise exception 'Staff only';
  end if;
end;
$$;

create function public.require_super_admin()
returns void
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.is_super_admin() then
    raise exception 'Only the super admin can do this';
  end if;
end;
$$;

-- ---------------------------------------------------------------- users

-- Newest first; with a query, matches on name or email.
create function public.admin_search_users(p_query text default '')
returns table (
  id uuid,
  full_name text,
  email text,
  app_role public.app_role,
  plan public.plan_tier,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  banned_until timestamptz,
  ban_reason text,
  group_count int,
  report_count int
)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.require_staff();
  return query
    select
      p.id, p.full_name, u.email::text, p.app_role, p.plan, p.created_at,
      u.last_sign_in_at,
      b.banned_until, b.reason,
      (select count(*)::int from public.group_members m where m.user_id = p.id),
      (select count(*)::int from public.reports r
       where r.reported_user_id = p.id
          or (r.reported_user_id is null
              and r.group_id in (select g.id from public.groups g
                                 where g.owner_id = p.id)))
    from public.profiles p
    join auth.users u on u.id = p.id
    left join public.account_bans b
      on b.user_id = p.id and b.banned_until > now()
    where btrim(coalesce(p_query, '')) = ''
       or p.full_name ilike public.like_pattern(p_query)
       or u.email ilike public.like_pattern(p_query)
    order by p.created_at desc
    limit 50;
end;
$$;

create function public.admin_user_groups(p_user_id uuid)
returns table (
  group_id uuid,
  name text,
  visibility public.group_visibility,
  role public.group_role,
  member_count int
)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.require_staff();
  return query
    select g.id, g.name, g.visibility, m.role,
           (select count(*)::int from public.group_members x
            where x.group_id = g.id)
    from public.group_members m
    join public.groups g on g.id = m.group_id
    where m.user_id = p_user_id
    order by case m.role when 'owner' then 0 when 'admin' then 1 else 2 end,
             lower(g.name);
end;
$$;

-- Super admin only. Makes someone a moderator or a normal user again. Super
-- admins themselves are only ever set directly in the database.
create function public.admin_set_role(p_user_id uuid, p_role public.app_role)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.require_super_admin();
  if p_role not in ('user', 'moderator') then
    raise exception 'You can only make someone a moderator or a normal user';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'You cannot change your own role';
  end if;
  if exists (select 1 from public.profiles
             where id = p_user_id and app_role = 'super_admin') then
    raise exception 'Another super admin can only be changed in the database';
  end if;
  if exists (select 1 from public.account_bans
             where user_id = p_user_id and banned_until > now())
     and p_role = 'moderator' then
    raise exception 'Unban this account before making it a moderator';
  end if;

  update public.profiles set app_role = p_role where id = p_user_id;
  if not found then
    raise exception 'Account not found';
  end if;

  perform public.log_admin(auth.uid(), 'role',
    public.display_name(p_user_id) || ' is now ' ||
    case p_role when 'moderator' then 'a moderator' else 'a normal user' end);
end;
$$;

-- p_days null bans permanently.
create function public.admin_ban_user(
  p_user_id uuid,
  p_days int,
  p_reason text
)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.require_staff();
  if p_user_id = auth.uid() then
    raise exception 'You cannot ban yourself';
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    raise exception 'Please write a reason';
  end if;
  perform public.ban_account(p_user_id, p_days, btrim(p_reason), auth.uid());
  perform public.log_admin(auth.uid(), 'ban',
    'Banned ' || public.display_name(p_user_id) ||
    case when p_days is null then ' permanently'
         else ' for ' || p_days || ' day' ||
              case when p_days = 1 then '' else 's' end end ||
    ': ' || btrim(p_reason));
end;
$$;

create function public.admin_unban_user(p_user_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.require_staff();
  if not exists (select 1 from public.account_bans where user_id = p_user_id) then
    raise exception 'This account is not banned';
  end if;
  perform public.unban_account(p_user_id, auth.uid());
  perform public.log_admin(auth.uid(), 'unban',
    'Unbanned ' || public.display_name(p_user_id));
end;
$$;

-- A warning not tied to a report. p_ban_days: the ban it threatens (null:
-- permanent).
create function public.admin_warn_user(
  p_user_id uuid,
  p_message text,
  p_ban_days int default null
)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform public.require_staff();
  if char_length(btrim(coalesce(p_message, ''))) < 3 then
    raise exception 'Please write what the warning is about';
  end if;
  if p_ban_days is not null and p_ban_days < 1 then
    raise exception 'A ban must last at least one day';
  end if;
  if exists (select 1 from public.profiles
             where id = p_user_id and app_role <> 'user') then
    raise exception 'Staff accounts cannot be warned';
  end if;
  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'Account not found';
  end if;

  perform public.send_notice(
    p_user_id, 'warning', 'Warning from the Whenly team',
    btrim(p_message) || E'\n\n' ||
    case when p_ban_days is null
         then 'If this continues, your account will be banned permanently.'
         else 'If this continues, your account will be banned for ' ||
              p_ban_days || ' day' ||
              case when p_ban_days = 1 then '' else 's' end || '.' end,
    auth.uid());
  perform public.log_admin(auth.uid(), 'warn',
    'Warned ' || public.display_name(p_user_id) || ': ' || btrim(p_message));
end;
$$;

create function public.admin_list_bans()
returns table (
  user_id uuid,
  full_name text,
  email text,
  reason text,
  banned_until timestamptz,
  banned_by_name text,
  created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.require_staff();
  return query
    select b.user_id, p.full_name, u.email::text, b.reason, b.banned_until,
           bp.full_name, b.created_at
    from public.account_bans b
    join public.profiles p on p.id = b.user_id
    join auth.users u on u.id = b.user_id
    left join public.profiles bp on bp.id = b.banned_by
    where b.banned_until > now()
    order by b.created_at desc
    limit 200;
end;
$$;

-- ---------------------------------------------------------------- groups

-- Every group, hidden and private ones too. Newest first.
create function public.admin_search_groups(p_query text default '')
returns table (
  id uuid,
  name text,
  description text,
  visibility public.group_visibility,
  owner_id uuid,
  owner_name text,
  member_count int,
  task_count int,
  open_report_count int,
  created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.require_staff();
  return query
    select g.id, g.name, g.description, g.visibility, g.owner_id, op.full_name,
           (select count(*)::int from public.group_members m where m.group_id = g.id),
           (select count(*)::int from public.tasks t where t.group_id = g.id),
           (select count(*)::int from public.reports r
            where r.group_id = g.id and r.status = 'open'),
           g.created_at
    from public.groups g
    left join public.profiles op on op.id = g.owner_id
    where btrim(coalesce(p_query, '')) = ''
       or g.name ilike public.like_pattern(p_query)
    order by g.created_at desc
    limit 50;
end;
$$;

create function public.admin_group_members(p_group_id uuid)
returns table (
  user_id uuid,
  full_name text,
  email text,
  role public.group_role,
  joined_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.require_staff();
  return query
    select m.user_id, p.full_name, u.email::text, m.role, m.joined_at
    from public.group_members m
    join public.profiles p on p.id = m.user_id
    join auth.users u on u.id = m.user_id
    where m.group_id = p_group_id
    order by case m.role when 'owner' then 0 when 'admin' then 1
                         when 'member' then 2 else 3 end,
             lower(p.full_name)
    limit 500;
end;
$$;

-- Deletes a group without a report; its open reports are closed and the
-- owner is told why.
create function public.admin_delete_group(p_group_id uuid, p_reason text)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_name text;
  v_owner uuid;
begin
  perform public.require_staff();
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    raise exception 'Please write a reason';
  end if;
  select name, owner_id into v_name, v_owner
  from public.groups where id = p_group_id;
  if v_name is null then
    raise exception 'Group not found';
  end if;

  update public.reports
  set status = 'resolved', resolution = 'Group deleted',
      resolved_by = auth.uid(), resolved_at = now()
  where group_id = p_group_id and status = 'open';

  perform public.send_notice(
    v_owner, 'warning', 'Your group "' || v_name || '" was removed',
    'Reason: ' || btrim(p_reason), auth.uid());

  delete from public.groups where id = p_group_id;
  perform public.log_admin(auth.uid(), 'delete_group',
    'Deleted group "' || v_name || '": ' || btrim(p_reason));
end;
$$;

-- ---------------------------------------------------------------- announcements

-- Super admin only, at most 5 a day. Returns how many people have a phone
-- linked to receive it as a notification (everyone sees it in the app).
create function public.admin_send_announcement(p_title text, p_body text)
returns int
language plpgsql security definer set search_path = ''
as $$
declare
  v_reach int;
begin
  perform public.require_super_admin();
  if char_length(btrim(coalesce(p_title, ''))) < 3
     or char_length(btrim(coalesce(p_body, ''))) < 3 then
    raise exception 'Please write a title and a message';
  end if;
  if (select count(*) from public.notices
      where user_id is null and created_at > now() - interval '1 day') >= 5 then
    raise exception 'You have sent 5 announcements today. Please wait until tomorrow.';
  end if;

  select count(distinct user_id)::int into v_reach from public.device_tokens;
  perform public.send_notice(null, 'announcement', btrim(p_title), btrim(p_body), auth.uid());
  perform public.log_admin(auth.uid(), 'announce',
    'Sent announcement "' || btrim(p_title) || '"');
  return v_reach;
end;
$$;

create function public.admin_list_announcements()
returns table (
  id bigint,
  title text,
  body text,
  created_at timestamptz,
  sent_by_name text
)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.require_staff();
  return query
    select n.id, n.title, n.body, n.created_at, p.full_name
    from public.notices n
    left join public.profiles p on p.id = n.created_by
    where n.user_id is null
    order by n.created_at desc
    limit 50;
end;
$$;

-- ---------------------------------------------------------------- history

-- Super admin only, so they can check what moderators did.
create function public.admin_list_log()
returns table (
  id bigint,
  action text,
  summary text,
  actor_name text,
  created_at timestamptz
)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  perform public.require_super_admin();
  return query
    select l.id, l.action, l.summary,
           case when l.actor_id is null then null
                else coalesce(nullif(p.full_name, ''), 'Deleted account') end,
           l.created_at
    from public.admin_log l
    left join public.profiles p on p.id = l.actor_id
    order by l.created_at desc
    limit 300;
end;
$$;

-- ---------------------------------------------------------------- grants

revoke execute on all functions in schema public from public, anon;

grant execute on function
  public.admin_search_users(text),
  public.admin_user_groups(uuid),
  public.admin_set_role(uuid, public.app_role),
  public.admin_ban_user(uuid, int, text),
  public.admin_unban_user(uuid),
  public.admin_warn_user(uuid, text, int),
  public.admin_list_bans(),
  public.admin_search_groups(text),
  public.admin_group_members(uuid),
  public.admin_delete_group(uuid, text),
  public.admin_send_announcement(text, text),
  public.admin_list_announcements(),
  public.admin_list_log()
  to authenticated;

revoke execute on function
  public.require_staff(),
  public.require_super_admin()
  from authenticated;
