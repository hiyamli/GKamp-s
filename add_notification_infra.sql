-- Notification infrastructure migration
-- Run in Supabase SQL Editor.

begin;

do $$
begin
  if to_regclass('public.schedule_items') is not null then
    execute 'alter table public.schedule_items add column if not exists starts_at timestamptz';
  elsif to_regclass('public.ders_programi') is not null then
    execute 'alter table public.ders_programi add column if not exists starts_at timestamptz';
  end if;

  if to_regclass('public.calendar_events') is not null then
    execute 'alter table public.calendar_events add column if not exists starts_at timestamptz';
    execute 'alter table public.calendar_events add column if not exists ends_at timestamptz';
    execute 'alter table public.calendar_events add column if not exists event_type text';
  elsif to_regclass('public.akademik_takvim') is not null then
    execute 'alter table public.akademik_takvim add column if not exists starts_at timestamptz';
    execute 'alter table public.akademik_takvim add column if not exists ends_at timestamptz';
    execute 'alter table public.akademik_takvim add column if not exists event_type text';
  end if;
end $$;

create table if not exists public.device_push_tokens (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  device_token text not null,
  platform text not null,
  enabled boolean not null default true,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists idx_device_push_tokens_token
  on public.device_push_tokens (device_token);

create unique index if not exists idx_device_push_tokens_profile_token
  on public.device_push_tokens (profile_id, device_token);

create index if not exists idx_device_push_tokens_profile_enabled
  on public.device_push_tokens (profile_id, enabled);

alter table public.device_push_tokens enable row level security;

drop policy if exists "device tokens select own" on public.device_push_tokens;
create policy "device tokens select own"
  on public.device_push_tokens
  for select
  using (auth.uid() = profile_id);

drop policy if exists "device tokens insert own" on public.device_push_tokens;
create policy "device tokens insert own"
  on public.device_push_tokens
  for insert
  with check (auth.uid() = profile_id);

drop policy if exists "device tokens update own" on public.device_push_tokens;
create policy "device tokens update own"
  on public.device_push_tokens
  for update
  using (auth.uid() = profile_id)
  with check (auth.uid() = profile_id);

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if to_regclass('public.announcements') is not null and not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'announcements'
    ) then
      execute 'alter publication supabase_realtime add table public.announcements';
    end if;

    if to_regclass('public.menu_items') is not null and not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'menu_items'
    ) then
      execute 'alter publication supabase_realtime add table public.menu_items';
    end if;
  end if;
end $$;

commit;
