-- Ensure schedule + assignments exist for a specific profile id.
-- Target profile: f0fb3e36-a1fb-4879-bd0b-a49c033da8b1
-- Run in Supabase SQL Editor.

do $$
declare
  v_profile_id uuid := 'f0fb3e36-a1fb-4879-bd0b-a49c033da8b1'::uuid;

  tbl_profiles text;
  tbl_courses text;
  tbl_schedule text;
  tbl_assignments text;

  v_exists boolean := false;
  v_course_1 uuid;
  v_course_2 uuid;
  v_course_3 uuid;
begin
  tbl_profiles := case
    when to_regclass('public.profiles') is not null then 'profiles'
    when to_regclass('public.profiller') is not null then 'profiller'
    else null
  end;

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

  if tbl_profiles is null then
    raise exception 'profiles/profiller tablosu bulunamadı.';
  end if;

  execute format('select exists(select 1 from public.%I where id = $1)', tbl_profiles)
    into v_exists using v_profile_id;

  if not v_exists then
    raise exception 'Verilen uid profiles/profiller içinde bulunamadı: %', v_profile_id;
  end if;

  if tbl_courses is null then
    raise exception 'courses/dersler tablosu bulunamadı.';
  end if;

  -- Ensure demo courses exist.
  execute format(
    'insert into public.%I (title, instructor, credit, ects)
     values
       (''Mobil Programlama'', ''Dr. Selin Kaya'', ''4'', ''6''),
       (''Veritabanı Sistemleri'', ''Doç. Emre Aydın'', ''3'', ''5''),
       (''Yazılım Testi'', ''Dr. Ceren Yılmaz'', ''3'', ''5'')
     on conflict do nothing',
    tbl_courses
  );

  execute format('select id from public.%I where title = ''Mobil Programlama'' limit 1', tbl_courses)
    into v_course_1;
  execute format('select id from public.%I where title = ''Veritabanı Sistemleri'' limit 1', tbl_courses)
    into v_course_2;
  execute format('select id from public.%I where title = ''Yazılım Testi'' limit 1', tbl_courses)
    into v_course_3;

  -- Reset + seed schedule for target profile.
  if tbl_schedule is not null then
    execute format('delete from public.%I where profile_id = $1', tbl_schedule)
      using v_profile_id;

    if v_course_1 is not null then
      execute format(
        'insert into public.%I
         (profile_id, course_id, time_label, day_label, location, color, badge, exam_summary, letter)
         values
         ($1, $2, ''Pzt 09:00-10:40'', ''Pazartesi'', ''Lab-2'', ''#31A8AD'', ''Haftalık'', ''Vize: 82 / Final: -'', ''-'')',
        tbl_schedule
      ) using v_profile_id, v_course_1;
    end if;

    if v_course_2 is not null then
      execute format(
        'insert into public.%I
         (profile_id, course_id, time_label, day_label, location, color, badge, exam_summary, letter)
         values
         ($1, $2, ''Sal 13:00-14:40'', ''Salı'', ''C-110'', ''#FABB59'', ''Laboratuvar'', ''Quiz: 90 / Proje: -'', ''-'')',
        tbl_schedule
      ) using v_profile_id, v_course_2;
    end if;

    if v_course_3 is not null then
      execute format(
        'insert into public.%I
         (profile_id, course_id, time_label, day_label, location, color, badge, exam_summary, letter)
         values
         ($1, $2, ''Per 10:00-11:40'', ''Perşembe'', ''B-203'', ''#ED7568'', ''Teorik'', ''Vize: - / Final: -'', ''-'')',
        tbl_schedule
      ) using v_profile_id, v_course_3;
    end if;
  end if;

  -- Reset + seed assignments for target profile.
  if tbl_assignments is not null then
    execute format('delete from public.%I where profile_id = $1', tbl_assignments)
      using v_profile_id;

    if v_course_1 is not null then
      execute format(
        'insert into public.%I
         (profile_id, course_id, title, description, deadline, is_completed, is_overdue, status, document_info, submission_note)
         values
         ($1, $2, ''Chat UI Redesign'', ''Mesajlaşma ekranını test verileri ile doğrula.'', now() + interval ''5 day'', false, false, ''Aktif'', ''chat_ui_brief.pdf'', null)',
        tbl_assignments
      ) using v_profile_id, v_course_1;
    end if;

    if v_course_2 is not null then
      execute format(
        'insert into public.%I
         (profile_id, course_id, title, description, deadline, is_completed, is_overdue, status, document_info, submission_note)
         values
         ($1, $2, ''SQL Trigger Kontrolü'', ''Unread trigger ve realtime akışını test et.'', now() + interval ''3 day'', false, false, ''Aktif'', ''trigger_checklist.sql'', null)',
        tbl_assignments
      ) using v_profile_id, v_course_2;
    end if;
  end if;
end $$;
