-- CreatorVerse Academic: verified institutional and examination-body identity assets.
-- URLs are populated only from official sources and reviewed before publication.
alter table public.academic_institutions
  add column if not exists logo_url text,
  add column if not exists official_admissions_url text;

alter table public.academic_exam_boards
  add column if not exists logo_url text,
  add column if not exists official_portal_url text;

comment on column public.academic_institutions.logo_url is 'Official institution logo URL, verified by an Academic administrator before publication.';
comment on column public.academic_institutions.official_admissions_url is 'Official admissions portal URL verified against the institution website.';
comment on column public.academic_exam_boards.logo_url is 'Official examination body logo URL, verified before publication.';
comment on column public.academic_exam_boards.official_portal_url is 'Official examination body portal URL; never a third-party preparation link.';
