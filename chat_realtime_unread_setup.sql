-- Chat realtime and unread count setup
-- Run in Supabase SQL Editor (project owner role).

begin;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if to_regclass('public.messages') is not null
       and not exists (
         select 1
         from pg_publication_tables
         where pubname = 'supabase_realtime'
           and schemaname = 'public'
           and tablename = 'messages'
       ) then
      execute 'alter publication supabase_realtime add table public.messages';
    end if;

    if to_regclass('public.unread_conversation_counts') is not null
       and not exists (
         select 1
         from pg_publication_tables
         where pubname = 'supabase_realtime'
           and schemaname = 'public'
           and tablename = 'unread_conversation_counts'
       ) then
      execute 'alter publication supabase_realtime add table public.unread_conversation_counts';
    end if;

    if to_regclass('public.groups') is not null
       and not exists (
         select 1
         from pg_publication_tables
         where pubname = 'supabase_realtime'
           and schemaname = 'public'
           and tablename = 'groups'
       ) then
      execute 'alter publication supabase_realtime add table public.groups';
    end if;

    if to_regclass('public.group_members') is not null
       and not exists (
         select 1
         from pg_publication_tables
         where pubname = 'supabase_realtime'
           and schemaname = 'public'
           and tablename = 'group_members'
       ) then
      execute 'alter publication supabase_realtime add table public.group_members';
    end if;
  else
    raise notice 'supabase_realtime yayını bulunamadı. Önce Supabase Realtime etkin olmalı.';
  end if;
end $$;

do $$
begin
  if to_regclass('public.messages') is null
     or to_regclass('public.group_members') is null
     or to_regclass('public.unread_conversation_counts') is null then
    raise notice 'messages / group_members / unread_conversation_counts tabloları eksik, unread trigger kurulmadı.';
    return;
  end if;

  execute $fn$
    create or replace function public.increment_unread_counts_on_message_insert()
    returns trigger
    language plpgsql
    security definer
    set search_path = public
    as $body$
    begin
      insert into public.unread_conversation_counts (
        profile_id,
        group_id,
        unread_count
      )
      select
        gm.profile_id,
        new.group_id,
        1
      from public.group_members gm
      where gm.group_id = new.group_id
        and gm.profile_id is not null
        and gm.profile_id <> new.sender_profile_id
      on conflict (profile_id, group_id)
      do update
      set unread_count = public.unread_conversation_counts.unread_count + 1;

      return new;
    end;
    $body$;
  $fn$;

  execute 'drop trigger if exists trg_messages_increment_unread_counts on public.messages';
  execute '
    create trigger trg_messages_increment_unread_counts
    after insert on public.messages
    for each row
    execute function public.increment_unread_counts_on_message_insert()
  ';
end $$;

commit;
