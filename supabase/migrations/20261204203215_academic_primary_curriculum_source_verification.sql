alter table public.academic_primary_levels
  add column if not exists curriculum_authority text,
  add column if not exists source_url text,
  add column if not exists verification_status text not null default 'draft',
  add column if not exists verified_by uuid references auth.users(id) on delete set null,
  add column if not exists verified_at timestamptz;
alter table public.academic_primary_levels
  drop constraint if exists academic_primary_levels_verification_status_check;
alter table public.academic_primary_levels
  add constraint academic_primary_levels_verification_status_check
  check (verification_status in ('draft','pending','verified','rejected'));
alter table public.academic_primary_levels
  drop constraint if exists academic_primary_levels_source_url_check;
alter table public.academic_primary_levels
  add constraint academic_primary_levels_source_url_check
  check (source_url is null or source_url ~ '^https?://');
drop policy if exists academic_primary_levels_public_read on public.academic_primary_levels;
create policy academic_primary_levels_public_read on public.academic_primary_levels for select to anon,authenticated using (published and verification_status='verified');
drop policy if exists academic_primary_subjects_public_read on public.academic_primary_subjects;
create policy academic_primary_subjects_public_read on public.academic_primary_subjects for select to anon,authenticated using (published and exists (select 1 from public.academic_primary_levels l where l.id=level_id and l.published and l.verification_status='verified'));
drop policy if exists academic_primary_topics_public_read on public.academic_primary_topics;
create policy academic_primary_topics_public_read on public.academic_primary_topics for select to anon,authenticated using (published and exists (select 1 from public.academic_primary_subjects s join public.academic_primary_levels l on l.id=s.level_id where s.id=subject_id and s.published and l.published and l.verification_status='verified'));
drop policy if exists academic_primary_resources_public_read on public.academic_primary_resources;
create policy academic_primary_resources_public_read on public.academic_primary_resources for select to anon,authenticated using (published and exists (select 1 from public.academic_primary_topics t join public.academic_primary_subjects s on s.id=t.subject_id join public.academic_primary_levels l on l.id=s.level_id where t.id=topic_id and t.published and s.published and l.published and l.verification_status='verified'));
comment on column public.academic_primary_levels.source_url is 'Official source supporting the curriculum record; required before verification.';
comment on column public.academic_primary_levels.verification_status is 'Curriculum source review state. Public primary catalogue visibility requires verified plus published.';
