alter table public.academic_primary_levels
  add column if not exists min_subject_count smallint,
  add column if not exists max_subject_count smallint;
alter table public.academic_primary_levels
  drop constraint if exists academic_primary_levels_subject_count_check;
alter table public.academic_primary_levels
  add constraint academic_primary_levels_subject_count_check
  check (
    (min_subject_count is null or min_subject_count between 1 and 20)
    and (max_subject_count is null or max_subject_count between 1 and 20)
    and (min_subject_count is null or max_subject_count is null or min_subject_count <= max_subject_count)
  );
alter table public.academic_primary_subjects
  add column if not exists offering_type text not null default 'core',
  add column if not exists offering_note text;
alter table public.academic_primary_subjects
  drop constraint if exists academic_primary_subjects_offering_type_check;
alter table public.academic_primary_subjects
  add constraint academic_primary_subjects_offering_type_check
  check (offering_type in ('core','choice','optional'));
comment on column public.academic_primary_subjects.offering_type is 'Whether the curriculum subject is core, a learner/school choice, or optional.';
comment on column public.academic_primary_subjects.offering_note is 'Official offering notes, including language choice and faith-specific religious studies options.';
