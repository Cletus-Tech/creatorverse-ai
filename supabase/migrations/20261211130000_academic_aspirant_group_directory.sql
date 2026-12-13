create table if not exists public.academic_aspirant_groups (
 id uuid primary key default gen_random_uuid(),
 name text not null check(length(trim(name)) between 4 and 140),
 description text not null default '' check(length(description)<=3000),
 group_type text not null default 'whatsapp' check(group_type in ('whatsapp','study_circle','exam_prep','school_aspirants')),
 institution_id uuid references public.academic_institutions(id) on delete set null,
 exam_board_id uuid references public.academic_exam_boards(id) on delete set null,
 state_region text,tags text[] not null default '{}',
 is_official boolean not null default false,request_required boolean not null default true,
 verification_status text not null default 'draft' check(verification_status in ('draft','pending','verified','rejected')),
 published boolean not null default false,
 created_by uuid references auth.users(id) on delete set null,updated_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
create table if not exists public.academic_aspirant_group_requests (
 id uuid primary key default gen_random_uuid(),
 group_id uuid not null references public.academic_aspirant_groups(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 message text not null default '' check(length(message)<=1000),
 status text not null default 'pending' check(status in ('pending','approved','declined','cancelled')),
 requested_at timestamptz not null default now(),reviewed_at timestamptz,
 reviewed_by uuid references auth.users(id) on delete set null
);
create unique index if not exists academic_aspirant_group_active_request_idx on public.academic_aspirant_group_requests(group_id,user_id) where status in ('pending','approved');
create index if not exists academic_aspirant_groups_directory_idx on public.academic_aspirant_groups(group_type,verification_status,published,name);
create index if not exists academic_aspirant_group_requests_admin_idx on public.academic_aspirant_group_requests(status,requested_at desc);
create table if not exists public.academic_aspirant_group_invites (
 group_id uuid primary key references public.academic_aspirant_groups(id) on delete cascade,
 invite_url text not null check(invite_url ~* '^https://'),
 created_by uuid references auth.users(id) on delete set null,updated_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
alter table public.academic_aspirant_groups enable row level security;
alter table public.academic_aspirant_group_requests enable row level security;
alter table public.academic_aspirant_group_invites enable row level security;
create policy academic_aspirant_groups_public_read on public.academic_aspirant_groups for select to anon,authenticated using(published=true and verification_status='verified');
create policy academic_aspirant_groups_admin_manage on public.academic_aspirant_groups for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_aspirant_group_requests_read on public.academic_aspirant_group_requests for select to authenticated using(user_id=(select auth.uid()) or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_aspirant_group_requests_insert on public.academic_aspirant_group_requests for insert to authenticated with check(user_id=(select auth.uid()) and status='pending' and exists(select 1 from public.academic_aspirant_groups g where g.id=group_id and g.published=true and g.verification_status='verified'));
create policy academic_aspirant_group_requests_cancel_own on public.academic_aspirant_group_requests for update to authenticated using(user_id=(select auth.uid()) and status='pending') with check(user_id=(select auth.uid()) and status='cancelled');
create policy academic_aspirant_group_requests_admin_manage on public.academic_aspirant_group_requests for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_aspirant_group_invites_admin_manage on public.academic_aspirant_group_invites for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_aspirant_group_invites_approved_request_read on public.academic_aspirant_group_invites for select to authenticated using(exists(select 1 from public.academic_aspirant_group_requests r where r.group_id=academic_aspirant_group_invites.group_id and r.user_id=(select auth.uid()) and r.status='approved'));
grant select on public.academic_aspirant_groups to anon,authenticated;
grant insert,update,delete on public.academic_aspirant_groups to authenticated;
grant select,insert,update on public.academic_aspirant_group_requests to authenticated;
grant select,insert,update,delete on public.academic_aspirant_group_invites to authenticated;
alter table public.academic_aspirant_group_invites add column if not exists created_at timestamptz not null default now();
create or replace function public.guard_academic_aspirant_group_publish() returns trigger language plpgsql set search_path=public,pg_temp as $$ begin if new.published then if new.verification_status<>'verified' then raise exception 'Verify the aspirant group before publishing it.'; end if; if not exists(select 1 from public.academic_aspirant_group_invites i where i.group_id=new.id) then raise exception 'Add a valid invite link before publishing this group.'; end if; end if; return new; end; $$;
create trigger academic_aspirant_group_publish_guard before insert or update of published,verification_status on public.academic_aspirant_groups for each row execute function public.guard_academic_aspirant_group_publish();
create or replace function public.guard_academic_aspirant_group_invite_delete() returns trigger language plpgsql set search_path=public,pg_temp as $$ begin if exists(select 1 from public.academic_aspirant_groups g where g.id=old.group_id and g.published=true) then raise exception 'Unpublish the aspirant group before removing its invite link.'; end if; return old; end; $$;
create trigger academic_aspirant_group_invite_delete_guard before delete on public.academic_aspirant_group_invites for each row execute function public.guard_academic_aspirant_group_invite_delete();
