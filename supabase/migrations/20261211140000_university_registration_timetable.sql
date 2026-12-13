alter table public.academic_student_profiles
 add column if not exists verification_status text not null default 'pending',
 add column if not exists verification_notes text,
 add column if not exists verified_by uuid references auth.users(id) on delete set null,
 add column if not exists verified_at timestamptz;
do $$ begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_student_profiles'::regclass and conname='academic_student_profiles_verification_status_check') then
  alter table public.academic_student_profiles add constraint academic_student_profiles_verification_status_check check(verification_status in ('pending','verified','rejected'));
 end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_student_profiles'::regclass and conname='academic_student_profiles_verified_requires_complete_check') then
  alter table public.academic_student_profiles add constraint academic_student_profiles_verified_requires_complete_check check(verification_status<>'verified' or profile_completed=true);
 end if;
end $$;

create or replace function public.guard_academic_student_profile_verification()
returns trigger language plpgsql set search_path=public,pg_temp as $$
declare is_admin boolean := false;
begin
 is_admin := coalesce(auth.role()='service_role',false) or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'));
 if not is_admin then
  if tg_op='INSERT' then
   new.verification_status:='pending';new.verification_notes:=null;new.verified_by:=null;new.verified_at:=null;
  elsif row(new.institution_id,new.faculty_id,new.department_id,new.programme_id,new.programme_level_id,new.academic_term_id,new.matric_number,new.admission_number,new.academic_year,new.semester)
    is distinct from row(old.institution_id,old.faculty_id,old.department_id,old.programme_id,old.programme_level_id,old.academic_term_id,old.matric_number,old.admission_number,old.academic_year,old.semester) then
   new.verification_status:='pending';new.verification_notes:=null;new.verified_by:=null;new.verified_at:=null;
  else
   new.verification_status:=old.verification_status;new.verification_notes:=old.verification_notes;new.verified_by:=old.verified_by;new.verified_at:=old.verified_at;
  end if;
 end if;
 new.profile_completed:=new.institution_id is not null and new.faculty_id is not null and new.department_id is not null and new.programme_id is not null and new.programme_level_id is not null and new.academic_term_id is not null;
 return new;
end;
$$;
drop trigger if exists academic_student_profile_verification_guard on public.academic_student_profiles;
create trigger academic_student_profile_verification_guard before insert or update on public.academic_student_profiles for each row execute function public.guard_academic_student_profile_verification();
drop policy if exists academic_student_profiles_admin_manage on public.academic_student_profiles;
create policy academic_student_profiles_admin_manage on public.academic_student_profiles for all to authenticated
using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')))
with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
grant select,insert,update on public.academic_student_profiles to authenticated;

create table if not exists public.academic_course_enrolments (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 course_id uuid not null references public.academic_courses(id) on delete cascade,
 term_id uuid not null references public.academic_terms(id) on delete cascade,
 status text not null default 'registered' check(status in ('registered','dropped','completed')),
 registered_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 unique(user_id,course_id,term_id)
);
create index if not exists academic_course_enrolments_user_term_idx on public.academic_course_enrolments(user_id,term_id,status);
alter table public.academic_course_enrolments enable row level security;
drop policy if exists academic_course_enrolments_read_own on public.academic_course_enrolments;
create policy academic_course_enrolments_read_own on public.academic_course_enrolments for select to authenticated using(user_id=(select auth.uid()));
drop policy if exists academic_course_enrolments_insert_own on public.academic_course_enrolments;
create policy academic_course_enrolments_insert_own on public.academic_course_enrolments for insert to authenticated
with check(user_id=(select auth.uid()) and status='registered' and exists(
 select 1 from public.academic_student_profiles p
 join public.academic_courses c on c.institution_id=p.institution_id
 where p.user_id=(select auth.uid()) and p.verification_status='verified' and p.profile_completed=true
 and p.academic_term_id=academic_course_enrolments.term_id
 and c.id=academic_course_enrolments.course_id and c.term_id=academic_course_enrolments.term_id
 and c.published=true and c.status='published'
 and (c.department_id is null or c.department_id=p.department_id)
 and (c.programme_id is null or c.programme_id=p.programme_id)
 and (c.programme_level_id is null or c.programme_level_id=p.programme_level_id)
));
drop policy if exists academic_course_enrolments_update_own on public.academic_course_enrolments;
create policy academic_course_enrolments_update_own on public.academic_course_enrolments for update to authenticated
using(user_id=(select auth.uid()) and status in ('registered','dropped'))
with check(user_id=(select auth.uid()) and status in ('registered','dropped'));
drop policy if exists academic_course_enrolments_admin_manage on public.academic_course_enrolments;
create policy academic_course_enrolments_admin_manage on public.academic_course_enrolments for all to authenticated
using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')))
with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create or replace function public.guard_academic_course_enrolment_update()
returns trigger language plpgsql set search_path=public,pg_temp as $$
declare is_admin boolean := false;
begin
 is_admin:=coalesce(auth.role()='service_role',false) or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'));
 if not is_admin then
  if tg_op='UPDATE' then
   if new.user_id is distinct from old.user_id or new.course_id is distinct from old.course_id or new.term_id is distinct from old.term_id then raise exception 'Students may only change the status of their own course registration.'; end if;
   if new.status not in ('registered','dropped') then raise exception 'Only an administrator can mark a course as completed.'; end if;
   new.registered_at:=old.registered_at;
  else new.registered_at:=now(); end if;
 end if;
 new.updated_at:=now();return new;
end;
$$;
drop trigger if exists academic_course_enrolment_update_guard on public.academic_course_enrolments;
create trigger academic_course_enrolment_update_guard before insert or update on public.academic_course_enrolments for each row execute function public.guard_academic_course_enrolment_update();
grant select,insert,update on public.academic_course_enrolments to authenticated;

create table if not exists public.academic_timetable_events (
 id uuid primary key default gen_random_uuid(),
 institution_id uuid not null references public.academic_institutions(id) on delete cascade,
 faculty_id uuid references public.academic_faculties(id) on delete set null,
 department_id uuid references public.academic_departments(id) on delete set null,
 programme_id uuid references public.academic_programmes(id) on delete set null,
 programme_level_id uuid references public.academic_programme_levels(id) on delete set null,
 term_id uuid references public.academic_terms(id) on delete set null,
 course_id uuid references public.academic_courses(id) on delete set null,
 title text not null check(length(trim(title)) between 3 and 180),description text,
 event_type text not null default 'lecture' check(event_type in ('lecture','tutorial','lab','exam','deadline','other')),
 starts_at timestamptz not null,ends_at timestamptz not null,venue text,room text,lecturer_name text,meeting_url text,
 published boolean not null default false,
 created_by uuid references auth.users(id) on delete set null,updated_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 constraint academic_timetable_event_time_check check(ends_at>starts_at),
 constraint academic_timetable_event_course_term_check check(course_id is null or term_id is not null),
 constraint academic_timetable_event_meeting_url_check check(meeting_url is null or meeting_url ~* '^https?://')
);
create index if not exists academic_timetable_events_institution_time_idx on public.academic_timetable_events(institution_id,starts_at) where published=true;
create index if not exists academic_timetable_events_course_time_idx on public.academic_timetable_events(course_id,starts_at) where published=true;
alter table public.academic_timetable_events enable row level security;
drop policy if exists academic_timetable_events_student_read on public.academic_timetable_events;
create policy academic_timetable_events_student_read on public.academic_timetable_events for select to authenticated using(published=true and exists(
 select 1 from public.academic_student_profiles p where p.user_id=(select auth.uid()) and p.verification_status='verified' and p.profile_completed=true
 and p.institution_id=academic_timetable_events.institution_id
 and (academic_timetable_events.faculty_id is null or academic_timetable_events.faculty_id=p.faculty_id)
 and (academic_timetable_events.department_id is null or academic_timetable_events.department_id=p.department_id)
 and (academic_timetable_events.programme_id is null or academic_timetable_events.programme_id=p.programme_id)
 and (academic_timetable_events.programme_level_id is null or academic_timetable_events.programme_level_id=p.programme_level_id)
 and (academic_timetable_events.term_id is null or academic_timetable_events.term_id=p.academic_term_id)
 and (academic_timetable_events.course_id is null or exists(select 1 from public.academic_course_enrolments e where e.user_id=(select auth.uid()) and e.course_id=academic_timetable_events.course_id and e.term_id=academic_timetable_events.term_id and e.status='registered'))
));
drop policy if exists academic_timetable_events_admin_manage on public.academic_timetable_events;
create policy academic_timetable_events_admin_manage on public.academic_timetable_events for all to authenticated
using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')))
with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
grant select on public.academic_timetable_events to authenticated;
grant insert,update,delete on public.academic_timetable_events to authenticated;
