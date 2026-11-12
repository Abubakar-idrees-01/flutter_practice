-- Ringing alarms: a task can ask phones to ring like an alarm clock at its
-- reminder time (and when a snooze ends) instead of showing a plain
-- notification.

alter table public.tasks
  add column ring_alarm boolean not null default false;

grant insert (ring_alarm), update (ring_alarm)
  on public.tasks to authenticated;

-- The return type changes (ring_alarm), so the function is recreated.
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
  ring_alarm boolean,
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
    t.due_at, t.remind_at, t.recurrence, t.ring_alarm,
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

revoke execute on function public.list_tasks(uuid, uuid) from public, anon;
grant execute on function public.list_tasks(uuid, uuid) to authenticated;

-- Queues one notification per person the task is for.
--   'assigned' : everyone it is for (minus p_except_user)
--   'reminder' / 'overdue' : only people who have not finished it
--   'snooze'   : p_only_user, when their snooze ends
-- A reminder or snooze for a task with ring_alarm is stored as kind 'alarm'.
create or replace function public.queue_task_notification(
  p_task_id uuid,
  p_kind text,
  p_only_user uuid default null,
  p_except_user uuid default null
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_task public.tasks;
  v_group text;
  v_title text;
  v_body text;
  v_kind text := p_kind;
begin
  select * into v_task from public.tasks where id = p_task_id;
  if not found then
    return;
  end if;
  select name into v_group from public.groups where id = v_task.group_id;

  if p_kind = 'assigned' then
    v_title := 'New task in ' || v_group;
    v_body := v_task.title;
  elsif p_kind = 'overdue' then
    v_title := 'Overdue: ' || v_task.title;
    v_body := 'The deadline has passed in ' || v_group || '.';
  elsif v_task.ring_alarm then
    -- Delivered as a silent wake-up; the app rings the alarm itself.
    v_kind := 'alarm';
    v_title := v_task.title;
    v_body := v_group;
  else
    v_title := 'Reminder: ' || v_task.title;
    v_body := v_group || ' · Tap to mark it done or snooze.';
  end if;

  insert into public.notification_outbox (user_id, task_id, kind, title, body)
  select m.user_id, v_task.id, v_kind, v_title, v_body
  from public.group_members m
  where m.group_id = v_task.group_id
    and m.role <> 'viewer'
    and (v_task.assigned_to is null or m.user_id = v_task.assigned_to)
    and (p_only_user is null or m.user_id = p_only_user)
    and (p_except_user is null or m.user_id <> p_except_user)
    and (
      p_kind = 'assigned'
      or not exists (
        select 1 from public.task_states s
        where s.task_id = v_task.id and s.user_id = m.user_id
          and (s.completed_at is not null
               -- Someone who snoozed gets their own notification later.
               or (p_kind <> 'snooze' and s.snoozed_until > now()))
      )
    );
end;
$$;

revoke execute on function
  public.queue_task_notification(uuid, text, uuid, uuid)
  from public, anon, authenticated;
