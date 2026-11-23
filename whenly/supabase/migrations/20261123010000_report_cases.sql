-- Staff tools, part 2: report types, one "case" per reported group or member
-- (all its reports together), an importance level per case, warnings, and
-- timed bans from a report.
--
-- A case is every open report about the same target: a whole group
-- (reported_user_id null), or one member of a group.

create type public.report_category as enum (
  'spam', 'harassment', 'inappropriate', 'scam', 'other'
);

alter table public.reports
  add column category public.report_category not null default 'other',
  -- Set on every open report in a case when its person gets a warning.
  add column warned_at timestamptz;

create index reports_open_target_idx
  on public.reports (group_id, reported_user_id) where status = 'open';

-- The app writes the type's label at the start of the reason.
create function public.report_category_from_reason(p_reason text)
returns public.report_category
language sql immutable set search_path = ''
as $$
  select (case
    when p_reason ilike 'spam%' then 'spam'
    when p_reason ilike 'harassment%' then 'harassment'
    when p_reason ilike 'inappropriate%' then 'inappropriate'
    when p_reason ilike 'scam%' then 'scam'
    else 'other' end)::public.report_category;
$$;

update public.reports
set category = public.report_category_from_reason(reason);

create function public.report_category_label(p_category public.report_category)
returns text
language sql immutable set search_path = ''
as $$
  select case p_category
    when 'spam' then 'Spam or advertising'
    when 'harassment' then 'Harassment or hate'
    when 'inappropriate' then 'Inappropriate content'
    when 'scam' then 'Scam or fraud'
    else 'Something else' end;
$$;

-- 3 high, 2 medium, 1 low.
create function public.report_severity(p_category public.report_category)
returns int
language sql immutable set search_path = ''
as $$
  select case p_category
    when 'harassment' then 3
    when 'scam' then 3
    when 'inappropriate' then 2
    else 1 end;
$$;

-- True when report r is in the same case as report v.
create function public.same_report_case(r public.reports, v public.reports)
returns boolean
language sql immutable set search_path = ''
as $$
  select r.reported_user_id is not distinct from v.reported_user_id
     and (r.group_id = v.group_id
          or (r.group_id is null and v.group_id is null
              and r.group_name = v.group_name));
$$;

-- The person a case is about: the reported member, or the group's owner.
create function public.report_case_target(v public.reports)
returns uuid
language sql stable security definer set search_path = ''
as $$
  select coalesce(
    v.reported_user_id,
    (select owner_id from public.groups where id = v.group_id));
$$;

-- "Spam or advertising, Scam or fraud" for the open reports in a case.
create function public.report_case_reasons(v public.reports)
returns text
language sql stable security definer set search_path = ''
as $$
  select coalesce(string_agg(public.report_category_label(c), ', ' order by c), '')
  from (
    select distinct r.category as c from public.reports r
    where r.status = 'open' and public.same_report_case(r, v)
  ) x;
$$;

-- Sends the warning for the case that report p_report_id belongs to.
-- p_ban_days: the ban the warning threatens (null: permanent).
-- p_auto: sent by the automatic rule rather than by staff.
create function public.warn_report_case(
  p_report_id uuid,
  p_ban_days int,
  p_note text,
  p_by uuid,
  p_auto boolean
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v public.reports;
  v_target uuid;
  v_name text;
  v_title text;
  v_body text;
begin
  select * into v from public.reports where id = p_report_id;
  v_target := public.report_case_target(v);
  if v_target is null then
    raise exception 'There is nobody to warn for this report';
  end if;
  if exists (select 1 from public.profiles
             where id = v_target and app_role <> 'user') then
    if p_auto then
      return;
    end if;
    raise exception 'Staff accounts cannot be warned here';
  end if;

  v_name := coalesce(
    (select name from public.groups where id = v.group_id), v.group_name);

  if v.reported_user_id is null then
    v_title := 'Your group "' || v_name || '" was reported';
  else
    v_title := 'You were reported in "' || v_name || '"';
  end if;

  v_body := 'People reported this for: ' || public.report_case_reasons(v) ||
    E'.\n\nPlease fix this and follow the Whenly rules. ' ||
    case
      when p_auto then 'If it continues, your account may be banned.'
      when p_ban_days is null then
        'If it continues, your account will be banned permanently.'
      else 'If it continues, your account will be banned for ' ||
           p_ban_days || ' day' ||
           case when p_ban_days = 1 then '' else 's' end || '.'
    end ||
    case when nullif(btrim(coalesce(p_note, '')), '') is null then ''
         else E'\n\nNote from the Whenly team: ' || btrim(p_note) end;

  perform public.send_notice(v_target, 'warning', v_title, v_body, p_by);

  update public.reports r set warned_at = now()
  where r.status = 'open' and public.same_report_case(r, v);

  perform public.log_admin(
    p_by,
    'warn',
    case when p_auto then 'Automatic warning to ' else 'Warned ' end ||
      public.display_name(v_target) ||
      case when v.reported_user_id is null then ' (owner of "' || v_name || '")'
           else ' in "' || v_name || '"' end);
end;
$$;

-- ---------------------------------------------------------------- submitting

-- p_category is the report type; older app versions leave it out and the
-- server reads it from the reason.
drop function public.submit_report(uuid, text, uuid);

create function public.submit_report(
  p_group_id uuid,
  p_reason text,
  p_user_id uuid default null,
  p_category public.report_category default null
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_name text;
  v_visibility public.group_visibility;
  v_member boolean;
  v_report uuid;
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

  insert into public.reports
    (reporter_id, group_id, group_name, reported_user_id, reason, category)
  values (
    v_user, p_group_id, v_name, p_user_id, left(btrim(p_reason), 500),
    coalesce(p_category, public.report_category_from_reason(p_reason)))
  returning id into v_report;

  -- Automatic warning: once 3 different people have reported the same group
  -- or member, and nobody has warned them about it yet. One report alone
  -- never warns anyone, so a single angry user cannot scare people.
  if (select count(distinct r.reporter_id) from public.reports r, public.reports v
      where v.id = v_report and r.status = 'open'
        and public.same_report_case(r, v)) >= 3
     and not exists (
       select 1 from public.reports r, public.reports v
       where v.id = v_report and r.status = 'open' and r.warned_at is not null
         and public.same_report_case(r, v))
  then
    perform public.warn_report_case(v_report, null, null, null, true);
  end if;
end;
$$;

-- ---------------------------------------------------------------- listing

drop function public.list_reports(public.report_status);

-- One row per case. Open cases come most important first; closed ones newest
-- first, one row per staff decision.
create function public.list_report_cases(p_open boolean default true)
returns table (
  report_id uuid,
  group_id uuid,
  group_name text,
  member_count int,
  owner_name text,
  reported_user_id uuid,
  reported_user_name text,
  report_count int,
  reporter_count int,
  categories text[],
  priority text,
  first_at timestamptz,
  last_at timestamptz,
  warned_at timestamptz,
  resolution text,
  resolved_at timestamptz,
  reports jsonb
)
language plpgsql stable security definer set search_path = ''
as $$
#variable_conflict use_column
begin
  if not public.is_staff() then
    raise exception 'Staff only';
  end if;
  return query
    with c as (
      select
        (array_agg(r.id order by r.created_at desc))[1] as report_id,
        (array_agg(r.group_id))[1] as group_id,
        (array_agg(r.group_name order by r.created_at desc))[1] as group_name,
        r.reported_user_id,
        count(*)::int as report_count,
        count(distinct r.reporter_id)::int as reporter_count,
        array_agg(distinct r.category::text) as categories,
        max(public.report_severity(r.category)) as severity,
        min(r.created_at) as first_at,
        max(r.created_at) as last_at,
        max(r.warned_at) as warned_at,
        max(r.resolution) as resolution,
        max(r.resolved_at) as resolved_at,
        jsonb_agg(jsonb_build_object(
          'id', r.id,
          'reason', r.reason,
          'category', r.category,
          'reporter_name', rp.full_name,
          'created_at', r.created_at
        ) order by r.created_at desc) as reports
      from public.reports r
      left join public.profiles rp on rp.id = r.reporter_id
      where (r.status = 'open') = p_open
      group by
        coalesce(r.group_id::text, r.group_name),
        r.reported_user_id,
        case when p_open then null else r.resolved_at end
    ),
    p as (
      select c.*,
        case when c.severity >= 3 or c.reporter_count >= 5 then 'high'
             when c.severity = 2 then 'medium'
             else 'low' end as priority
      from c
    )
    select
      p.report_id,
      g.id,
      coalesce(g.name, p.group_name),
      (select count(*)::int from public.group_members m where m.group_id = g.id),
      op.full_name,
      p.reported_user_id,
      tp.full_name,
      p.report_count,
      p.reporter_count,
      p.categories,
      p.priority,
      p.first_at,
      p.last_at,
      p.warned_at,
      p.resolution,
      p.resolved_at,
      p.reports
    from p
    left join public.groups g on g.id = p.group_id
    left join public.profiles op on op.id = g.owner_id
    left join public.profiles tp on tp.id = p.reported_user_id
    order by
      case when p_open
           then case p.priority when 'high' then 3 when 'medium' then 2 else 1 end
           end desc nulls last,
      case when p_open then p.reporter_count end desc nulls last,
      case when p_open then p.last_at else p.resolved_at end desc
    limit 200;
end;
$$;

-- ---------------------------------------------------------------- actions

drop function public.resolve_report(uuid, text);

-- Acts on the whole case that p_report_id belongs to.
--   'dismiss'      : close it, nothing happens to anyone
--   'warn'         : send the person a warning; the case stays open
--   'ban'          : ban the reported member, or the group's owner, for
--                    p_ban_days (null: permanently), and close the case
--   'delete_group' : delete the group and close every open report about it
-- p_note is an optional message from staff, added to warnings and bans.
create function public.act_on_report(
  p_report_id uuid,
  p_action text,
  p_ban_days int default null,
  p_note text default null
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v public.reports;
  v_target uuid;
  v_name text;
  v_reasons text;
  v_resolution text;
begin
  if not public.is_staff() then
    raise exception 'Staff only';
  end if;

  select * into v from public.reports where id = p_report_id for update;
  if not found then
    raise exception 'Report not found';
  end if;
  if v.status <> 'open' then
    raise exception 'This report is already closed';
  end if;
  if p_ban_days is not null and p_ban_days < 1 then
    raise exception 'A ban must last at least one day';
  end if;

  v_name := coalesce(
    (select name from public.groups where id = v.group_id), v.group_name);
  v_reasons := public.report_case_reasons(v);
  v_target := public.report_case_target(v);

  if p_action = 'warn' then
    perform public.warn_report_case(p_report_id, p_ban_days, p_note, v_actor, false);
    return;
  end if;

  if p_action = 'dismiss' then
    update public.reports r
    set status = 'dismissed', resolution = 'Dismissed',
        resolved_by = v_actor, resolved_at = now()
    where r.status = 'open' and public.same_report_case(r, v);
    perform public.log_admin(v_actor, 'dismiss',
      'Dismissed reports about ' ||
      case when v.reported_user_id is null then 'group "' || v_name || '"'
           else public.display_name(v.reported_user_id) ||
                ' in "' || v_name || '"' end);
    return;
  end if;

  if p_action = 'ban' then
    if v_target is null then
      raise exception 'There is nobody left to ban for this report';
    end if;
    perform public.ban_account(
      v_target, p_ban_days,
      v_reasons ||
        case when nullif(btrim(coalesce(p_note, '')), '') is null then ''
             else ' (' || btrim(p_note) || ')' end,
      v_actor);
    v_resolution := case when p_ban_days is null then 'Account banned permanently'
                         else 'Account banned for ' || p_ban_days || ' day' ||
                              case when p_ban_days = 1 then '' else 's' end end;
    update public.reports r
    set status = 'resolved', resolution = v_resolution,
        resolved_by = v_actor, resolved_at = now()
    where r.status = 'open' and public.same_report_case(r, v);
    perform public.log_admin(v_actor, 'ban',
      v_resolution || ': ' || public.display_name(v_target) ||
      ' (reported in "' || v_name || '")');
    return;
  end if;

  if p_action = 'delete_group' then
    if v.group_id is null then
      raise exception 'This group was already deleted';
    end if;
    -- Every open report about the group, its members' too, ends here.
    update public.reports r
    set status = 'resolved', resolution = 'Group deleted',
        resolved_by = v_actor, resolved_at = now()
    where r.status = 'open' and r.group_id = v.group_id;

    if v_target is not null and v.reported_user_id is null then
      perform public.send_notice(
        v_target, 'warning', 'Your group "' || v_name || '" was removed',
        'It broke the Whenly rules: ' || v_reasons || '.' ||
        case when nullif(btrim(coalesce(p_note, '')), '') is null then ''
             else E'\n\nNote from the Whenly team: ' || btrim(p_note) end,
        v_actor);
    end if;

    delete from public.groups where id = v.group_id;
    perform public.log_admin(v_actor, 'delete_group',
      'Deleted group "' || v_name || '"');
    return;
  end if;

  raise exception 'Unknown action';
end;
$$;

-- ---------------------------------------------------------------- stats

create or replace function public.admin_stats()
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
    'open_reports', (select count(*) from public.reports where status = 'open'),
    'banned', (select count(*) from public.account_bans
               where banned_until > now())
  );
end;
$$;

-- ---------------------------------------------------------------- grants

revoke execute on all functions in schema public from public, anon;

grant execute on function
  public.submit_report(uuid, text, uuid, public.report_category),
  public.list_report_cases(boolean),
  public.act_on_report(uuid, text, int, text)
  to authenticated;

-- Server-only.
revoke execute on function
  public.report_case_target(public.reports),
  public.report_case_reasons(public.reports),
  public.warn_report_case(uuid, int, text, uuid, boolean)
  from authenticated;
