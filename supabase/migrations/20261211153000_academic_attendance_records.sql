create table if not exists public.academic_attendance_records(
 id uuid primary key default gen_random_uuid(),
 event_id uuid not null references public.academic_timetable_events(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'present' check(status in ('present','late','absent','excused')),
 recorded_by uuid references auth.users(id) on delete set null,
 recorded_at timestamptz not null default now(),
 notes text,
 unique(event_id,user_id)
);
create index if not exists academic_attendance_records_user_idx on public.academic_attendance_records(user_id,recorded_at desc);
create index if not exists academic_attendance_records_event_idx on public.academic_attendance_records(event_id,status);
alter table public.academic_attendance_records enable row level security;
drop policy if exists academic_attendance_records_own_read on public.academic_attendance_records;
create policy academic_attendance_records_own_read on public.academic_attendance_records for select to authenticated using(user_id=(select auth.uid()));
drop policy if exists academic_attendance_records_admin_manage on public.academic_attendance_records;
create policy academic_attendance_records_admin_manage on public.academic_attendance_records for all to authenticated
using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')))
with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
grant select,insert,update,delete on public.academic_attendance_records to authenticated;
do $$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='academic_attendance_records') then
  alter publication supabase_realtime add table public.academic_attendance_records;
 end if;
end $$;
