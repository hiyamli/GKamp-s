-- Reset all app data tables except profiles, then seed test data.
-- Safe scope: keeps public.profiles/public.profiller rows intact.
-- Run in Supabase SQL Editor with project owner/service role.

begin;

do $$
declare
  tbl_courses text;
  tbl_schedule text;
  tbl_assignments text;
  tbl_announcements text;
  tbl_calendar text;
  tbl_groups text;
  tbl_group_members text;
  tbl_messages text;
  tbl_unread text;
  tbl_menu text;
  tbl_hidden text;

  col_avatar_path text;
  col_group_avatar_path text;
  col_muted_until text;
  col_created_at text;

  v_profile_a uuid;
  v_profile_b uuid;
  v_profile_c uuid;

  v_course_1 uuid;
  v_course_2 uuid;
  v_course_3 uuid;

  v_group_1 uuid;
  v_group_2 uuid;
  v_group_dm uuid;
begin
  -- Resolve English/Turkish table names.
  tbl_courses := case
    when to_regclass('public.courses') is not null then 'courses'
    when to_regclass('public.dersler') is not null then 'dersler'
    else null
  end;

  tbl_schedule := case
    when to_regclass('public.schedule_items') is not null then 'schedule_items'
    when to_regclass('public.ders_programi') is not null then 'ders_programi'
    else null
  end;

  tbl_assignments := case
    when to_regclass('public.assignments') is not null then 'assignments'
    when to_regclass('public.odevler') is not null then 'odevler'
    else null
  end;

  tbl_announcements := case
    when to_regclass('public.announcements') is not null then 'announcements'
    when to_regclass('public.duyurular') is not null then 'duyurular'
    else null
  end;

  tbl_calendar := case
    when to_regclass('public.calendar_events') is not null then 'calendar_events'
    when to_regclass('public.akademik_takvim') is not null then 'akademik_takvim'
    else null
  end;

  tbl_groups := case
    when to_regclass('public.groups') is not null then 'groups'
    when to_regclass('public.gruplar') is not null then 'gruplar'
    else null
  end;

  tbl_group_members := case
    when to_regclass('public.group_members') is not null then 'group_members'
    when to_regclass('public.grup_uyeleri') is not null then 'grup_uyeleri'
    else null
  end;

  tbl_messages := case
    when to_regclass('public.messages') is not null then 'messages'
    when to_regclass('public.mesajlar') is not null then 'mesajlar'
    else null
  end;

  tbl_unread := case
    when to_regclass('public.unread_conversation_counts') is not null then 'unread_conversation_counts'
    when to_regclass('public.okunmayan_mesaj_sayilari') is not null then 'okunmayan_mesaj_sayilari'
    else null
  end;

  tbl_menu := case
    when to_regclass('public.menu_items') is not null then 'menu_items'
    when to_regclass('public.menu_ogeleri') is not null then 'menu_ogeleri'
    else null
  end;

  tbl_hidden := case
    when to_regclass('public.hidden_conversations') is not null then 'hidden_conversations'
    when to_regclass('public.gizlenen_konusmalar') is not null then 'gizlenen_konusmalar'
    else null
  end;

  -- Detect optional columns for compatibility.
  col_avatar_path := case
    when exists (
      select 1 from information_schema.columns
      where table_schema = 'public' and table_name = coalesce(tbl_groups, '') and column_name = 'avatar_path'
    ) then 'avatar_path'
    else null
  end;

  col_group_avatar_path := case
    when exists (
      select 1 from information_schema.columns
      where table_schema = 'public' and table_name = coalesce(tbl_group_members, '') and column_name = 'role'
    ) then 'role'
    else null
  end;

  col_muted_until := case
    when exists (
      select 1 from information_schema.columns
      where table_schema = 'public' and table_name = coalesce(tbl_groups, '') and column_name = 'muted_until'
    ) then 'muted_until'
    else null
  end;

  col_created_at := case
    when exists (
      select 1 from information_schema.columns
      where table_schema = 'public' and table_name = coalesce(tbl_messages, '') and column_name = 'created_at'
    ) then 'created_at'
    else null
  end;

  -- Pick test users from existing profiles (profiles are preserved).
  if to_regclass('public.profiles') is not null then
    execute 'select id from public.profiles order by created_at asc nulls last, id asc limit 1' into v_profile_a;
    execute 'select id from public.profiles order by created_at asc nulls last, id asc offset 1 limit 1' into v_profile_b;
    execute 'select id from public.profiles order by created_at asc nulls last, id asc offset 2 limit 1' into v_profile_c;
  elsif to_regclass('public.profiller') is not null then
    execute 'select id from public.profiller order by created_at asc nulls last, id asc limit 1' into v_profile_a;
    execute 'select id from public.profiller order by created_at asc nulls last, id asc offset 1 limit 1' into v_profile_b;
    execute 'select id from public.profiller order by created_at asc nulls last, id asc offset 2 limit 1' into v_profile_c;
  end if;

  if v_profile_a is null then
    raise exception 'Profiles tablosunda en az 1 kayıt olmalı. Önce profile oluşturun.';
  end if;
  if v_profile_b is null then
    v_profile_b := v_profile_a;
  end if;
  if v_profile_c is null then
    v_profile_c := v_profile_b;
  end if;

  -- 1) Clear data tables (except profiles).
  if tbl_hidden is not null then
    execute format('delete from public.%I', tbl_hidden);
  end if;

  if tbl_unread is not null then
    execute format('delete from public.%I', tbl_unread);
  end if;

  if tbl_messages is not null then
    execute format('delete from public.%I', tbl_messages);
  end if;

  if tbl_group_members is not null then
    execute format('delete from public.%I', tbl_group_members);
  end if;

  if tbl_groups is not null then
    execute format('delete from public.%I', tbl_groups);
  end if;

  if tbl_assignments is not null then
    execute format('delete from public.%I', tbl_assignments);
  end if;

  if tbl_schedule is not null then
    execute format('delete from public.%I', tbl_schedule);
  end if;

  if tbl_courses is not null then
    execute format('delete from public.%I', tbl_courses);
  end if;

  if tbl_announcements is not null then
    execute format('delete from public.%I', tbl_announcements);
  end if;

  if tbl_calendar is not null then
    execute format('delete from public.%I', tbl_calendar);
  end if;

  if tbl_menu is not null then
    execute format('delete from public.%I', tbl_menu);
  end if;

  -- 2) Seed courses.
  if tbl_courses is not null then
    execute format(
      'insert into public.%I (title, instructor, credit, ects) values
       (''Mobil Programlama'', ''Dr. Selin Kaya'', ''4'', ''6''),
       (''Veritabanı Sistemleri'', ''Doç. Emre Aydın'', ''3'', ''5''),
       (''Yazılım Testi'', ''Dr. Ceren Yılmaz'', ''3'', ''5'')
       returning id',
      tbl_courses
    ) into v_course_1;

    execute format(
      'select id from public.%I where title = ''Veritabanı Sistemleri'' limit 1',
      tbl_courses
    ) into v_course_2;

    execute format(
      'select id from public.%I where title = ''Yazılım Testi'' limit 1',
      tbl_courses
    ) into v_course_3;
  end if;

  -- 3) Seed schedule.
  if tbl_schedule is not null then
    if v_course_1 is not null then
      execute format(
        'insert into public.%I (profile_id, course_id, time_label, day_label, location, color, badge, exam_summary, letter)
         values ($1, $2, ''Pzt 09:00-10:40'', ''Pazartesi'', ''Lab-2'', ''#31A8AD'', ''Haftalık'', ''Vize: 82 / Final: -'', ''-'')',
        tbl_schedule
      ) using v_profile_a, v_course_1;
    end if;
    if v_course_2 is not null then
      execute format(
        'insert into public.%I (profile_id, course_id, time_label, day_label, location, color, badge, exam_summary, letter)
         values ($1, $2, ''Sal 13:00-14:40'', ''Salı'', ''C-110'', ''#FABB59'', ''Laboratuvar'', ''Quiz: 90 / Proje: -'', ''-'')',
        tbl_schedule
      ) using v_profile_a, v_course_2;
    end if;
    if v_course_3 is not null then
      execute format(
        'insert into public.%I (profile_id, course_id, time_label, day_label, location, color, badge, exam_summary, letter)
         values ($1, $2, ''Per 10:00-11:40'', ''Perşembe'', ''B-203'', ''#ED7568'', ''Teorik'', ''Vize: - / Final: -'', ''-'')',
        tbl_schedule
      ) using v_profile_a, v_course_3;
    end if;
  end if;

  -- 4) Seed assignments.
  if tbl_assignments is not null then
    if v_course_1 is not null then
      execute format(
        'insert into public.%I (profile_id, course_id, title, description, deadline, is_completed, is_overdue, status, document_info, submission_note)
         values ($1, $2, ''Chat UI Redesign'', ''Mesajlaşma ekranını test verileri ile doğrula.'', now() + interval ''5 day'', false, false, ''Aktif'', ''chat_ui_brief.pdf'', null)',
        tbl_assignments
      ) using v_profile_a, v_course_1;
    end if;
    if v_course_2 is not null then
      execute format(
        'insert into public.%I (profile_id, course_id, title, description, deadline, is_completed, is_overdue, status, document_info, submission_note)
         values ($1, $2, ''SQL Trigger Kontrolü'', ''Unread trigger ve realtime akışını test et.'', now() + interval ''3 day'', false, false, ''Aktif'', ''trigger_checklist.sql'', null)',
        tbl_assignments
      ) using v_profile_a, v_course_2;
    end if;
  end if;

  -- 5) Seed announcements.
  if tbl_announcements is not null then
    execute format(
      'insert into public.%I (title, description, scope, published_at, is_new) values
       (''Test: Bahar Şenliği Duyurusu'', ''Bu kayıt test amacıyla eklendi.'', ''universite'', now() - interval ''2 hour'', true),
       (''Test: Kütüphane Saatleri'', ''Final haftası için güncellenmiştir.'', ''fakulte'', now() - interval ''1 day'', true),
       (''Test: Etüt Programı'', ''Bölüm etüt saatleri sistemde yayında.'', ''bolum'', now() - interval ''3 day'', false)',
      tbl_announcements
    );
  end if;

  -- 6) Seed calendar.
  if tbl_calendar is not null then
    execute format(
      'insert into public.%I (title, range_label, color) values
       (''Test: Ders Ekle-Bırak'', ''16-20 Eylül'', ''#31A8AD''),
       (''Test: Vize Haftası'', ''4-10 Kasım'', ''#FABB59''),
       (''Test: Final Haftası'', ''6-15 Ocak'', ''#ED7568'')',
      tbl_calendar
    );
  end if;

  -- 7) Seed menu.
  if tbl_menu is not null then
    execute format(
      'insert into public.%I (title, menu_date) values
       (''Mercimek Çorbası • Tavuk Sote • Pilav • Ayran'', current_date),
       (''Domates Çorbası • Etli Nohut • Bulgur • Cacık'', current_date + interval ''1 day''),
       (''Ezogelin • Izgara Köfte • Makarna • Salata'', current_date + interval ''2 day'')',
      tbl_menu
    );
  end if;

  -- 8) Seed groups.
  if tbl_groups is not null then
    if col_avatar_path is not null and col_muted_until is not null then
      execute format(
        'insert into public.%I (name, member_count, muted, muted_until, color, avatar_index, avatar_path, is_direct)
         values
         (''Mobile Dev Study Group'', ''3 uye'', false, null, ''#31A8AD'', 0, null, false)
         returning id',
        tbl_groups
      ) into v_group_1;

      execute format(
        'insert into public.%I (name, member_count, muted, muted_until, color, avatar_index, avatar_path, is_direct)
         values
         (''Veritabanı Proje Ekibi'', ''3 uye'', true, ''1 hafta'', ''#FABB59'', 1, null, false)
         returning id',
        tbl_groups
      ) into v_group_2;

      execute format(
        'insert into public.%I (name, member_count, muted, muted_until, color, avatar_index, avatar_path, is_direct)
         values
         (''Direkt Mesaj Test'', ''Direkt mesaj'', false, null, ''#31A8AD'', 0, null, true)
         returning id',
        tbl_groups
      ) into v_group_dm;
    elsif col_avatar_path is not null then
      execute format(
        'insert into public.%I (name, member_count, muted, color, avatar_index, avatar_path, is_direct)
         values
         (''Mobile Dev Study Group'', ''3 uye'', false, ''#31A8AD'', 0, null, false)
         returning id',
        tbl_groups
      ) into v_group_1;

      execute format(
        'insert into public.%I (name, member_count, muted, color, avatar_index, avatar_path, is_direct)
         values
         (''Veritabanı Proje Ekibi'', ''3 uye'', true, ''#FABB59'', 1, null, false)
         returning id',
        tbl_groups
      ) into v_group_2;

      execute format(
        'insert into public.%I (name, member_count, muted, color, avatar_index, avatar_path, is_direct)
         values
         (''Direkt Mesaj Test'', ''Direkt mesaj'', false, ''#31A8AD'', 0, null, true)
         returning id',
        tbl_groups
      ) into v_group_dm;
    else
      execute format(
        'insert into public.%I (name, member_count, muted, color, avatar_index, is_direct)
         values
         (''Mobile Dev Study Group'', ''3 uye'', false, ''#31A8AD'', 0, false)
         returning id',
        tbl_groups
      ) into v_group_1;

      execute format(
        'insert into public.%I (name, member_count, muted, color, avatar_index, is_direct)
         values
         (''Veritabanı Proje Ekibi'', ''3 uye'', true, ''#FABB59'', 1, false)
         returning id',
        tbl_groups
      ) into v_group_2;

      execute format(
        'insert into public.%I (name, member_count, muted, color, avatar_index, is_direct)
         values
         (''Direkt Mesaj Test'', ''Direkt mesaj'', false, ''#31A8AD'', 0, true)
         returning id',
        tbl_groups
      ) into v_group_dm;
    end if;
  end if;

  -- 9) Seed memberships.
  if tbl_group_members is not null and col_group_avatar_path is not null then
    if v_group_1 is not null then
      execute format(
        'insert into public.%I (group_id, profile_id, role) values
         ($1, $2, ''owner''), ($1, $3, ''member''), ($1, $4, ''member'')',
        tbl_group_members
      ) using v_group_1, v_profile_a, v_profile_b, v_profile_c;
    end if;

    if v_group_2 is not null then
      execute format(
        'insert into public.%I (group_id, profile_id, role) values
         ($1, $2, ''owner''), ($1, $3, ''admin''), ($1, $4, ''member'')',
        tbl_group_members
      ) using v_group_2, v_profile_a, v_profile_b, v_profile_c;
    end if;

    if v_group_dm is not null then
      execute format(
        'insert into public.%I (group_id, profile_id, role) values
         ($1, $2, ''member''), ($1, $3, ''member'')',
        tbl_group_members
      ) using v_group_dm, v_profile_a, v_profile_b;
    end if;
  elsif tbl_group_members is not null then
    if v_group_1 is not null then
      execute format(
        'insert into public.%I (group_id, profile_id) values ($1, $2), ($1, $3), ($1, $4)',
        tbl_group_members
      ) using v_group_1, v_profile_a, v_profile_b, v_profile_c;
    end if;
    if v_group_2 is not null then
      execute format(
        'insert into public.%I (group_id, profile_id) values ($1, $2), ($1, $3), ($1, $4)',
        tbl_group_members
      ) using v_group_2, v_profile_a, v_profile_b, v_profile_c;
    end if;
    if v_group_dm is not null then
      execute format(
        'insert into public.%I (group_id, profile_id) values ($1, $2), ($1, $3)',
        tbl_group_members
      ) using v_group_dm, v_profile_a, v_profile_b;
    end if;
  end if;

  -- 10) Seed messages.
  if tbl_messages is not null then
    if col_created_at is not null then
      if v_group_1 is not null then
        execute format(
          'insert into public.%I (group_id, sender_profile_id, message, time_label, is_me, is_system, created_at)
           values
           ($1, $2, ''Selam, test mesajı 1'', now() - interval ''90 minute'', false, false, now() - interval ''90 minute''),
           ($1, $3, ''UI düzeni güncellendi mi?'', now() - interval ''70 minute'', false, false, now() - interval ''70 minute''),
           ($1, $4, ''Evet, son build hazır.'', now() - interval ''50 minute'', false, false, now() - interval ''50 minute'')',
          tbl_messages
        ) using v_group_1, v_profile_b, v_profile_c, v_profile_a;
      end if;

      if v_group_2 is not null then
        execute format(
          'insert into public.%I (group_id, sender_profile_id, message, time_label, is_me, is_system, created_at)
           values
           ($1, $2, ''SQL migration tamamlandı.'', now() - interval ''45 minute'', false, false, now() - interval ''45 minute''),
           ($1, $3, ''Trigger testine başlıyorum.'', now() - interval ''20 minute'', false, false, now() - interval ''20 minute'')',
          tbl_messages
        ) using v_group_2, v_profile_b, v_profile_a;
      end if;

      if v_group_dm is not null then
        execute format(
          'insert into public.%I (group_id, sender_profile_id, message, time_label, is_me, is_system, created_at)
           values
           ($1, $2, ''DM test mesajı'', now() - interval ''15 minute'', false, false, now() - interval ''15 minute''),
           ($1, $3, ''Görüldü kontrolü burada test edilecek.'', now() - interval ''5 minute'', false, false, now() - interval ''5 minute'')',
          tbl_messages
        ) using v_group_dm, v_profile_a, v_profile_b;
      end if;
    else
      if v_group_1 is not null then
        execute format(
          'insert into public.%I (group_id, sender_profile_id, message, time_label, is_me, is_system)
           values
           ($1, $2, ''Selam, test mesajı 1'', now() - interval ''90 minute'', false, false),
           ($1, $3, ''UI düzeni güncellendi mi?'', now() - interval ''70 minute'', false, false),
           ($1, $4, ''Evet, son build hazır.'', now() - interval ''50 minute'', false, false)',
          tbl_messages
        ) using v_group_1, v_profile_b, v_profile_c, v_profile_a;
      end if;
      if v_group_2 is not null then
        execute format(
          'insert into public.%I (group_id, sender_profile_id, message, time_label, is_me, is_system)
           values
           ($1, $2, ''SQL migration tamamlandı.'', now() - interval ''45 minute'', false, false),
           ($1, $3, ''Trigger testine başlıyorum.'', now() - interval ''20 minute'', false, false)',
          tbl_messages
        ) using v_group_2, v_profile_b, v_profile_a;
      end if;
      if v_group_dm is not null then
        execute format(
          'insert into public.%I (group_id, sender_profile_id, message, time_label, is_me, is_system)
           values
           ($1, $2, ''DM test mesajı'', now() - interval ''15 minute'', false, false),
           ($1, $3, ''Görüldü kontrolü burada test edilecek.'', now() - interval ''5 minute'', false, false)',
          tbl_messages
        ) using v_group_dm, v_profile_a, v_profile_b;
      end if;
    end if;
  end if;

  -- 11) Seed unread counts.
  if tbl_unread is not null then
    if v_group_1 is not null then
      execute format(
        'insert into public.%I (profile_id, group_id, unread_count)
         select profile_id, group_id, max(unread_count)
         from (
           values
             ($1::uuid, $2::uuid, 2::int),
             ($3::uuid, $2::uuid, 0::int),
             ($4::uuid, $2::uuid, 1::int)
         ) as v(profile_id, group_id, unread_count)
         where profile_id is not null
         group by profile_id, group_id
         on conflict (profile_id, group_id)
         do update set unread_count = excluded.unread_count',
        tbl_unread
      ) using v_profile_a, v_group_1, v_profile_b, v_profile_c;
    end if;

    if v_group_2 is not null then
      execute format(
        'insert into public.%I (profile_id, group_id, unread_count)
         select profile_id, group_id, max(unread_count)
         from (
           values
             ($1::uuid, $2::uuid, 0::int),
             ($3::uuid, $2::uuid, 1::int),
             ($4::uuid, $2::uuid, 0::int)
         ) as v(profile_id, group_id, unread_count)
         where profile_id is not null
         group by profile_id, group_id
         on conflict (profile_id, group_id)
         do update set unread_count = excluded.unread_count',
        tbl_unread
      ) using v_profile_a, v_group_2, v_profile_b, v_profile_c;
    end if;

    if v_group_dm is not null then
      execute format(
        'insert into public.%I (profile_id, group_id, unread_count)
         select profile_id, group_id, max(unread_count)
         from (
           values
             ($1::uuid, $2::uuid, 1::int),
             ($3::uuid, $2::uuid, 0::int)
         ) as v(profile_id, group_id, unread_count)
         where profile_id is not null
         group by profile_id, group_id
         on conflict (profile_id, group_id)
         do update set unread_count = excluded.unread_count',
        tbl_unread
      ) using v_profile_a, v_group_dm, v_profile_b;
    end if;
  end if;

  -- 12) Optional hidden conversations seed.
  if tbl_hidden is not null and v_group_2 is not null then
    execute format(
      'insert into public.%I (profile_id, group_id, hidden_at)
       values ($1, $2, now() - interval ''1 day'')',
      tbl_hidden
    ) using v_profile_c, v_group_2;
  end if;
end $$;

commit;
