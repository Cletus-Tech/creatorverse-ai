-- Student-owned university academic profile. Does not expose student records publicly.
create table if not exists public.academic_student_profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  institution_id uuid references public.academic_institutions(id) on delete set null,
  faculty_id uuid references public.academic_faculties(id) on delete set null,
  department_id uuid references public.academic_departments(id) on delete set null,
  programme_id uuid references public.academic_programmes(id) on delete set null,
  programme_level_id uuid references public.academic_programme_levels(id) on delete set null,
  academic_term_id uuid references public.academic_terms(id) on delete set null,
  matric_number text,
  admission_number text,
  academic_year text,
  semester text,
  study_mode text not null default 'full_time' check (study_mode in ('full_time','part_time','distance','online')),
  student_status text not null default 'current' check (student_status in ('prospective','current','deferred','graduated')),
  profile_completed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists academic_student_profiles_institution_idx on public.academic_student_profiles(institution_id);
create index if not exists academic_student_profiles_department_idx on public.academic_student_profiles(department_id);
alter table public.academic_student_profiles enable row level security;
drop policy if exists academic_student_profiles_read_own on public.academic_student_profiles;
create policy academic_student_profiles_read_own on public.academic_student_profiles for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists academic_student_profiles_insert_own on public.academic_student_profiles;
create policy academic_student_profiles_insert_own on public.academic_student_profiles for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists academic_student_profiles_update_own on public.academic_student_profiles;
create policy academic_student_profiles_update_own on public.academic_student_profiles for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
