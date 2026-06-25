import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// PDF sınav takvimi verilerini çıkarıp kaydeden servis
class PdfExamParserService {
  static const String _functionUrl =
      'https://azvutysfphdxscrrizvp.supabase.co/functions/v1/extract-pdf-text';

  /// Belirtilen PDF'den sınav takvimi verilerini çıkarır
  static Future<List<_ParsedExam>> parseExamPdf(String pdfUrl) async {
    final response = await http
        .post(
          Uri.parse(_functionUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'pdfUrl': pdfUrl,
            'type': 'exam_schedule',
          }),
        )
        .timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) {
      throw Exception('PDF parse edilemedi: ${response.statusCode}');
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;

    if (json['error'] != null && (json['error'] as String).isNotEmpty) {
      throw Exception('PDF hatası: ${json['error']}');
    }

    final text = json['text'] as String? ?? '';
    if (text.isEmpty) return [];

    return _parseText(text);
  }

  /// Sınav takvimi metnini parse eder
  static List<_ParsedExam> _parseText(String text) {
    final exams = <_ParsedExam>[];
    final lines = text.split('\n').map((l) => l.trim()).toList();

    // Tarih satırlarını tespit et
    final dateRegex = RegExp(r'(\d{2})\.(\d{2})\.(\d{4})\s*(\w+)');
    final courseRegex = RegExp(
      r'(BMB\d{3}|BMS\d{3}|OSD\d{3}|OZD\d{3})(?:[/]?[B]?[\d]*)?\s+(.+?)(?:\s*\[(\d+)\])?',
    );

    String? currentDate;

    for (final line in lines) {
      if (line.isEmpty) continue;

      // Tarih satırı kontrolü
      final dateMatch = dateRegex.firstMatch(line);
      if (dateMatch != null) {
        currentDate =
            '${dateMatch.group(1)}.${dateMatch.group(2)}.${dateMatch.group(3)}';
        continue;
      }

      // Saat veya yönlendirme satırlarını atla
      if (RegExp(r'^\d{2}:\d{2}').hasMatch(line) ||
          line.contains('ÖĞLE') ||
          line.contains('HAFTA') ||
          line.startsWith('(') ||
          line.contains('ÖĞRETİM') ||
          line.contains('Dersin') ||
          line.contains('Sınav') ||
          line.contains('Rektörlük') ||
          line.length < 5) continue;

      // Ders kodu içeren satırları bul
      final courseMatch = courseRegex.firstMatch(line);
      if (courseMatch != null && currentDate != null) {
        final code = courseMatch.group(1)!;
        var name = courseMatch.group(2)?.trim() ?? '';
        // Temizlik
        name = name.replaceAll(RegExp(r'\s*\[.*?\]'), '').trim();
        name = name.replaceAll(RegExp(r'\s*\(.*?\)'), '').trim();
        name = name.replaceAll(RegExp(r'\s+'), ' ');

        // Saati bul (bir önceki saat satırından)
        final timeLine = _findPreviousTimeLine(lines, lines.indexOf(line));
        // Konumu bul (sonraki satırda olabilir)
        final location = _findLocation(lines, lines.indexOf(line));

        exams.add(_ParsedExam(
          courseCode: code,
          courseName: name,
          dateStr: currentDate,
          time: timeLine,
          location: location,
          examType: 'Final',
        ));
      }
    }

    return exams;
  }

  /// Bir önceki saat satırını bulur
  static String _findPreviousTimeLine(List<String> lines, int index) {
    for (var i = index - 1; i >= 0 && i > index - 10; i--) {
      final match = RegExp(r'(\d{2}:\d{2})').firstMatch(lines[i]);
      if (match != null) return match.group(1)!;
    }
    return '';
  }

  /// Ders satırından sonra gelen konum satırını bulur
  static String _findLocation(List<String> lines, int index) {
    if (index + 1 < lines.length) {
      final next = lines[index + 1];
      // Konum satırı: sadece sayı ve kısa çizgi içeren
      if (RegExp(r'^[\d\s\-–,()/Z]+$').hasMatch(next) && next.length < 50) {
        return next;
      }
    }
    return '';
  }

  /// Çıkarılan sınavları Supabase'e kaydeder
  static Future<void> saveExamsToDatabase(
    List<_ParsedExam> exams,
  ) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    // Kullanıcının kayıtlı derslerini al
    final registeredCourses = <String>{};
    final scheduleRows = await client
        .from('schedule_items')
        .select('course_id, courses(title)')
        .eq('profile_id', userId);

    for (final row in scheduleRows) {
      final course = row['courses'] as Map?;
      if (course != null && course['title'] is String) {
        registeredCourses.add((course['title'] as String).toLowerCase());
      }
    }

    // Önceki sınav etkinliklerini temizle
    await client.from('calendar_events').delete().eq('event_type', 'exam');

    for (final exam in exams) {
      // Kullanıcının derslerinden biriyle eşleşiyor mu?
      final matches = registeredCourses.any((rc) =>
          exam.courseName.toLowerCase().contains(rc) ||
          rc.contains(exam.courseName.toLowerCase().split(' ').first));

      if (!matches) continue;

      try {
        final parts = exam.dateStr.split('.');
        final date =
            DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
        final timeParts = exam.time.split(':');
        final examDateTime = DateTime(
          date.year, date.month, date.day,
          int.tryParse(timeParts[0]) ?? 0,
          int.tryParse(timeParts[1]) ?? 0,
        );

        await client.from('calendar_events').insert({
          'title': '${exam.examType}: ${exam.courseName}',
          'range_label':
              '${exam.dateStr} ${exam.time} - ${exam.location}',
          'color': '#ED7568',
          'event_type': 'exam',
          'starts_at': examDateTime.toIso8601String(),
        });
      } catch (_) {}
    }
  }
}

/// Parse edilmiş sınav bilgisi
class _ParsedExam {
  final String courseCode;
  final String courseName;
  final String dateStr;
  final String time;
  final String location;
  final String examType;

  const _ParsedExam({
    required this.courseCode,
    required this.courseName,
    required this.dateStr,
    required this.time,
    this.location = '',
    this.examType = 'Sınav',
  });
}
