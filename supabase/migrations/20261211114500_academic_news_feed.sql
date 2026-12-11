create table if not exists public.academic_news (
 id uuid primary key default gen_random_uuid(),
 title text not null check (length(trim(title)) between 5 and 180),
 slug text unique,
 summary text not null check (length(trim(summary)) between 10 and 500),
 body text not null default '' check (length(body) <= 50000),
 news_type text not null default 'general' check (news_type in ('admission','exam_update','institution_news','scholarship','deadline','general')),
 audience text not null default 'all' check (audience in ('all','prevarsity','tertiary')),
 institution_id uuid references public.academic_institutions(id) on delete set null,
 exam_board_id uuid references public.academic_exam_boards(id) on delete set null,
 state_region text,source_name text,source_url text,image_url text,
 tags text[] not null default '{}',
 verification_status text not null default 'draft' check (verification_status in ('draft','pending','verified','rejected')),
 published boolean not null default false,is_pinned boolean not null default false,
 published_at timestamptz,expires_at timestamptz,
 created_by uuid references auth.users(id) on delete set null,
 updated_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 constraint academic_news_source_url_http check (source_url is null or source_url ~* '^https?://'),
 constraint academic_news_image_url_http check (image_url is null or image_url ~* '^https?://'),
 constraint academic_news_publish_gate check (not published or (verification_status='verified' and source_url is not null and published_at is not null)),
 constraint academic_news_expiry_after_publish check (expires_at is null or published_at is null or expires_at>published_at)
);
create index if not exists academic_news_public_feed_idx on public.academic_news(published,is_pinned desc,published_at desc);
create index if not exists academic_news_audience_idx on public.academic_news(audience,news_type,published_at desc);
create index if not exists academic_news_institution_idx on public.academic_news(institution_id,published_at desc);
create index if not exists academic_news_exam_board_idx on public.academic_news(exam_board_id,published_at desc);
alter table public.academic_news enable row level security;
drop policy if exists academic_news_public_read on public.academic_news;
create policy academic_news_public_read on public.academic_news for select to anon,authenticated
using (published=true and verification_status='verified' and published_at is not null and published_at<=now() and (expires_at is null or expires_at>now()));
drop policy if exists academic_news_admin_manage on public.academic_news;
create policy academic_news_admin_manage on public.academic_news for all to authenticated
using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')))
with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
grant select on public.academic_news to anon,authenticated;
grant insert,update,delete on public.academic_news to authenticated;
