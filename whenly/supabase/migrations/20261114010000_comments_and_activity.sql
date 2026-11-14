-- Comments on tasks, and a per-group activity log for owners and admins.

-- ---------------------------------------------------------------- comments

create table public.task_comments (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.tasks (id) on delete cascade,
  user_id uuid default auth.uid() references public.profiles (id) on delete set null,
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  created_at timestamptz not null default now()
);
create index task_comments_task_idx on public.task_comments (task_id, created_at);

alter table public.task_comments enable row level security;
revoke all on public.task_comments from anon, authenticated;
grant select, delete on public.task_comments to authenticated;
grant insert (task_id, body, user_id) on public.task_comments to authenticated;

-- Viewers can read comments but not write them.
create function public.can_comment_on_task(p_task_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.tasks t
    join public.group_members m
      on m.group_id = t.group_id and m.user_id = (select auth.uid())
    where t.id = p_task_id and m.role <> 'viewer'
  );
$$;

create function public.can_manage_task_group(p_task_id uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1
    from public.tasks t
    join public.group_members m
      on m.group_id = t.group_id and m.user_id = (select auth.uid())
    where t.id = p_task_id and m.role in ('owner', 'admin')
  );
$$;

create policy task_comments_select on public.task_comments
  for select to authenticated
  using (public.can_view_task(task_id));

create policy task_comments_insert on public.task_comments
  for insert to authenticated
  with check (
    user_id = (select auth.uid()) and public.can_comment_on_task(task_id)
  );

-- Your own comment, or any comment if you run the group.
create policy task_comments_delete on public.task_comments
  for delete to authenticated
  using (
    user_id = (select auth.uid()) or public.can_manage_task_group(task_id)
  );

-- ---------------------------------------------------------------- activity

create table public.group_activity (
  id bigint generated always as identity primary key,
  group_id uuid not null references public.groups (id) on delete cascade,
  actor_id uuid references public.profiles (id) on delete set null,
  kind text not null,
  summary text not null,
  created_at timestamptz not null default now()
);
create index group_activity_group_idx
  on public.group_activity (group_id, created_at desc);

alter table public.group_activity enable row level security;
revoke all on public.group_activity from anon, authenticated;
grant select on public.group_activity to authenticated;

-- Membership changes are sensitive, so only the people who run the group
-- see the log.
create policy group_activity_select on public.group_activity
  for select to authenticated
  using (public.my_group_role(group_id) in ('owner', 'admin'));

create function public.log_group_activity(
  p_group_id uuid,
  p_kind text,
  p_summary text
)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  -- While a whole group is being deleted its members and tasks go too; there
  -- is nothing left to attach a log line to.
  if not exists (select 1 from public.groups where id = p_group_id) then
    return;
  end if;
  insert into public.group_activity (group_id, actor_id, kind, summary)
  values (p_group_id, auth.uid(), p_kind, left(p_summary, 300));
end;
$$;

create function public.display_name(p_user_id uuid)
returns text
language sql stable security definer set search_path = ''
as $$
  select coalesce(
    nullif((select full_name from public.profiles where id = p_user_id), ''),
    'Someone');
$$;

create function public.group_members_activity()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
begin
  if tg_op = 'INSERT' then
    perform public.log_group_activity(
      new.group_id, 'member_joined',
      case when new.role = 'owner'
           then public.display_name(new.user_id) || ' created the group'
           else public.display_name(new.user_id) || ' joined' end);
  elsif tg_op = 'DELETE' then
    perform public.log_group_activity(
      old.group_id, 'member_left',
      case when v_actor is null or v_actor = old.user_id
           then public.display_name(old.user_id) || ' left'
           else public.display_name(old.user_id) || ' was removed by '
                || public.display_name(v_actor) end);
  elsif new.role is distinct from old.role then
    perform public.log_group_activity(
      new.group_id, 'role_changed',
      public.display_name(new.user_id) || ' is now ' ||
      case new.role when 'owner' then 'the owner' when 'admin' then 'an admin'
                    when 'member' then 'a member' else 'a viewer' end);
  end if;
  return null;
end;
$$;

create trigger group_members_activity
  after insert or update or delete on public.group_members
  for each row execute function public.group_members_activity();

create function public.tasks_activity()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public.log_group_activity(
      new.group_id, 'task_created',
      public.display_name(auth.uid()) || ' added the task "' || new.title || '"');
  -- auth.uid() is null when the server itself removes a task.
  elsif auth.uid() is not null then
    perform public.log_group_activity(
      old.group_id, 'task_deleted',
      public.display_name(auth.uid()) || ' deleted the task "' || old.title || '"');
  end if;
  return null;
end;
$$;

create trigger tasks_activity
  after insert or delete on public.tasks
  for each row execute function public.tasks_activity();

create function public.groups_activity()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if new.visibility is distinct from old.visibility then
    perform public.log_group_activity(
      new.id, 'access_changed',
      public.display_name(auth.uid()) || ' made the group ' || new.visibility);
  end if;
  if new.name is distinct from old.name then
    perform public.log_group_activity(
      new.id, 'renamed',
      public.display_name(auth.uid()) || ' renamed the group to "' || new.name || '"');
  end if;
  return null;
end;
$$;

create trigger groups_activity
  after update on public.groups
  for each row execute function public.groups_activity();

-- Keep the log from growing without limit.
select cron.schedule(
  'whenly-activity-cleanup',
  '17 3 * * *',
  $$delete from public.group_activity
    where created_at < now() - interval '90 days'$$
);

-- ---------------------------------------------------------------- grants

revoke execute on all functions in schema public from public, anon;
revoke execute on function
  public.log_group_activity(uuid, text, text),
  public.display_name(uuid)
  from authenticated;
grant execute on function
  public.can_comment_on_task(uuid),
  public.can_manage_task_group(uuid)
  to authenticated;

alter publication supabase_realtime add table public.task_comments;
