-- Demo seed data for G Kampus (Turkish table names)
-- Run in Supabase SQL Editor as project owner/service role.

do $$
declare
  v_admin_id uuid;
  v_student_id uuid;
  v_alg_id uuid;
  v_mobil_id uuid;
  v_db_id uuid;
begin
  -- Profiles (admin + sample student)
  if to_regclass('public.profiller') is not null then
    -- Admin profile: use existing profile id or an unused auth.users id.
    select id into v_admin_id
      from public.profiller
     where student_number = 'admin001'
     limit 1;

    if v_admin_id is null then
      select u.id into v_admin_id
        from auth.users u
       where not exists (
               select 1 from public.profiller p where p.id = u.id
             )
       order by u.created_at asc
       limit 1;
    end if;

    if v_admin_id is not null then
      insert into public.profiller (
        id, full_name, role, student_number, department, grade, gpa, bio, course_count, notifications_enabled
      ) values (
        v_admin_id, 'Kampus Admin', 'Admin', 'admin001',
        'Bilgisayar Mühendisliği', 'Yönetici', '4.00', 'Demo yönetici hesabı', 4, true
      )
      on conflict (id) do update
        set full_name = excluded.full_name,
            role = excluded.role,
            student_number = excluded.student_number,
            department = excluded.department,
            grade = excluded.grade,
            gpa = excluded.gpa,
            bio = excluded.bio,
            course_count = excluded.course_count,
            notifications_enabled = excluded.notifications_enabled;
    else
      raise notice 'Admin profile skipped: auth.users tablosunda boşta kullanıcı bulunamadı.';
    end if;

    -- Student profile: use existing profile id or another unused auth.users id.
    select id into v_student_id
      from public.profiller
     where student_number = '20240001'
     limit 1;

    if v_student_id is null then
      select u.id into v_student_id
        from auth.users u
       where u.id <> coalesce(v_admin_id, '00000000-0000-0000-0000-000000000000'::uuid)
         and not exists (
               select 1 from public.profiller p where p.id = u.id
             )
       order by u.created_at asc
       limit 1;
    end if;

    if v_student_id is not null then
      insert into public.profiller (
        id, full_name, role, student_number, department, grade, gpa, bio, course_count, notifications_enabled
      ) values (
        v_student_id, 'Test Kullanıcı', 'Öğrenci', '20240001',
        'Bilgisayar Mühendisliği', '2. Sınıf', '3.41', 'Demo test hesabı', 4, true
      )
      on conflict (id) do update
        set full_name = excluded.full_name,
            role = excluded.role,
            student_number = excluded.student_number,
            department = excluded.department,
            grade = excluded.grade,
            gpa = excluded.gpa,
            bio = excluded.bio,
            course_count = excluded.course_count,
            notifications_enabled = excluded.notifications_enabled;
    else
      raise notice 'Student profile skipped: ikinci uygun auth.users kaydı bulunamadı.';
    end if;
  end if;

  -- Courses
  if to_regclass('public.dersler') is not null then
    delete from public.dersler
     where title in ('Algoritmalar', 'Mobil Programlama', 'Veritabanı Sistemleri');

    insert into public.dersler (title, instructor, credit, ects)
    values
      ('Algoritmalar', 'Dr. Selin Kaya', '4', '6'),
      ('Mobil Programlama', 'Doç. Emre Aydın', '3', '5'),
      ('Veritabanı Sistemleri', 'Dr. Ceren Yılmaz', '3', '5');

    select id into v_alg_id from public.dersler where title = 'Algoritmalar' limit 1;
    select id into v_mobil_id from public.dersler where title = 'Mobil Programlama' limit 1;
    select id into v_db_id from public.dersler where title = 'Veritabanı Sistemleri' limit 1;
  end if;

  -- Schedule
  if to_regclass('public.ders_programi') is not null and v_student_id is not null then
    delete from public.ders_programi where profile_id = v_student_id;

    if v_alg_id is not null then
      insert into public.ders_programi (
        profile_id, course_id, time_label, day_label, location, color, badge, exam_summary, letter
      ) values (
        v_student_id, v_alg_id, 'Pzt 09:00-10:40', 'Pazartesi', 'B-203', '#31A8AD', 'Haftalık', 'Vize: 80 / Final: -', '-'
      );
    end if;

    if v_mobil_id is not null then
      insert into public.ders_programi (
        profile_id, course_id, time_label, day_label, location, color, badge, exam_summary, letter
      ) values (
        v_student_id, v_mobil_id, 'Sal 13:00-14:40', 'Salı', 'Lab-2', '#FABB59', 'Laboratuvar', 'Quiz: 90 / Proje: -', '-'
      );
    end if;

    if v_db_id is not null then
      insert into public.ders_programi (
        profile_id, course_id, time_label, day_label, location, color, badge, exam_summary, letter
      ) values (
        v_student_id, v_db_id, 'Per 10:00-11:40', 'Perşembe', 'C-110', '#ED7568', 'Teorik', 'Vize: - / Final: -', '-'
      );
    end if;
  end if;

  -- Assignments
  if to_regclass('public.odevler') is not null and v_student_id is not null then
    delete from public.odevler where profile_id = v_student_id;

    if v_mobil_id is not null then
      insert into public.odevler (
        profile_id, course_id, title, description, deadline, is_completed, is_overdue, status, document_info, submission_note
      ) values (
        v_student_id, v_mobil_id,
        'Flutter Mesajlaşma Arayüzü',
        'WhatsApp benzeri sohbet ekranı ve state akışını tamamlayın.',
        (now() + interval '6 day')::timestamptz,
        false, false, 'Aktif',
        'brief_v2.pdf', null
      );
    end if;

    if v_db_id is not null then
      insert into public.odevler (
        profile_id, course_id, title, description, deadline, is_completed, is_overdue, status, document_info, submission_note
      ) values (
        v_student_id, v_db_id,
        'ER Diyagramı ve SQL',
        'Kampus uygulaması için normalize edilmiş şema tasarlayın.',
        (now() + interval '3 day')::timestamptz,
        false, false, 'Aktif',
        'schema_template.sql', null
      );
    end if;
  end if;

  -- Announcements
  if to_regclass('public.duyurular') is not null then
    delete from public.duyurular
     where title in (
       'Bahar Şenliği Başlıyor',
       'Kütüphane Çalışma Saatleri Güncellendi',
       'Final Haftası Etüt Programı'
     );

    insert into public.duyurular (title, description, scope, published_at, is_new)
    values
      (
        'Bahar Şenliği Başlıyor',
        'Şenlik programı yayınlandı. Kulüp stantları 12 Mayıs''ta açılıyor.',
        'universite', now() - interval '2 hour', true
      ),
      (
        'Kütüphane Çalışma Saatleri Güncellendi',
        'Final döneminde kütüphane hafta içi 23:00''a kadar açık olacaktır.',
        'fakulte', now() - interval '1 day', true
      ),
      (
        'Final Haftası Etüt Programı',
        'Bölüm etüt saatleri danışman hocalar tarafından duyuruldu.',
        'bolum', now() - interval '3 day', false
      );
  end if;

  -- Academic calendar
  if to_regclass('public.akademik_takvim') is not null then
    delete from public.akademik_takvim
     where title in ('Ders Ekle-Bırak', 'Vize Haftası', 'Final Haftası');

    insert into public.akademik_takvim (title, range_label, color)
    values
      ('Ders Ekle-Bırak', '16-20 Eylül', '#31A8AD'),
      ('Vize Haftası', '4-10 Kasım', '#FABB59'),
      ('Final Haftası', '6-15 Ocak', '#ED7568');
  end if;

  -- Menu items (yemek listesi)
  if to_regclass('public.menu_ogeleri') is not null then
    delete from public.menu_ogeleri
     where title in (
       'Mercimek Çorbası • Tavuk Sote • Pilav • Ayran',
       'Domates Çorbası • Etli Nohut • Bulgur • Cacık',
       'Ezogelin • Izgara Köfte • Makarna • Salata'
     );

    insert into public.menu_ogeleri (title, menu_date)
    values
      ('Mercimek Çorbası • Tavuk Sote • Pilav • Ayran', current_date),
      ('Domates Çorbası • Etli Nohut • Bulgur • Cacık', current_date + interval '1 day'),
      ('Ezogelin • Izgara Köfte • Makarna • Salata', current_date + interval '2 day');
  end if;
end $$;
