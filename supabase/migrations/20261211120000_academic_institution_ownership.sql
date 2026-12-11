alter table public.academic_institutions
 add column if not exists ownership_type text not null default 'other';
do $$
begin
 if not exists (select 1 from pg_constraint where conrelid='public.academic_institutions'::regclass and conname='academic_institutions_ownership_type_check') then
  alter table public.academic_institutions add constraint academic_institutions_ownership_type_check check (ownership_type in ('federal','state','private','other'));
 end if;
end $$;
create index if not exists academic_institutions_type_ownership_state_idx on public.academic_institutions(institution_type,ownership_type,state_region) where published=true and verification_status='verified';
update public.academic_institutions set ownership_type='federal',updated_at=now() where slug='futa' and institution_type='university';
