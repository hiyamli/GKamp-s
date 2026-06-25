import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Üniversite yemekhane menüsünü çeken ve Supabase'e kaydeden servis
class CafeteriaScraperService {
  static const String _cafeteriaUrl = 'https://www.gibtu.edu.tr/yemeklistesi';

  /// Yemekhane sitesinden günlük menüleri çeker
  static Future<List<MenuItemData>> fetchMenuFromWebsite() async {
    try {
      final response = await http.get(Uri.parse(_cafeteriaUrl));

      if (response.statusCode != 200) {
        throw Exception('Web sitesine erişilemedi: ${response.statusCode}');
      }

      // HTML'i parse et
      final document = html_parser.parse(response.body);
      final menuItems = <MenuItemData>[];

      // Menü kartlarını bul - class="card" olan div'ler
      final cards = document.querySelectorAll('div.card');

      print('Bulunan kart sayısı: ${cards.length}');

      for (var card in cards) {
        try {
          // Tarih başlığını al
          final titleElement = card.querySelector('.card-title');
          if (titleElement == null) continue;

          final dateText = titleElement.text.trim();
          print('Tarih bulundu: $dateText');

          // Tarih formatı: GG.AA.YYYY
          final dateMatch = RegExp(r'(\d{2})\.(\d{2})\.(\d{4})').firstMatch(dateText);
          if (dateMatch == null) continue;

          final day = int.parse(dateMatch.group(1)!);
          final month = int.parse(dateMatch.group(2)!);
          final year = int.parse(dateMatch.group(3)!);
          final menuDate = DateTime(year, month, day);

          // Yemekleri al - col s12 m12 l12 sınıfına sahip div'ler
          final mealElements = card.querySelectorAll('div.col.s12.m12.l12');
          final meals = <String>[];

          for (var mealElement in mealElements) {
            final mealText = mealElement.text.trim();
            // Boş olmayan ve çok kısa olmayan yemekleri ekle
            if (mealText.isNotEmpty && mealText.length > 2) {
              final cleanedMeal = _fixTurkishChars(mealText);
              meals.add(cleanedMeal);
              print('  Yemek: $cleanedMeal');
            }
          }

          if (meals.isNotEmpty) {
            menuItems.add(MenuItemData(
              menuDate: menuDate,
              title: meals.join(', '),
              meals: meals,
            ));
            print('Menü eklendi: $dateText - ${meals.length} yemek');
          }
        } catch (e) {
          print('Kart işlenirken hata: $e');
          continue;
        }
      }

      print('Toplam ${menuItems.length} menü çekildi');
      return menuItems;
    } catch (e) {
      print('Yemek listesi çekilirken hata: $e');
      rethrow;
    }
  }

  /// Bozuk Türkçe karakterleri düzelt
  static String _fixTurkishChars(String text) {
    return text
        .replaceAll('Ý', 'İ')
        .replaceAll('ý', 'ı')
        .replaceAll('Þ', 'Ş')
        .replaceAll('þ', 'ş')
        .replaceAll('Ð', 'Ğ')
        .replaceAll('ð', 'ğ')
        .replaceAll('Ü', 'Ü')
        .replaceAll('ü', 'ü')
        .replaceAll('Ö', 'Ö')
        .replaceAll('ö', 'ö')
        .replaceAll('Ç', 'Ç')
        .replaceAll('ç', 'ç');
  }

  /// Menüleri Supabase'e kaydeder
  static Future<void> saveMenusToSupabase(List<MenuItemData> menus) async {
    if (menus.isEmpty) return;

    final supabase = Supabase.instance.client;

    try {
      // Her menüyü Supabase'e kaydet
      for (var menu in menus) {
        final menuDateStr = menu.menuDate.toIso8601String().split('T')[0];

        // Önce aynı tarihli menüyü silmeyi dene (RLS izin vermezse sorun değil)
        try {
          await supabase
              .from('menu_items')
              .delete()
              .eq('menu_date', menuDateStr);
        } catch (_) {}

        // Sonra yeni menüyü ekle
        final data = {
          'menu_date': menuDateStr,
          'title': menu.title,
        };

        await supabase.from('menu_items').insert(data);
      }

      print('${menus.length} menü başarıyla kaydedildi');
    } catch (e) {
      print('Menüler kaydedilirken hata: $e');
      rethrow;
    }
  }

  /// Menüleri çek ve Supabase'e kaydet (tek çağrı)
  static Future<int> syncMenus() async {
    try {
      final menus = await fetchMenuFromWebsite();
      await saveMenusToSupabase(menus);
      return menus.length;
    } catch (e) {
      print('Menü senkronizasyonu başarısız: $e');
      rethrow;
    }
  }

  /// Bugünkü menüyü getirir
  static Future<String?> getTodayMenu() async {
    try {
      final supabase = Supabase.instance.client;
      final today = DateTime.now();
      final todayStr = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

      print('Bugünkü tarih: $todayStr');

      final response = await supabase
          .from('menu_items')
          .select('title')
          .eq('menu_date', todayStr);

      print('Menü sorgusu yanıtı: $response');

      if (response != null && response is List && response.isNotEmpty) {
        final titles = response
            .map((r) => r['title'] as String?)
            .whereType<String>()
            .toSet() // Benzersiz menüler
            .toList();
        print('Bulunan menü: $titles');
        return titles.join(', ');
      }
      print('Menü bulunamadı');
      return null;
    } catch (e) {
      print('Bugünkü menü alınırken hata: $e');
      return null;
    }
  }
}

/// Yemek menüsü veri modeli
class MenuItemData {
  final DateTime menuDate;
  final String title;
  final List<String> meals;

  MenuItemData({
    required this.menuDate,
    required this.title,
    required this.meals,
  });

  Map<String, dynamic> toJson() => {
        'menu_date': menuDate.toIso8601String(),
        'title': title,
        'meals': meals,
      };
}
