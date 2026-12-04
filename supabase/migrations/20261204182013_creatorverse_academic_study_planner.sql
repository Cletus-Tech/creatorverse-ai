-- CreatorVerse Academic personal study planner. Additive and user-owned.
create table if not exists public.academic_study_tasks (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 course_id uuid references public.academic_courses(id) on delete set null,
 title text not null check (char_length(trim(title)) between 1 and 180),
 description text,
 due_at timestamptz,
 priority text not null default 'normal' check (priority in ('low','normal','high')),
 completed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists academic_study_tasks_user_due_idx on public.academic_study_tasks(user_id,completed_at,due_at);
create index if not exists academic_study_tasks_course_idx on public.academic_study_tasks(course_id) where course_id is not null;
alter table public.academic_study_tasks enable row level security;
grant select,insert,update,delete on public.academic_study_tasks to authenticated;
create policy academic_study_tasks_own_read on public.academic_study_tasks for select to authenticated using(user_id=(select auth.uid()));
create policy academic_study_tasks_own_insert on public.academic_study_tasks for insert to authenticated with check(user_id=(select auth.uid()));
create policy academic_study_tasks_own_update on public.academic_study_tasks for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy academic_study_tasks_own_delete on public.academic_study_tasks for delete to authenticated using(user_id=(select auth.uid()));
