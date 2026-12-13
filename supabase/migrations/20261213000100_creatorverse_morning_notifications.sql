-- Daily CreatorVerse morning reminders and secure browser push subscriptions.
-- PostgreSQL cron uses GMT/UTC on this project; 05:00 UTC is 06:00 Africa/Lagos.

create table if not exists public.cv_web_push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  endpoint text not null unique,
  p256dh text not null,
  auth_key text not null,
  expiration_time timestamptz,
  user_agent text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists cv_web_push_subscriptions_user_idx
  on public.cv_web_push_subscriptions(user_id);

alter table public.cv_web_push_subscriptions enable row level security;
revoke all on public.cv_web_push_subscriptions from public, anon, authenticated;

create or replace function public.cv_register_web_push_subscription(
  p_endpoint text,
  p_p256dh text,
  p_auth_key text,
  p_expiration_time timestamptz default null,
  p_user_agent text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'You must be signed in to enable browser notifications';
  end if;
  if p_endpoint is null or length(p_endpoint) > 2048 or p_endpoint !~ '^https://' then
    raise exception 'Invalid browser push endpoint';
  end if;
  if coalesce(length(p_p256dh),0) < 20 or coalesce(length(p_auth_key),0) < 8 then
    raise exception 'Invalid browser push encryption keys';
  end if;

  insert into public.cv_web_push_subscriptions(
    user_id, endpoint, p256dh, auth_key, expiration_time, user_agent, updated_at
  )
  values (
    auth.uid(), p_endpoint, p_p256dh, p_auth_key, p_expiration_time,
    left(coalesce(p_user_agent,''),500), now()
  )
  on conflict(endpoint) do update set
    user_id = excluded.user_id,
    p256dh = excluded.p256dh,
    auth_key = excluded.auth_key,
    expiration_time = excluded.expiration_time,
    user_agent = excluded.user_agent,
    updated_at = now();
end;
$$;
revoke all on function public.cv_register_web_push_subscription(text,text,text,timestamptz,text) from public, anon;
grant execute on function public.cv_register_web_push_subscription(text,text,text,timestamptz,text) to authenticated;

create or replace function public.cv_remove_web_push_subscription(p_endpoint text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'You must be signed in';
  end if;
  delete from public.cv_web_push_subscriptions
  where user_id = auth.uid() and endpoint = p_endpoint;
end;
$$;
revoke all on function public.cv_remove_web_push_subscription(text) from public, anon;
grant execute on function public.cv_remove_web_push_subscription(text) to authenticated;

create or replace function public.cv_get_webpush_vapid_private_key()
returns text
language sql
security definer
set search_path = ''
as $$
  select decrypted_secret
  from vault.decrypted_secrets
  where name = 'CREATORVERSE_WEBPUSH_PRIVATE_KEY'
  limit 1
$$;
revoke all on function public.cv_get_webpush_vapid_private_key() from public, anon, authenticated;
grant execute on function public.cv_get_webpush_vapid_private_key() to service_role;

create or replace function private.cv_send_daily_morning_notifications()
returns integer
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_count integer := 0;
  v_lagos_day_start timestamptz;
begin
  v_lagos_day_start :=
    (date_trunc('day', now() at time zone 'Africa/Lagos') at time zone 'Africa/Lagos');

  insert into public.cv_notifications(
    user_id, type, title, body, href, category, priority
  )
  select
    p.id,
    'morning_reminder',
    'Good morning from CreatorVerse',
    'A new day brings new opportunities to learn, grow and achieve your goals. Take a moment to plan your day, stay focused and make today count.',
    'dashboard.html',
    'general',
    'normal'
  from public.profiles p
  where not exists (
    select 1
    from public.cv_notifications n
    where n.user_id = p.id
      and n.type = 'morning_reminder'
      and n.created_at >= v_lagos_day_start
  );

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;
revoke all on function private.cv_send_daily_morning_notifications() from public, anon, authenticated;

do $$
declare
  v_job bigint;
begin
  for v_job in
    select jobid from cron.job where jobname = 'cv-daily-morning-reminder'
  loop
    perform cron.unschedule(v_job);
  end loop;

  -- cron.timezone is GMT on this database: 05:00 UTC = 06:00 in Nigeria.
  perform cron.schedule(
    'cv-daily-morning-reminder',
    '0 5 * * *',
    'select private.cv_send_daily_morning_notifications();'
  );
end;
$$;
