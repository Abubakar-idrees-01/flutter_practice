-- Tasks API (list, done, snooze, progress) and the notification pipeline.
--
-- Pipeline: database writes rows into `notification_outbox`; the `push` edge
-- function claims them and delivers through Firebase Cloud Messaging. A cron
-- job runs every minute for reminders, snoozes, overdue alerts and repeating
-- tasks, so notifications arrive even when nobody has the app open.

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

-- ---------------------------------------------------------------- tasks

alter table public.tasks
  add column reminded_at timestamptz,
  add column overdue_notified_at timestamptz,
  add constraint tasks_recurrence_needs_due
    check (recurrence = 'none' or due_at is not null),
  add constraint tasks_remind_before_due
    check (remind_at is null or due_at is null or remind_at <= due_at);

-- Clients may only write the user-facing columns; bookkeeping columns are
-- maintained by the server.
revoke insert, update on public.tasks from authenticated;
grant insert (group_id, title, description, priority, due_at, remind_at,
              recurrence, assigned_to, created_by)
  on public.tasks to authenticated;
grant update (title, description, priority, due_at, remind_at, recurrence,
              assigned_to)
  on public.tasks to authenticated;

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

-- p_task_id: that one task. p_group_id: every task of the group. Neither:
-- the caller's own to-do list across all groups.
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
  done_count int,
  target_count int,
  can_act boolean,
  can_edit boolean
)
language sql stable security definer set search_path = ''
as $$
  select
    t.id, t.group_id, g.name, t.title, t.description, t.priority,
    t.due_at, t.remind_at, t.recurrence,
    t.assigned_to, ap.full_name, t.created_by, t.created_at,
    s.completed_at, s.snoozed_until,
    (select count(*)::int from public.task_states x
     where x.task_id = t.id and x.completed_at is not null
       and (t.assigned_to is null or x.user_id = t.assigned_to)),
    case when t.assigned_to is not null then 1
         else (select count(*)::int from public.group_members x
               where x.group_id = t.group_id and x.role <> 'viewer') end,
    (m.role <> 'viewer'
       and (t.assigned_to is null or t.assigned_to = (select auth.uid()))),
    (m.role in ('owner', 'admin')
       or (t.created_by = (select auth.uid())
           and m.role = 'member' and g.members_can_create_tasks))
  from public.tasks t
  join public.group_members m
    on m.group_id = t.group_id and m.user_id = (select auth.uid())
  join public.groups g on g.id = t.group_id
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

create function public.set_task_done(p_task_id uuid, p_done boolean)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.can_act_on_task(p_task_id) then
    raise exception 'You cannot change this task';
  end if;

  insert into public.task_states (task_id, user_id, completed_at, snoozed_until)
  values (p_task_id, auth.uid(), case when p_done then now() end, null)
  on conflict (task_id, user_id) do update
    set completed_at = excluded.completed_at,
        snoozed_until = null;
end;
$$;

create function public.snooze_task(p_task_id uuid, p_until timestamptz)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.can_act_on_task(p_task_id) then
    raise exception 'You cannot change this task';
  end if;
  if p_until <= now() or p_until > now() + interval '30 days' then
    raise exception 'Pick a snooze time in the next 30 days';
  end if;
  if exists (select 1 from public.task_states
             where task_id = p_task_id and user_id = auth.uid()
               and completed_at is not null) then
    raise exception 'This task is already done';
  end if;

  insert into public.task_states (task_id, user_id, snoozed_until)
  values (p_task_id, auth.uid(), p_until)
  on conflict (task_id, user_id) do update
    set snoozed_until = excluded.snoozed_until;
end;
$$;

-- Everyone the task is for, with when they finished it (null = not yet).
create function public.task_progress(p_task_id uuid)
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
    and public.can_view_task(p_task_id)
    and case when t.assigned_to is not null then m.user_id = t.assigned_to
             else m.role <> 'viewer' end
  order by s.completed_at nulls last, lower(p.full_name)
  limit 300;
$$;

-- ---------------------------------------------------------------- outbox

create table public.notification_outbox (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  task_id uuid references public.tasks (id) on delete cascade,
  kind text not null,
  title text not null,
  body text not null,
  created_at timestamptz not null default now()
);

-- Server-only settings. The push secret is generated here, inside the
-- database, so it never appears in source control.
create table public.internal_settings (
  key text primary key,
  value text not null
);

alter table public.notification_outbox enable row level security;
alter table public.internal_settings enable row level security;
revoke all on public.notification_outbox, public.internal_settings
  from anon, authenticated;

insert into public.internal_settings (key, value) values
  ('push_url', 'https://vkidbfilryvrkjqulfml.supabase.co/functions/v1/push'),
  ('push_secret', encode(extensions.gen_random_bytes(24), 'hex'));

-- Queues one notification per person the task is for.
--   'assigned' : everyone it is for (minus p_except_user)
--   'reminder' / 'overdue' : only people who have not finished it
--   'snooze'   : p_only_user, when their snooze ends
create function public.queue_task_notification(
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
  else
    v_title := 'Reminder: ' || v_task.title;
    v_body := v_group || ' · Tap to mark it done or snooze.';
  end if;

  insert into public.notification_outbox (user_id, task_id, kind, title, body)
  select m.user_id, v_task.id, p_kind, v_title, v_body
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

-- Asks the edge function to deliver the outbox. Never raises: a push outage
-- must not block saving a task.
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

create function public.tasks_after_write()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public.queue_task_notification(new.id, 'assigned', null, auth.uid());
    perform public.kick_push();
  elsif new.assigned_to is not null
        and new.assigned_to is distinct from old.assigned_to then
    perform public.queue_task_notification(
      new.id, 'assigned', new.assigned_to, auth.uid());
    perform public.kick_push();
  end if;
  return null;
end;
$$;

create trigger tasks_after_write
  after insert or update on public.tasks
  for each row execute function public.tasks_after_write();

-- Runs every minute.
create function public.process_due_notifications()
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  r record;
  v_step interval;
  v_due timestamptz;
  v_remind timestamptz;
  v_guard int;
begin
  -- Reminders. The 12 hour window stops a long outage from sending stale ones.
  for r in
    select id from public.tasks
    where remind_at <= now() and reminded_at is null
      and remind_at > now() - interval '12 hours'
    for update skip locked
  loop
    perform public.queue_task_notification(r.id, 'reminder');
    update public.tasks set reminded_at = now() where id = r.id;
  end loop;

  -- Snoozes that have ended.
  for r in
    select task_id, user_id from public.task_states
    where snoozed_until <= now() and completed_at is null
    for update skip locked
  loop
    perform public.queue_task_notification(r.task_id, 'snooze', r.user_id);
    update public.task_states set snoozed_until = null
    where task_id = r.task_id and user_id = r.user_id;
  end loop;

  -- One-off tasks that just became overdue.
  for r in
    select id from public.tasks
    where recurrence = 'none' and due_at <= now()
      and overdue_notified_at is null
      and due_at > now() - interval '12 hours'
    for update skip locked
  loop
    perform public.queue_task_notification(r.id, 'overdue');
    update public.tasks set overdue_notified_at = now() where id = r.id;
  end loop;

  -- Repeating tasks: move to the next occurrence and reset everyone's progress.
  for r in
    select id, recurrence, due_at, remind_at from public.tasks
    where recurrence <> 'none' and due_at <= now()
    for update skip locked
  loop
    v_step := case r.recurrence
      when 'daily' then interval '1 day'
      when 'weekly' then interval '7 days'
      else interval '1 month'
    end;
    v_due := r.due_at;
    v_remind := r.remind_at;
    v_guard := 0;
    while v_due <= now() and v_guard < 5000 loop
      v_due := v_due + v_step;
      v_remind := v_remind + v_step;
      v_guard := v_guard + 1;
    end loop;

    update public.tasks
    set due_at = v_due, remind_at = v_remind,
        reminded_at = null, overdue_notified_at = null
    where id = r.id;
    delete from public.task_states where task_id = r.id;
  end loop;

  delete from public.group_join_attempts
  where attempted_at < now() - interval '1 day';

  if exists (select 1 from public.notification_outbox) then
    perform public.kick_push();
  end if;
end;
$$;

-- Hands pending notifications (with each user's device tokens) to the edge
-- function and removes them from the outbox in the same statement, so two
-- overlapping runs never deliver the same row twice.
create function public.claim_notifications(p_limit int default 200)
returns table (
  id bigint,
  user_id uuid,
  task_id uuid,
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
  select c.id, c.user_id, c.task_id, c.kind, c.title, c.body,
         coalesce(
           (select array_agg(d.token) from public.device_tokens d
            where d.user_id = c.user_id),
           '{}'::text[])
  from claimed c;
$$;

-- ---------------------------------------------------------------- grants

revoke execute on all functions in schema public from public, anon;

grant execute on function
  public.list_tasks(uuid, uuid),
  public.set_task_done(uuid, boolean),
  public.snooze_task(uuid, timestamptz),
  public.task_progress(uuid)
  to authenticated;

-- Server-only functions: not callable by app users.
revoke execute on function
  public.queue_task_notification(uuid, text, uuid, uuid),
  public.kick_push(),
  public.process_due_notifications(),
  public.claim_notifications(int)
  from authenticated;

select cron.schedule(
  'whenly-notifications',
  '* * * * *',
  $$select public.process_due_notifications()$$
);
