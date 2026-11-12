-- Who finished a task is private by default. The owner and admins always see
-- it; members only see it on tasks where an owner/admin turned it on.

alter table public.tasks
  add column show_progress boolean not null default false;

grant insert (show_progress), update (show_progress)
  on public.tasks to authenticated;

create function public.can_see_task_progress(p_task_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.tasks t
    join public.group_members m
      on m.group_id = t.group_id and m.user_id = (select auth.uid())
    where t.id = p_task_id
      and (m.role in ('owner', 'admin') or t.show_progress)
  );
$$;

-- Before this, any member could read every member's progress rows.
drop policy task_states_select on public.task_states;
create policy task_states_select on public.task_states
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or public.can_see_task_progress(task_id)
  );

create or replace function public.tasks_before_write()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    new.group_id := old.group_id;
    new.created_by := old.created_by;
    new.created_at := old.created_at;
    new.updated_at := now();
    -- A changed time must notify again.
    if new.remind_at is distinct from old.remind_at then
      new.reminded_at := null;
    end if;
    if new.due_at is distinct from old.due_at then
      new.overdue_notified_at := null;
    end if;
  end if;

  -- Only the owner or an admin decides whether members see who finished.
  -- (auth.uid() is null for the server's own updates, which are allowed.)
  if auth.uid() is not null
     and ((tg_op = 'INSERT' and new.show_progress)
          or (tg_op = 'UPDATE'
              and new.show_progress is distinct from old.show_progress))
     and coalesce(
           public.my_group_role(new.group_id) not in ('owner', 'admin'), true)
  then
    raise exception 'Only the owner or an admin can change who sees progress';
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

-- The return type changes (new columns), so the function is recreated.
drop function public.list_tasks(uuid, uuid);

create function public.list_tasks(
  p_group_id uuid default null,
  p_task_id uuid default null
)
returns table (
  id uuid,
  group_id uuid,
  group_name text,
  title text,
  description text,
  priority public.task_priority,
  due_at timestamptz,
  remind_at timestamptz,
  recurrence public.task_recurrence,
  assigned_to uuid,
  assignee_name text,
  created_by uuid,
  created_at timestamptz,
  my_completed_at timestamptz,
  my_snoozed_until timestamptz,
  show_progress boolean,
  can_see_progress boolean,
  -- Null when the caller may not see other people's progress.
  done_count int,
  target_count int,
  can_act boolean,
  can_edit boolean,
  can_manage boolean
)
language sql stable security definer set search_path = ''
as $$
  select
    t.id, t.group_id, g.name, t.title, t.description, t.priority,
    t.due_at, t.remind_at, t.recurrence,
    t.assigned_to, ap.full_name, t.created_by, t.created_at,
    s.completed_at, s.snoozed_until,
    t.show_progress,
    v.visible,
    case when v.visible then
      (select count(*)::int from public.task_states x
       where x.task_id = t.id and x.completed_at is not null
         and (t.assigned_to is null or x.user_id = t.assigned_to))
    end,
    case when not v.visible then null
         when t.assigned_to is not null then 1
         else (select count(*)::int from public.group_members x
               where x.group_id = t.group_id and x.role <> 'viewer') end,
    (m.role <> 'viewer'
       and (t.assigned_to is null or t.assigned_to = (select auth.uid()))),
    (m.role in ('owner', 'admin')
       or (t.created_by = (select auth.uid())
           and m.role = 'member' and g.members_can_create_tasks)),
    m.role in ('owner', 'admin')
  from public.tasks t
  join public.group_members m
    on m.group_id = t.group_id and m.user_id = (select auth.uid())
  join public.groups g on g.id = t.group_id
  cross join lateral (
    select (m.role in ('owner', 'admin') or t.show_progress) as visible
  ) v
  left join public.profiles ap on ap.id = t.assigned_to
  left join public.task_states s
    on s.task_id = t.id and s.user_id = (select auth.uid())
  where case
    when p_task_id is not null then t.id = p_task_id
    when p_group_id is not null then t.group_id = p_group_id
    else m.role <> 'viewer'
         and (t.assigned_to is null or t.assigned_to = (select auth.uid()))
  end
  order by t.due_at nulls last, t.created_at desc
  limit 500;
$$;

create or replace function public.task_progress(p_task_id uuid)
returns table (user_id uuid, full_name text, completed_at timestamptz)
language sql stable security definer set search_path = ''
as $$
  select m.user_id, p.full_name, s.completed_at
  from public.tasks t
  join public.group_members m on m.group_id = t.group_id
  join public.profiles p on p.id = m.user_id
  left join public.task_states s
    on s.task_id = t.id and s.user_id = m.user_id
  where t.id = p_task_id
    and public.can_see_task_progress(p_task_id)
    and case when t.assigned_to is not null then m.user_id = t.assigned_to
             else m.role <> 'viewer' end
  order by s.completed_at nulls last, lower(p.full_name)
  limit 300;
$$;

revoke execute on function
  public.list_tasks(uuid, uuid),
  public.can_see_task_progress(uuid)
  from public, anon;
grant execute on function
  public.list_tasks(uuid, uuid),
  public.can_see_task_progress(uuid)
  to authenticated;
