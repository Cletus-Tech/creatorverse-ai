-- CreatorVerse Academic catalogue foundation.
-- Additive only; legacy Academy courses, admissions, payments and student records remain untouched.

create table if not exists public.academic_institutions (
 id uuid primary key default gen_random_uuid(), slug text not null unique, name text not null,
 institution_type text not null check (institution_type in ('university','polytechnic','college','other')),
 country_code text not null default 'NG', state_region text, city text, official_website text,
 verification_status text not null default 'draft' check (verification_status in ('draft','pending','verified','rejected')),
 published boolean not null default false, verified_source_url text, verified_at timestamptz,
 created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.academic_faculties (
 id uuid primary key default gen_random_uuid(), institution_id uuid not null references public.academic_institutions(id) on delete cascade,
 name text not null, slug text not null, description text, published boolean not null default false,
 sort_order integer not null default 0, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(institution_id,slug)
);
create table if not exists public.academic_departments (
 id uuid primary key default gen_random_uuid(), institution_id uuid not null references public.academic_institutions(id) on delete cascade,
 faculty_id uuid references public.academic_faculties(id) on delete set null, name text not null, slug text not null,
 description text, published boolean not null default false, sort_order integer not null default 0,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), unique(institution_id,slug)
);
create table if not exists public.academic_programmes (
 id uuid primary key default gen_random_uuid(), institution_id uuid not null references public.academic_institutions(id) on delete cascade,
 department_id uuid not null references public.academic_departments(id) on delete cascade, name text not null, slug text not null,
 qualification text, programme_code text, duration_years numeric(3,1), published boolean not null default false,
 sort_order integer not null default 0, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(department_id,slug)
);
create table if not exists public.academic_programme_levels (
 id uuid primary key default gen_random_uuid(), programme_id uuid not null references public.academic_programmes(id) on delete cascade,
 label text not null, level_code text, sort_order integer not null default 0, published boolean not null default false,
 created_at timestamptz not null default now(), unique(programme_id,label)
);
create table if not exists public.academic_terms (
 id uuid primary key default gen_random_uuid(), institution_id uuid not null references public.academic_institutions(id) on delete cascade,
 name text not null, academic_year text not null, term_index integer not null default 1,
 starts_on date, ends_on date, published boolean not null default false, created_at timestamptz not null default now(),
 unique(institution_id,academic_year,term_index)
);
create table if not exists public.academic_courses (
 id uuid primary key default gen_random_uuid(), institution_id uuid not null references public.academic_institutions(id) on delete cascade,
 department_id uuid references public.academic_departments(id) on delete set null,
 programme_id uuid references public.academic_programmes(id) on delete set null,
 programme_level_id uuid references public.academic_programme_levels(id) on delete set null,
 term_id uuid references public.academic_terms(id) on delete set null, course_code text not null, title text not null,
 description text, credit_units numeric(4,1), status text not null default 'draft' check(status in ('draft','published','archived')),
 published boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(institution_id,course_code,term_id)
);
create table if not exists public.academic_course_resources (
 id uuid primary key default gen_random_uuid(), course_id uuid not null references public.academic_courses(id) on delete cascade,
 title text not null, description text, resource_type text not null check(resource_type in ('lecture_note','pdf','video','link','slides','past_question','other')),
 external_url text, storage_path text, file_name text, published boolean not null default false, sort_order integer not null default 0,
 uploaded_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
 check(external_url is not null or storage_path is not null)
);
create table if not exists public.academic_exam_boards (
 id uuid primary key default gen_random_uuid(), slug text not null unique, name text not null, description text,
 country_code text not null default 'NG', official_website text, published boolean not null default false,
 sort_order integer not null default 0, created_at timestamptz not null default now()
);
create table if not exists public.academic_exam_subjects (
 id uuid primary key default gen_random_uuid(), exam_board_id uuid not null references public.academic_exam_boards(id) on delete cascade,
 subject_code text, name text not null, syllabus_year text, description text, published boolean not null default false,
 sort_order integer not null default 0, created_at timestamptz not null default now(), unique(exam_board_id,name,syllabus_year)
);
create table if not exists public.academic_exam_topics (
 id uuid primary key default gen_random_uuid(), subject_id uuid not null references public.academic_exam_subjects(id) on delete cascade,
 parent_topic_id uuid references public.academic_exam_topics(id) on delete cascade, title text not null, learning_objectives text,
 syllabus_reference text, sort_order integer not null default 0, published boolean not null default false, created_at timestamptz not null default now()
);
create table if not exists public.academic_exam_resources (
 id uuid primary key default gen_random_uuid(), topic_id uuid not null references public.academic_exam_topics(id) on delete cascade,
 title text not null, description text, resource_type text not null check(resource_type in ('lesson','pdf','video','link','past_question','other')),
 external_url text, storage_path text, published boolean not null default false, sort_order integer not null default 0,
 created_at timestamptz not null default now(), check(external_url is not null or storage_path is not null)
);
create table if not exists public.academic_learning_progress (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 resource_id uuid not null references public.academic_course_resources(id) on delete cascade,
 completed_at timestamptz, last_opened_at timestamptz not null default now(), unique(user_id,resource_id)
);

create index if not exists academic_institutions_published_idx on public.academic_institutions(published,institution_type,name);
create index if not exists academic_faculties_institution_idx on public.academic_faculties(institution_id,published,sort_order);
create index if not exists academic_departments_institution_idx on public.academic_departments(institution_id,published,sort_order);
create index if not exists academic_programmes_department_idx on public.academic_programmes(department_id,published,sort_order);
create index if not exists academic_courses_institution_idx on public.academic_courses(institution_id,published,status);
create index if not exists academic_course_resources_course_idx on public.academic_course_resources(course_id,published,sort_order);
create index if not exists academic_exam_subjects_board_idx on public.academic_exam_subjects(exam_board_id,published,sort_order);
create index if not exists academic_exam_topics_subject_idx on public.academic_exam_topics(subject_id,published,sort_order);
create index if not exists academic_exam_resources_topic_idx on public.academic_exam_resources(topic_id,published,sort_order);
create index if not exists academic_learning_progress_user_idx on public.academic_learning_progress(user_id,last_opened_at desc);

alter table public.academic_institutions enable row level security;
alter table public.academic_faculties enable row level security;
alter table public.academic_departments enable row level security;
alter table public.academic_programmes enable row level security;
alter table public.academic_programme_levels enable row level security;
alter table public.academic_terms enable row level security;
alter table public.academic_courses enable row level security;
alter table public.academic_course_resources enable row level security;
alter table public.academic_exam_boards enable row level security;
alter table public.academic_exam_subjects enable row level security;
alter table public.academic_exam_topics enable row level security;
alter table public.academic_exam_resources enable row level security;
alter table public.academic_learning_progress enable row level security;

grant select on public.academic_institutions,public.academic_faculties,public.academic_departments,public.academic_programmes,
 public.academic_programme_levels,public.academic_terms,public.academic_courses,public.academic_course_resources,
 public.academic_exam_boards,public.academic_exam_subjects,public.academic_exam_topics,public.academic_exam_resources to anon,authenticated;
grant select,insert,update,delete on public.academic_learning_progress to authenticated;
grant select,insert,update,delete on public.academic_institutions,public.academic_faculties,public.academic_departments,
 public.academic_programmes,public.academic_programme_levels,public.academic_terms,public.academic_courses,
 public.academic_course_resources,public.academic_exam_boards,public.academic_exam_subjects,public.academic_exam_topics,
 public.academic_exam_resources to authenticated;

create policy academic_institutions_public_read on public.academic_institutions for select to anon,authenticated using(published and verification_status='verified');
create policy academic_institutions_admin_manage on public.academic_institutions for all to authenticated
 using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')))
 with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));

create policy academic_faculties_public_read on public.academic_faculties for select to anon,authenticated using(published and exists(select 1 from public.academic_institutions i where i.id=institution_id and i.published and i.verification_status='verified'));
create policy academic_faculties_admin_manage on public.academic_faculties for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_departments_public_read on public.academic_departments for select to anon,authenticated using(published and exists(select 1 from public.academic_institutions i where i.id=institution_id and i.published and i.verification_status='verified'));
create policy academic_departments_admin_manage on public.academic_departments for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_programmes_public_read on public.academic_programmes for select to anon,authenticated using(published and exists(select 1 from public.academic_institutions i where i.id=institution_id and i.published and i.verification_status='verified'));
create policy academic_programmes_admin_manage on public.academic_programmes for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_programme_levels_public_read on public.academic_programme_levels for select to anon,authenticated using(published and exists(select 1 from public.academic_programmes pr join public.academic_institutions i on i.id=pr.institution_id where pr.id=programme_id and pr.published and i.published and i.verification_status='verified'));
create policy academic_programme_levels_admin_manage on public.academic_programme_levels for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_terms_public_read on public.academic_terms for select to anon,authenticated using(published and exists(select 1 from public.academic_institutions i where i.id=institution_id and i.published and i.verification_status='verified'));
create policy academic_terms_admin_manage on public.academic_terms for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_courses_public_read on public.academic_courses for select to anon,authenticated using(published and status='published' and exists(select 1 from public.academic_institutions i where i.id=institution_id and i.published and i.verification_status='verified'));
create policy academic_courses_admin_manage on public.academic_courses for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_course_resources_public_read on public.academic_course_resources for select to anon,authenticated using(published and exists(select 1 from public.academic_courses c join public.academic_institutions i on i.id=c.institution_id where c.id=course_id and c.published and c.status='published' and i.published and i.verification_status='verified'));
create policy academic_course_resources_admin_manage on public.academic_course_resources for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_exam_boards_public_read on public.academic_exam_boards for select to anon,authenticated using(published);
create policy academic_exam_boards_admin_manage on public.academic_exam_boards for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_exam_subjects_public_read on public.academic_exam_subjects for select to anon,authenticated using(published and exists(select 1 from public.academic_exam_boards b where b.id=exam_board_id and b.published));
create policy academic_exam_subjects_admin_manage on public.academic_exam_subjects for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_exam_topics_public_read on public.academic_exam_topics for select to anon,authenticated using(published and exists(select 1 from public.academic_exam_subjects s join public.academic_exam_boards b on b.id=s.exam_board_id where s.id=subject_id and s.published and b.published));
create policy academic_exam_topics_admin_manage on public.academic_exam_topics for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_exam_resources_public_read on public.academic_exam_resources for select to anon,authenticated using(published and exists(select 1 from public.academic_exam_topics t join public.academic_exam_subjects s on s.id=t.subject_id join public.academic_exam_boards b on b.id=s.exam_board_id where t.id=topic_id and t.published and s.published and b.published));
create policy academic_exam_resources_admin_manage on public.academic_exam_resources for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));

create policy academic_learning_progress_own_read on public.academic_learning_progress for select to authenticated using(user_id=(select auth.uid()));
create policy academic_learning_progress_own_insert on public.academic_learning_progress for insert to authenticated with check(user_id=(select auth.uid()));
create policy academic_learning_progress_own_update on public.academic_learning_progress for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy academic_learning_progress_own_delete on public.academic_learning_progress for delete to authenticated using(user_id=(select auth.uid()));
