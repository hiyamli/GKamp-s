import 'dart:convert';

import 'package:http/http.dart' as http;

import '../supabase/supabase_service.dart';

/// Bölüm web sitesinden duyuruları çeken ve Supabase'e kaydeden servis
class UbysAnnouncementScraperService {
  static const String _uniBase = 'https://www.gibtu.edu.tr';
  static const String _departmentId = '18';

  /// Bölüm sitesindeki son 5 duyuruyu çekip Supabase'e kaydeder
  static Future<int> syncAnnouncements() async {
    try {
      final announcements = await _fetchAnnouncements();
      if (announcements.isEmpty) return 0;

      await _saveToSupabase(announcements);
      return announcements.length;
    } catch (e) {
      rethrow;
    }
  }

  /// Bölüm duyuru sayfasını parse eder
  static Future<List<_ScrapedAnnouncement>> _fetchAnnouncements() async {
    final response = await http
        .get(
          Uri.parse('$_uniBase/BirimDuyuru.aspx?id=$_departmentId'),
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Duyuru sayfası yüklenemedi: ${response.statusCode}');
    }

    final html = _decodeAndFix(response.bodyBytes);
    final results = <_ScrapedAnnouncement>[];

    // Tablo satırlarını bul - <tr> içinde <td> bulunanlar
    final rows = RegExp(r'<tr[^>]*>.*?</tr>', dotAll: true).allMatches(html);
    for (final rowMatch in rows) {
      final rowHtml = rowMatch.group(0)!;

      // Header satırını atla (Başlık/Yayın Tarihi)
      if (rowHtml.contains('Başlık') || rowHtml.contains('Yayın Tarihi')) continue;

      // Her satırda 2 hücre olmalı
      final cells = RegExp(r'<td[^>]*>(.*?)</td>', dotAll: true)
          .allMatches(rowHtml)
          .toList();
      if (cells.length != 2) continue;

      // İlk hücre: başlık + link
      final cell0 = cells[0].group(1)!;
      final linkMatch =
          RegExp(r'href="([^"]+)"').firstMatch(cell0);
      if (linkMatch == null) continue;

      // Tüm HTML etiketlerini temizle, sadece metni al
      final title = _fixTurkishChars(
          cell0.replaceAll(RegExp(r'<[^>]+>'), ' ').trim());
      final href = linkMatch.group(1)!;
      if (title.isEmpty) continue;

      // İkinci hücre: tarih
      final dateStr = _fixTurkishChars(
          cells[1].group(1)!.replaceAll(RegExp(r'<[^>]+>'), '').trim());

      // icid'yi çıkar
      final icidMatch = RegExp(r'icid=(\d+)').firstMatch(href);
      final icid = icidMatch?.group(1);

      // Detay sayfasından açıklamayı çek
      String description = '';
      if (icid != null) {
        try {
          description = await _fetchDetailDescription(int.parse(icid));
        } catch (_) {}
      }

      results.add(_ScrapedAnnouncement(
        title: title,
        description: description,
        dateStr: dateStr,
        publishedAt: _parseDate(dateStr),
        pdfUrl: _findPdfUrl(description),
      ));
    }

    return results;
  }

  /// Açıklama metninde PDF bağlantısı varsa döndürür
  static String _findPdfUrl(String description) {
    final match = RegExp(r'https?://[^\s"\x27<>]+\.pdf').firstMatch(description);
    return match?.group(0) ?? '';
  }

  /// Detay sayfasından açıklamayı regex ile çeker
  static Future<String> _fetchDetailDescription(int icid) async {
    final response = await http
        .get(
          Uri.parse(
            '$_uniBase/BirimIcerik.aspx?id=$_departmentId&icid=$icid',
          ),
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          },
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) return '';

    final html = _decodeAndFix(response.bodyBytes);

    // PDF bağlantılarını bul
    final pdfUrls = RegExp(r'https?://[^\s"<>]+\.pdf')
        .allMatches(html)
        .map((m) => m.group(0))
        .where((u) => u != null)
        .cast<String>()
        .map((u) => '\nPDF: $u')
        .join('\n');

    // "Okunma :" sonrasındaki metni al
    final okunmaIdx = html.indexOf('Okunma');
    if (okunmaIdx == -1) return pdfUrls;

    final afterOkunma = html.substring(okunmaIdx + 6);
    final numEnd = RegExp(r'\d+\s*[<]').firstMatch(afterOkunma);
    final descStart = numEnd != null ? numEnd.end : 0;

    final after = afterOkunma.substring(descStart);
    final endIdx = after.indexOf('Anasayfa');
    final descText = endIdx > 0 ? after.substring(0, endIdx) : after;

    final clean = descText
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final result = clean.length > 10 ? clean : '';
    return result.isNotEmpty ? '$result\n$pdfUrls' : pdfUrls;
  }

  /// ISO-8859-9 bytes'ı decode edip Türkçe karakterleri düzeltir
  static String _decodeAndFix(List<int> bytes) {
    return _fixTurkishChars(latin1.decode(bytes));
  }

  /// Tarih string'ini (GG.AA.YYYY) DateTime'a çevirir
  static DateTime? _parseDate(String dateStr) {
    final match = RegExp(r'(\d{2})\.(\d{2})\.(\d{4})').firstMatch(dateStr);
    if (match == null) return null;
    return DateTime(
      int.parse(match.group(3)!),
      int.parse(match.group(2)!),
      int.parse(match.group(1)!),
    );
  }

  /// Bozuk Türkçe karakterleri düzeltir (Latin1 decode sonrası)
  static String _fixTurkishChars(String text) {
    return text
        .replaceAll('Ý', 'İ')
        .replaceAll('ý', 'ı')
        .replaceAll('Þ', 'Ş')
        .replaceAll('þ', 'ş')
        .replaceAll('Ð', 'Ğ')
        .replaceAll('ð', 'ğ');
  }

  /// Duyuruları Supabase'e kaydeder (dedup: başlığa göre)
  static Future<void> _saveToSupabase(
    List<_ScrapedAnnouncement> items,
  ) async {
    try {
      final client = SupabaseService.client;

      // Önce tüm bölüm duyurularını temizle
      await client.from('announcements').delete().eq('scope', 'bolum');

      // Dedup: aynı başlıktan bir tane kaydet
      final seen = <String>{};
      for (final item in items) {
        if (!seen.add(item.title)) continue;

        await client.from('announcements').insert({
          'title': item.title,
          'description': item.description.isNotEmpty
              ? item.description
              : 'Detaylar için duyuru sayfasını ziyaret edin.',
          'scope': 'bolum',
          'is_new': true,
          'published_at': item.publishedAt?.toIso8601String(),
        });
      }

      print('Saved ${seen.length} announcements to Supabase');
    } catch (e) {
      print('Save to Supabase failed: $e');
      rethrow;
    }
  }
}

/// Bölüm sayfasından çekilen duyuru
class _ScrapedAnnouncement {
  final String title;
  final String description;
  final String dateStr;
  final DateTime? publishedAt;
  final String pdfUrl;

  const _ScrapedAnnouncement({
    required this.title,
    required this.description,
    required this.dateStr,
    this.publishedAt,
    this.pdfUrl = '',
  });
}
