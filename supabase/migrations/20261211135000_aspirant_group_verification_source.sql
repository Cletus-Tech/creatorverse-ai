alter table public.academic_aspirant_groups add column if not exists verification_source_url text;
do $$ begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_aspirant_groups'::regclass and conname='academic_aspirant_groups_verification_source_check') then
  alter table public.academic_aspirant_groups add constraint academic_aspirant_groups_verification_source_check check(verification_source_url is null or verification_source_url ~* '^https://');
 end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_aspirant_groups'::regclass and conname='academic_aspirant_groups_verified_requires_source_check') then
  alter table public.academic_aspirant_groups add constraint academic_aspirant_groups_verified_requires_source_check check(verification_status<>'verified' or verification_source_url is not null);
 end if;
end $$;
