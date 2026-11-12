-- Listing helpers for the groups screens. SECURITY DEFINER because member
-- counts must be visible to people who are not (yet) members.

create function public.my_groups()
returns table (
  id uuid,
  name text,
  description text,
  visibility public.group_visibility,
  members_can_create_tasks boolean,
  my_role public.group_role,
  member_count int,
  open_task_count int
)
language sql stable security definer set search_path = ''
as $$
  select
    g.id, g.name, g.description, g.visibility, g.members_can_create_tasks,
    m.role,
    (select count(*)::int from public.group_members x where x.group_id = g.id),
    (select count(*)::int
     from public.tasks t
     where t.group_id = g.id
       and (t.assigned_to is null or t.assigned_to = (select auth.uid()))
       and not exists (
         select 1 from public.task_states s
         where s.task_id = t.id
           and s.user_id = (select auth.uid())
           and s.completed_at is not null
       ))
  from public.group_members m
  join public.groups g on g.id = m.group_id
  where m.user_id = (select auth.uid())
  order by lower(g.name);
$$;

-- Public and private groups the caller has not joined. Hidden groups never
-- appear here.
create function public.search_groups(p_query text default '')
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
    and (
      btrim(coalesce(p_query, '')) = ''
      or g.name ilike '%' || replace(replace(replace(btrim(p_query),
           '\', '\\'), '%', '\%'), '_', '\_') || '%'
    )
  order by member_count desc, lower(g.name)
  limit 30;
$$;

revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;
