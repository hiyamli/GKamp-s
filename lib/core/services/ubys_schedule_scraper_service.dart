import 'dart:convert';

import 'package:http/http.dart' as http;

import '../supabase/supabase_service.dart';

/// UBYS'den ders programını çeken ve Supabase'e kaydeden servis
class UbysScheduleScraperService {
  static const String _ubysBase = 'https://ubys.gibtu.edu.tr';
  static const List<String> _scheduleColors = [
    '#31A8AD',
    '#FABB59',
    '#ED7568',
    '#7C5CE7',
    '#4ECDC4',
    '#FF6B6B',
    '#45B7D1',
    '#96CEB4',
  ];

  static String _cookieString = '';

  static const List<String> _dayNames = [
    'Pazar', 'Pazartesi', 'Salı', 'Çarşamba',
    'Perşembe', 'Cuma', 'Cumartesi',
  ];

  static const List<String> _shortDayNames = [
    'Paz', 'Pzt', 'Sal', 'Car', 'Per', 'Cum', 'Cmt',
  ];

  static void _updateCookies(http.Response response) {
    final setCookie = response.headers['set-cookie'];
    if (setCookie == null) return;

    final newCookies = <String, String>{};
    for (final part in _cookieString.split(';')) {
      final trimmed = part.trim();
      final eq = trimmed.indexOf('=');
      if (eq > 0) {
        newCookies[trimmed.substring(0, eq)] = trimmed.substring(eq + 1);
      }
    }
    for (final part in setCookie.split(',')) {
      final trimmed = part.trim();
      final semi = trimmed.indexOf(';');
      final kvPart = semi >= 0 ? trimmed.substring(0, semi) : trimmed;
      final eq = kvPart.indexOf('=');
      if (eq > 0) {
        newCookies[kvPart.substring(0, eq).trim()] =
            kvPart.substring(eq + 1).trim();
      }
    }
    _cookieString = newCookies.entries
        .map((e) => '${e.key}=${e.value}')
        .join('; ');
  }

  static Map<String, String> _headers() => {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'tr-TR,tr;q=0.9,en;q=0.8',
        if (_cookieString.isNotEmpty) 'Cookie': _cookieString,
      };

  static Map<String, String> _jsonHeaders() => {
        ..._headers(),
        'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'application/json, text/html',
      };

  /// Login sayfasından anti-forgery token'ı çeker
  static Future<String> _getAntiForgeryToken() async {
    final response = await http.get(
      Uri.parse(_ubysBase),
      headers: _headers(),
    );
    _updateCookies(response);

    final match = RegExp(
      r'name="__RequestVerificationToken".*?value="([^"]+)"',
    ).firstMatch(response.body);
    if (match == null) {
      throw Exception('Anti-forgery token bulunamadı');
    }
    return match.group(1)!;
  }

  /// UBYS'ye giriş yapar
  static Future<void> _login({
    required String username,
    required String password,
  }) async {
    final token = await _getAntiForgeryToken();

    final response = await http
        .post(
          Uri.parse('$_ubysBase/Account/Login'),
          headers: {
            ..._headers(),
            'Content-Type': 'application/x-www-form-urlencoded',
            'X-Requested-With': 'XMLHttpRequest',
            'Referer': '$_ubysBase/',
          },
          body: {
            '__RequestVerificationToken': token,
            'username': username,
            'password': password,
          },
        )
        .timeout(const Duration(seconds: 15));

    _updateCookies(response);

    if (response.statusCode != 200) {
      throw Exception('UBYS giriş başarısız: HTTP ${response.statusCode}');
    }

    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      if (json['twoFactorAuthenticationIsActive'] == true) {
        throw Exception(
          'İki faktörlü kimlik doğrulama aktif. Şu an için desteklenmiyor.',
        );
      }
    } catch (e) {
      if (e is Exception && e.toString().contains('UBYS')) rethrow;
      throw Exception('UBYS giriş yanıtı anlaşılamadı');
    }
  }

  /// Varsa anketi geç
  static Future<void> _skipSurveyIfPresent() async {
    final response = await http.get(
      Uri.parse(_ubysBase),
      headers: _headers(),
    );
    _updateCookies(response);

    if (response.body.contains('SURVEY LAYOUT')) {
      final idMatch =
          RegExp(r'SurveyParticipantId=(\d+)').firstMatch(response.body);
      if (idMatch == null) return;

      final redirectUrl = Uri.encodeComponent(
        'https://ubys.gibtu.edu.tr/Framework/Portal/Home/Index',
      );
      final skipResponse = await http.get(
        Uri.parse(
          '$_ubysBase/PortalSurveyManagement/RememberLaterThisSurvey'
          '?SurveyParticipantId=${idMatch.group(1)}'
          '&RedirectPageUrl=$redirectUrl',
        ),
        headers: _headers(),
      );
      _updateCookies(skipResponse);
    }
  }

  /// Calender sayfasından StudentInfo Base64 data'yı parse eder
  static Map<String, dynamic> _parseStudentInfo(String html) {
    final match = RegExp(
      r'StudentInfo\s*=\s*JSON\.parse\(Base64\.decode\("([^"]+)"',
    ).firstMatch(html);
    if (match == null) {
      throw Exception('Öğrenci bilgisi bulunamadı');
    }
    try {
      final decoded = utf8.decode(base64Decode(match.group(1)!));
      return jsonDecode(decoded) as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Öğrenci bilgisi çözülemedi: $e');
    }
  }

  /// Calender sayfasından dönem ve öğrenci ID'lerini al
  static Future<_UbysSession> _getSessionInfo() async {
    final response = await http.get(
      Uri.parse('$_ubysBase/AIS/Student/Calender/Index'),
      headers: _headers(),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Ders programı sayfası açılamadı');
    }

    final info = _parseStudentInfo(response.body);

    final programs = (info['Programs'] as List?) ?? [];
    if (programs.isEmpty) {
      throw Exception('Öğrencinin kayıtlı programı bulunamadı');
    }

    final program = programs[0] as Map<String, dynamic>;
    final studentId = program['StudentId'] as int?;
    final recordYear = program['RecordYear'] as int?;
    final recordSemester = program['RecordSemester'] as int?;

    if (studentId == null) {
      throw Exception('Öğrenci ID bulunamadı');
    }

    return _UbysSession(
      studentId: studentId,
      recordYear: recordYear ?? 2024,
      recordSemester: recordSemester ?? 10400,
    );
  }

  /// Takvim API'sinden ders programı verilerini çeker
  static Future<List<_UbysEvent>> _fetchWeeklySchedule({
    required int studentId,
  }) async {
    final now = DateTime.now();
    final isSpring = now.month >= 2 && now.month <= 8;
    final semesterId = isSpring ? 10401 : 10400;
    final year = isSpring ? now.year - 1 : now.year;

    final payload = jsonEncode({
      'co': {
        'InstructorId': null,
        'SemesterId': semesterId,
        'StudentId': studentId,
        'WeeklyScheduleType': 1,
        'WorkcenterId': null,
        'Year': year,
        'GetExamPlans': true,
        'IsAnnual': false,
      },
      'reportViewType': 0,
      'isPartial': true,
    });

    final response = await http
        .post(
          Uri.parse('$_ubysBase/AIS/Student/Home/GetWeeklySchedule'),
          headers: _jsonHeaders(),
          body: payload,
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception('Ders programı alınamadı: HTTP ${response.statusCode}');
    }

    final match = RegExp(
      r'_weeklySchedulle\s*=\s*JSON\.parse\(Base64\.decode\("([^"]+)"',
    ).firstMatch(response.body);

    if (match == null) {
      throw Exception('Ders programı verisi bulunamadı');
    }

    try {
      final decoded = utf8.decode(base64Decode(match.group(1)!));
      final data = jsonDecode(decoded) as List;

      if (data.isEmpty) return [];

      final scheduleData = data[0] as Map<String, dynamic>;
      final allEvents = (scheduleData['Events'] as List?) ?? [];

      // Deduplicate: aynı ders + gün + saat kombinasyonunu tek say
      final seen = <String>{};
      final deduped = <Map<String, dynamic>>[];
      for (final ev in allEvents.cast<Map<String, dynamic>>()) {
        final key =
            '${ev['CourseName']}|${ev['DayOfWeek']}|${ev['StartHour']}|${ev['StartMinute']}|${ev['FinishHour']}|${ev['FinishMinute']}';
        if (seen.add(key)) {
          deduped.add(ev);
        }
      }

      return deduped
          .map((e) => _UbysEvent.fromJson(e))
          .toList();
    } catch (e) {
      throw Exception('Ders programı çözülemedi: $e');
    }
  }

  /// UBYS'den ders programını çeker ve Supabase'e kaydeder
  static Future<List<ScrapedScheduleItem>> fetchAndSaveSchedule({
    required String username,
    required String password,
  }) async {
    _cookieString = '';

    try {
      // 1. Giriş yap
      await _login(username: username, password: password);

      // 2. Anket varsa geç
      await _skipSurveyIfPresent();

      // 3. Öğrenci bilgilerini al (StudentId, Semester)
      final session = await _getSessionInfo();

      // 4. Haftalık ders programını çek
      final events = await _fetchWeeklySchedule(
        studentId: session.studentId,
      );

      if (events.isEmpty) {
        throw Exception(
          'Ders programı bulunamadı.\n'
          'Bu döneme ait kayıtlı dersiniz olmayabilir veya '
          'dersleriniz henüz sisteme işlenmemiş olabilir.\n'
          'UBYS üzerinden kontrol edebilirsiniz.',
        );
      }

      // 5. Event'leri ScheduleItem'a dönüştür
      final items = <ScrapedScheduleItem>[];
      int colorIndex = 0;

      for (final event in events) {
        final time = '${event.startHour.toString().padLeft(2, '0')}:${event.startMinute.toString().padLeft(2, '0')}'
            ' - ${event.finishHour.toString().padLeft(2, '0')}:${event.finishMinute.toString().padLeft(2, '0')}';
        final shortDay = _shortDayNames[event.dayOfWeek];
        final dayLabel = _dayNames[event.dayOfWeek];
        final color = _scheduleColors[colorIndex % _scheduleColors.length];

        items.add(ScrapedScheduleItem(
          courseName: event.courseName,
          dayLabel: dayLabel,
          shortDay: shortDay,
          timeLabel: '$shortDay $time',
          time: time,
          location: event.description.isNotEmpty ? event.description : '-',
          instructor: event.instructorName,
          color: color,
          credit: event.credit.toString(),
          ects: (event.practiseCredit + event.theoricalCredit).toString(),
          examSummary: '-',
          letter: '-',
          startsAt: event.scheduleDate,
        ));

        colorIndex++;
      }

      // 6. Supabase'e kaydet (önce mevcutları temizle)
      await _saveToSupabase(items);

      return items;
    } catch (e) {
      _cookieString = '';
      rethrow;
    }
  }

  /// Çekilen programı Supabase'e kaydeder
  static Future<void> _saveToSupabase(
    List<ScrapedScheduleItem> items,
  ) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) throw Exception('Kullanıcı girişi yapılmamış');

    final client = SupabaseService.client;

    // Önce mevcut schedule_items'ları temizle
    await client
        .from('schedule_items')
        .delete()
        .eq('profile_id', userId);

    // Son bir dedup daha: aynı ders + gün + saat olanı atla
    final seen = <String>{};
    final uniqueItems = <ScrapedScheduleItem>[];
    for (final item in items) {
      final key = '${item.courseName}|${item.timeLabel}';
      if (seen.add(key)) {
        uniqueItems.add(item);
      }
    }

    for (final item in uniqueItems) {
      String courseId;
      final existingCourse = await client
          .from('courses')
          .select('id')
          .eq('title', item.courseName)
          .maybeSingle();

      if (existingCourse != null) {
        courseId = existingCourse['id'] as String;
      } else {
        final courseResult = await client
            .from('courses')
            .insert({
              'title': item.courseName,
              'instructor': item.instructor,
              'credit': item.credit,
              'ects': item.ects,
            })
            .select('id')
            .single();
        courseId = courseResult['id'] as String;
      }

      await client.from('schedule_items').insert({
        'profile_id': userId,
        'course_id': courseId,
        'time_label': item.timeLabel,
        'day_label': item.dayLabel,
        'location': item.location,
        'color': item.color,
        'badge': 'Haftalık',
        'exam_summary': item.examSummary,
        'letter': item.letter,
        'starts_at': item.startsAt?.toIso8601String(),
      });
    }
  }
}

/// UBYS oturum bilgileri
class _UbysSession {
  final int studentId;
  final int recordYear;
  final int recordSemester;

  const _UbysSession({
    required this.studentId,
    required this.recordYear,
    required this.recordSemester,
  });
}

/// GetWeeklySchedule API'den gelen ders event'i
class _UbysEvent {
  final String courseName;
  final String instructorName;
  final int dayOfWeek;
  final int startHour;
  final int startMinute;
  final int finishHour;
  final int finishMinute;
  final String description;
  final double theoricalCredit;
  final double practiseCredit;
  final DateTime? scheduleDate;

  const _UbysEvent({
    required this.courseName,
    required this.instructorName,
    required this.dayOfWeek,
    required this.startHour,
    required this.startMinute,
    required this.finishHour,
    required this.finishMinute,
    required this.description,
    required this.theoricalCredit,
    required this.practiseCredit,
    this.scheduleDate,
  });

  double get credit => theoricalCredit + practiseCredit;

  factory _UbysEvent.fromJson(Map<String, dynamic> json) {
    DateTime? date;
    if (json['ScheduleDate'] is String) {
      date = DateTime.tryParse(json['ScheduleDate'] as String);
    }

    return _UbysEvent(
      courseName: (json['CourseName'] as String?) ?? 'Ders',
      instructorName: (json['InstructorName'] as String?) ?? '-',
      dayOfWeek: (json['DayOfWeek'] as int?) ?? 1,
      startHour: (json['StartHour'] as int?) ?? 9,
      startMinute: (json['StartMinute'] as int?) ?? 0,
      finishHour: (json['FinishHour'] as int?) ?? 10,
      finishMinute: (json['FinishMinute'] as int?) ?? 0,
      description: (json['Description'] as String?) ?? '',
      theoricalCredit: (json['TheoricalCredit'] as num?)?.toDouble() ?? 0.0,
      practiseCredit: (json['PractiseCredit'] as num?)?.toDouble() ?? 0.0,
      scheduleDate: date,
    );
  }
}

/// UBYS'den çekilen ders programı öğesi
class ScrapedScheduleItem {
  final String courseName;
  final String dayLabel;
  final String shortDay;
  final String timeLabel;
  final String time;
  final String location;
  final String instructor;
  final String color;
  final String credit;
  final String ects;
  final String examSummary;
  final String letter;
  final DateTime? startsAt;

  const ScrapedScheduleItem({
    required this.courseName,
    required this.dayLabel,
    required this.shortDay,
    required this.timeLabel,
    required this.time,
    required this.location,
    required this.instructor,
    required this.color,
    required this.credit,
    required this.ects,
    required this.examSummary,
    required this.letter,
    this.startsAt,
  });
}
