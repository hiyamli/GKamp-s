-- Poll message support for chat
-- Run in Supabase SQL Editor.

begin;

do $$
declare
  target_table text;
begin
  if to_regclass('public.messages') is not null then
    target_table := 'messages';
  elsif to_regclass('public.mesajlar') is not null then
    target_table := 'mesajlar';
  else
    raise notice 'messages table not found; poll migration skipped.';
    return;
  end if;

  execute format(
    'alter table public.%I add column if not exists message_type text not null default ''text''',
    target_table
  );
  execute format(
    'alter table public.%I add column if not exists payload_json jsonb',
    target_table
  );

  execute format(
    'create index if not exists idx_%I_message_type on public.%I (message_type)',
    target_table,
    target_table
  );
  execute format(
    'create index if not exists idx_%I_payload_json on public.%I using gin (payload_json)',
    target_table,
    target_table
  );
end $$;

commit;
