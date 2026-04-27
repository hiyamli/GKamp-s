-- Per-user hidden conversation persistence
-- "Delete conversation" semantics: hide/archive per-user, not leave group.

begin;

create table if not exists public.hidden_conversations (
  profile_id uuid not null,
  group_id uuid not null,
  hidden_at timestamptz not null default now(),
  constraint hidden_conversations_pkey primary key (profile_id, group_id),
  constraint hidden_conversations_profile_fk
    foreign key (profile_id) references public.profiles(id) on delete cascade,
  constraint hidden_conversations_group_fk
    foreign key (group_id) references public.groups(id) on delete cascade
);

create index if not exists idx_hidden_conversations_profile
  on public.hidden_conversations (profile_id);

create index if not exists idx_hidden_conversations_group
  on public.hidden_conversations (group_id);

alter table public.hidden_conversations enable row level security;

drop policy if exists "hidden_conversations_select_own" on public.hidden_conversations;
create policy "hidden_conversations_select_own"
on public.hidden_conversations
for select
to authenticated
using (profile_id = auth.uid());

drop policy if exists "hidden_conversations_insert_own" on public.hidden_conversations;
create policy "hidden_conversations_insert_own"
on public.hidden_conversations
for insert
to authenticated
with check (profile_id = auth.uid());

drop policy if exists "hidden_conversations_update_own" on public.hidden_conversations;
create policy "hidden_conversations_update_own"
on public.hidden_conversations
for update
to authenticated
using (profile_id = auth.uid())
with check (profile_id = auth.uid());

drop policy if exists "hidden_conversations_delete_own" on public.hidden_conversations;
create policy "hidden_conversations_delete_own"
on public.hidden_conversations
for delete
to authenticated
using (profile_id = auth.uid());

commit;
