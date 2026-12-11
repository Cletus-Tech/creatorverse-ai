alter table public.academic_institutions add column if not exists year_established integer;
do $$ begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_institutions'::regclass and conname='academic_institutions_year_established_check') then
  alter table public.academic_institutions add constraint academic_institutions_year_established_check check(year_established is null or year_established between 1800 and 2100);
 end if;
end $$;
update public.academic_institutions set ownership_type='federal',year_established=1981,state_region='Ondo',verification_status='verified',verified_source_url='https://enuc.nuc.edu.ng/nus',verified_at=coalesce(verified_at,now()),published=true,updated_at=now() where slug='futa' and name='Federal University of Technology, Akure';
