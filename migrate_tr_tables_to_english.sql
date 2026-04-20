-- Turkish table names -> English table names
-- Run in Supabase SQL Editor (project owner role).

begin;

do $$
begin
  if to_regclass('public.profiller') is not null
     and to_regclass('public.profiles') is null then
    execute 'alter table public.profiller rename to profiles';
  end if;

  if to_regclass('public.dersler') is not null
     and to_regclass('public.courses') is null then
    execute 'alter table public.dersler rename to courses';
  end if;

  if to_regclass('public.ders_programi') is not null
     and to_regclass('public.schedule_items') is null then
    execute 'alter table public.ders_programi rename to schedule_items';
  end if;

  if to_regclass('public.odevler') is not null
     and to_regclass('public.assignments') is null then
    execute 'alter table public.odevler rename to assignments';
  end if;

  if to_regclass('public.duyurular') is not null
     and to_regclass('public.announcements') is null then
    execute 'alter table public.duyurular rename to announcements';
  end if;

  if to_regclass('public.akademik_takvim') is not null
     and to_regclass('public.calendar_events') is null then
    execute 'alter table public.akademik_takvim rename to calendar_events';
  end if;

  if to_regclass('public.gruplar') is not null
     and to_regclass('public.groups') is null then
    execute 'alter table public.gruplar rename to groups';
  end if;

  if to_regclass('public.grup_uyeleri') is not null
     and to_regclass('public.group_members') is null then
    execute 'alter table public.grup_uyeleri rename to group_members';
  end if;

  if to_regclass('public.mesajlar') is not null
     and to_regclass('public.messages') is null then
    execute 'alter table public.mesajlar rename to messages';
  end if;

  if to_regclass('public.okunmayan_mesaj_sayilari') is not null
     and to_regclass('public.unread_conversation_counts') is null then
    execute 'alter table public.okunmayan_mesaj_sayilari rename to unread_conversation_counts';
  end if;

  if to_regclass('public.menu_ogeleri') is not null
     and to_regclass('public.menu_items') is null then
    execute 'alter table public.menu_ogeleri rename to menu_items';
  end if;
end $$;

-- Recreate RPC fallbacks against English table names.
create or replace function public.leave_group_secure(p_group_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_count int := 0;
begin
  if v_uid is null then
    return false;
  end if;

  delete from public.group_members
   where group_id = p_group_id
     and profile_id = v_uid;

  select count(*)
    into v_count
    from public.group_members
   where group_id = p_group_id
     and profile_id = v_uid;

  return v_count = 0;
end;
$fn$;

create or replace function public.delete_message_for_everyone_secure(
  p_message_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_updated int := 0;
begin
  if v_uid is null then
    return false;
  end if;

  update public.messages
     set message = 'Bu mesaj silindi',
         attachment = null,
         reply_to = null
   where id = p_message_id
     and sender_profile_id = v_uid;

  get diagnostics v_updated = row_count;
  return v_updated > 0;
end;
$fn$;

revoke all on function public.leave_group_secure(uuid) from public;
grant execute on function public.leave_group_secure(uuid) to authenticated;

revoke all on function public.delete_message_for_everyone_secure(uuid) from public;
grant execute on function public.delete_message_for_everyone_secure(uuid) to authenticated;

-- Performance indexes for common access paths.
do $$
begin
  if to_regclass('public.messages') is not null then
    execute 'create index if not exists idx_messages_group_created_at on public.messages (group_id, created_at desc)';
    execute 'create index if not exists idx_messages_sender_profile on public.messages (sender_profile_id)';
  end if;

  if to_regclass('public.unread_conversation_counts') is not null then
    execute 'create index if not exists idx_unread_profile_group on public.unread_conversation_counts (profile_id, group_id)';
  end if;

  if to_regclass('public.group_members') is not null then
    execute 'create index if not exists idx_group_members_profile_group on public.group_members (profile_id, group_id)';
    execute 'create index if not exists idx_group_members_group_profile on public.group_members (group_id, profile_id)';
  end if;

  if to_regclass('public.schedule_items') is not null then
    execute 'create index if not exists idx_schedule_profile_created on public.schedule_items (profile_id, created_at desc)';
  end if;

  if to_regclass('public.assignments') is not null then
    execute 'create index if not exists idx_assignments_profile_created on public.assignments (profile_id, created_at desc)';
  end if;

  if to_regclass('public.announcements') is not null then
    execute 'create index if not exists idx_announcements_published on public.announcements (published_at desc)';
  end if;

  if to_regclass('public.profiles') is not null then
    execute 'create index if not exists idx_profiles_student_number on public.profiles (student_number)';
  end if;

  if to_regclass('public.menu_items') is not null then
    execute 'create index if not exists idx_menu_items_date on public.menu_items (menu_date desc)';
  end if;

  if to_regclass('public.groups') is not null then
    execute 'create index if not exists idx_groups_created on public.groups (created_at desc)';
  end if;
end $$;

commit;

-- Verify migration result.
select table_name
from information_schema.tables
where table_schema = 'public'
  and table_name in (
    'profiles',
    'courses',
    'schedule_items',
    'assignments',
    'announcements',
    'calendar_events',
    'groups',
    'group_members',
    'messages',
    'unread_conversation_counts',
    'menu_items'
  )
order by table_name;
