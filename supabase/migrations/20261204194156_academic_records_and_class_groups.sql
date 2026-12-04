-- CreatorVerse Academic: private academic records and moderated class collaboration
create table if not exists public.academic_semester_records (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 institution_id uuid references public.academic_institutions(id) on delete set null,
 programme_level_id uuid references public.academic_programme_levels(id) on delete set null,
 term_id uuid references public.academic_terms(id) on delete set null,
 title text not null check (length(trim(title)) between 2 and 140),
 grading_scale numeric(3,1) not null default 5 check (grading_scale in (4,5)),
 gpa numeric(4,2) not null default 0 check (gpa >= 0 and gpa <= grading_scale),
 total_units numeric(6,2) not null default 0 check (total_units >= 0),
 notes text,
 record_origin text not null default 'self_reported' check (record_origin in ('self_reported','imported')),
 verification_status text not null default 'unverified' check (verification_status in ('unverified','verified')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.academic_semester_record_courses (
 id uuid primary key default gen_random_uuid(),
 record_id uuid not null references public.academic_semester_records(id) on delete cascade,
 course_code text not null check (length(trim(course_code)) between 1 and 30),
 course_title text not null check (length(trim(course_title)) between 1 and 160),
 credit_units numeric(5,2) not null check (credit_units > 0 and credit_units <= 30),
 grade text not null check (grade in ('A','B','C','D','E','F')),
 grade_point numeric(3,2) not null check (grade_point >= 0 and grade_point <= 5),
 created_at timestamptz not null default now(),
 unique(record_id,course_code)
);
create index if not exists academic_semester_records_user_created_idx on public.academic_semester_records(user_id,created_at desc);
create index if not exists academic_semester_record_courses_record_idx on public.academic_semester_record_courses(record_id);

create table if not exists public.academic_class_groups (
 id uuid primary key default gen_random_uuid(),
 course_id uuid references public.academic_courses(id) on delete set null,
 institution_id uuid references public.academic_institutions(id) on delete set null,
 creator_id uuid not null references auth.users(id) on delete cascade,
 name text not null check (length(trim(name)) between 3 and 100),
 description text check (description is null or length(description) <= 1200),
 visibility text not null default 'public' check (visibility in ('public','private')),
 join_code text not null unique default upper(substr(encode(gen_random_bytes(8),'hex'),1,10)),
 status text not null default 'active' check (status in ('active','archived')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists academic_class_groups_course_idx on public.academic_class_groups(course_id,created_at desc);
create index if not exists academic_class_groups_creator_idx on public.academic_class_groups(creator_id,created_at desc);

create table if not exists public.academic_class_group_members (
 id uuid primary key default gen_random_uuid(),
 group_id uuid not null references public.academic_class_groups(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 member_role text not null default 'member' check (member_role in ('owner','moderator','member')),
 membership_status text not null default 'pending' check (membership_status in ('pending','active','declined')),
 requested_at timestamptz not null default now(),
 joined_at timestamptz,
 unique(group_id,user_id)
);
create index if not exists academic_class_group_members_user_idx on public.academic_class_group_members(user_id,membership_status);

create table if not exists public.academic_class_group_posts (
 id uuid primary key default gen_random_uuid(),
 group_id uuid not null references public.academic_class_groups(id) on delete cascade,
 author_id uuid not null references auth.users(id) on delete cascade,
 post_type text not null default 'discussion' check (post_type in ('discussion','announcement')),
 body text not null check (length(trim(body)) between 1 and 5000),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists academic_class_group_posts_group_created_idx on public.academic_class_group_posts(group_id,created_at desc);

alter table public.academic_semester_records enable row level security;
alter table public.academic_semester_record_courses enable row level security;
alter table public.academic_class_groups enable row level security;
alter table public.academic_class_group_members enable row level security;
alter table public.academic_class_group_posts enable row level security;

drop policy if exists academic_semester_records_owner_all on public.academic_semester_records;
create policy academic_semester_records_owner_all on public.academic_semester_records for all to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));
drop policy if exists academic_semester_record_courses_owner_all on public.academic_semester_record_courses;
create policy academic_semester_record_courses_owner_all on public.academic_semester_record_courses for all to authenticated using (exists(select 1 from public.academic_semester_records r where r.id=record_id and r.user_id=(select auth.uid()))) with check (exists(select 1 from public.academic_semester_records r where r.id=record_id and r.user_id=(select auth.uid())));

drop policy if exists academic_class_groups_read on public.academic_class_groups;
create policy academic_class_groups_read on public.academic_class_groups for select to authenticated using (
 status='active' and (visibility='public' or creator_id=(select auth.uid()))
);
drop policy if exists academic_class_groups_insert on public.academic_class_groups;
create policy academic_class_groups_insert on public.academic_class_groups for insert to authenticated with check (creator_id=(select auth.uid()));
drop policy if exists academic_class_groups_update on public.academic_class_groups;
create policy academic_class_groups_update on public.academic_class_groups for update to authenticated using (
 creator_id=(select auth.uid()) or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
) with check (
 creator_id=(select auth.uid()) or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
drop policy if exists academic_class_groups_delete on public.academic_class_groups;
create policy academic_class_groups_delete on public.academic_class_groups for delete to authenticated using (
 creator_id=(select auth.uid()) or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);

drop policy if exists academic_class_group_members_read on public.academic_class_group_members;
create policy academic_class_group_members_read on public.academic_class_group_members for select to authenticated using (
 user_id=(select auth.uid()) or exists(select 1 from public.academic_class_groups g where g.id=academic_class_group_members.group_id and g.creator_id=(select auth.uid()))
);
drop policy if exists academic_class_group_members_insert on public.academic_class_group_members;
create policy academic_class_group_members_insert on public.academic_class_group_members for insert to authenticated with check (
 (user_id=(select auth.uid()) and member_role='member' and membership_status='pending')
 or exists(select 1 from public.academic_class_groups g where g.id=group_id and g.creator_id=(select auth.uid()) and user_id=(select auth.uid()) and member_role='owner' and membership_status='active')
);
drop policy if exists academic_class_group_members_update on public.academic_class_group_members;
create policy academic_class_group_members_update on public.academic_class_group_members for update to authenticated using (
 exists(select 1 from public.academic_class_groups g where g.id=group_id and g.creator_id=(select auth.uid()))
 or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
) with check (
 exists(select 1 from public.academic_class_groups g where g.id=group_id and g.creator_id=(select auth.uid()))
 or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
drop policy if exists academic_class_group_members_delete on public.academic_class_group_members;
create policy academic_class_group_members_delete on public.academic_class_group_members for delete to authenticated using (
 user_id=(select auth.uid()) or exists(select 1 from public.academic_class_groups g where g.id=group_id and g.creator_id=(select auth.uid()))
);

drop policy if exists academic_class_group_posts_read on public.academic_class_group_posts;
create policy academic_class_group_posts_read on public.academic_class_group_posts for select to authenticated using (
 exists(select 1 from public.academic_class_group_members m where m.group_id=academic_class_group_posts.group_id and m.user_id=(select auth.uid()) and m.membership_status='active')
);
drop policy if exists academic_class_group_posts_insert on public.academic_class_group_posts;
create policy academic_class_group_posts_insert on public.academic_class_group_posts for insert to authenticated with check (
 author_id=(select auth.uid()) and exists(select 1 from public.academic_class_group_members m where m.group_id=group_id and m.user_id=(select auth.uid()) and m.membership_status='active')
);
drop policy if exists academic_class_group_posts_update on public.academic_class_group_posts;
create policy academic_class_group_posts_update on public.academic_class_group_posts for update to authenticated using (
 author_id=(select auth.uid()) or exists(select 1 from public.academic_class_groups g where g.id=group_id and g.creator_id=(select auth.uid()))
) with check (author_id=(select auth.uid()) or exists(select 1 from public.academic_class_groups g where g.id=group_id and g.creator_id=(select auth.uid())));
drop policy if exists academic_class_group_posts_delete on public.academic_class_group_posts;
create policy academic_class_group_posts_delete on public.academic_class_group_posts for delete to authenticated using (
 author_id=(select auth.uid()) or exists(select 1 from public.academic_class_groups g where g.id=group_id and g.creator_id=(select auth.uid()))
);

grant select,insert,update,delete on public.academic_semester_records,public.academic_semester_record_courses,public.academic_class_groups,public.academic_class_group_members,public.academic_class_group_posts to authenticated;

-- Enable live class discussion updates where the hosted Realtime publication exists.
do $$ begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime') then
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='academic_class_group_posts') then execute 'alter publication supabase_realtime add table public.academic_class_group_posts'; end if;
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='academic_class_group_members') then execute 'alter publication supabase_realtime add table public.academic_class_group_members'; end if;
 end if;
end $$;

create index if not exists academic_class_group_posts_author_idx on public.academic_class_group_posts(author_id);
create index if not exists academic_class_groups_institution_idx on public.academic_class_groups(institution_id);
create index if not exists academic_semester_records_institution_idx on public.academic_semester_records(institution_id);
create index if not exists academic_semester_records_programme_level_idx on public.academic_semester_records(programme_level_id);
create index if not exists academic_semester_records_term_idx on public.academic_semester_records(term_id);
