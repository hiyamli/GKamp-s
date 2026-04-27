-- Group admin management and direct-message read receipt helpers
-- Run in Supabase SQL Editor (project owner role).

begin;

create or replace function public.set_group_member_role_secure(
  p_group_id uuid,
  p_target_profile_id uuid,
  p_new_role text
)
returns boolean
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_actor_role text;
  v_target_role text;
  v_new_role text := lower(coalesce(p_new_role, 'member'));
  v_updated int := 0;
begin
  if v_uid is null then
    return false;
  end if;

  select gm.role
    into v_actor_role
    from public.group_members gm
   where gm.group_id = p_group_id
     and gm.profile_id = v_uid
   limit 1;

  if coalesce(v_actor_role, '') <> 'owner' then
    return false;
  end if;

  if v_new_role not in ('member', 'admin') then
    return false;
  end if;

  select gm.role
    into v_target_role
    from public.group_members gm
   where gm.group_id = p_group_id
     and gm.profile_id = p_target_profile_id
   limit 1;

  if v_target_role is null or v_target_role = 'owner' then
    return false;
  end if;

  update public.group_members
     set role = v_new_role
   where group_id = p_group_id
     and profile_id = p_target_profile_id;

  get diagnostics v_updated = row_count;
  return v_updated > 0;
end;
$fn$;

create or replace function public.remove_group_member_secure(
  p_group_id uuid,
  p_target_profile_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_actor_role text;
  v_target_role text;
  v_deleted int := 0;
begin
  if v_uid is null then
    return false;
  end if;

  select gm.role
    into v_actor_role
    from public.group_members gm
   where gm.group_id = p_group_id
     and gm.profile_id = v_uid
   limit 1;

  if coalesce(v_actor_role, '') not in ('owner', 'admin') then
    return false;
  end if;

  select gm.role
    into v_target_role
    from public.group_members gm
   where gm.group_id = p_group_id
     and gm.profile_id = p_target_profile_id
   limit 1;

  if v_target_role is null or v_target_role = 'owner' then
    return false;
  end if;

  if v_actor_role = 'admin' and v_target_role = 'admin' then
    return false;
  end if;

  delete from public.group_members
   where group_id = p_group_id
     and profile_id = p_target_profile_id;

  get diagnostics v_deleted = row_count;

  if v_deleted > 0 and to_regclass('public.unread_conversation_counts') is not null then
    delete from public.unread_conversation_counts
     where group_id = p_group_id
       and profile_id = p_target_profile_id;
  end if;

  return v_deleted > 0;
end;
$fn$;

create or replace function public.is_direct_conversation_read_by_peer(
  p_group_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_is_direct boolean := false;
  v_is_member boolean := false;
begin
  if v_uid is null then
    return false;
  end if;

  select g.is_direct
    into v_is_direct
    from public.groups g
   where g.id = p_group_id
   limit 1;

  if coalesce(v_is_direct, false) = false then
    return false;
  end if;

  select exists(
    select 1
      from public.group_members gm
     where gm.group_id = p_group_id
       and gm.profile_id = v_uid
  )
    into v_is_member;

  if v_is_member = false then
    return false;
  end if;

  return not exists (
    select 1
      from public.unread_conversation_counts u
     where u.group_id = p_group_id
       and u.profile_id <> v_uid
       and coalesce(u.unread_count, 0) > 0
  );
end;
$fn$;

revoke all on function public.set_group_member_role_secure(uuid, uuid, text) from public;
grant execute on function public.set_group_member_role_secure(uuid, uuid, text) to authenticated;

revoke all on function public.remove_group_member_secure(uuid, uuid) from public;
grant execute on function public.remove_group_member_secure(uuid, uuid) to authenticated;

revoke all on function public.is_direct_conversation_read_by_peer(uuid) from public;
grant execute on function public.is_direct_conversation_read_by_peer(uuid) to authenticated;

commit;
