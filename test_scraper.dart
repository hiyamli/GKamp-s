import 'package:http/http.dart' as http;
import 'lib/core/services/cafeteria_scraper_service.dart';

void main() async {
  print('Menüler çekiliyor...');
  try {
    final menus = await CafeteriaScraperService.fetchMenuFromWebsite();
    print('\n=== SONUÇ ===');
    print('Toplam ${menus.length} menü çekildi\n');
    
    for (var menu in menus) {
      print('📅 ${menu.menuDate.day}.${menu.menuDate.month}.${menu.menuDate.year}');
      for (var meal in menu.meals) {
        print('  🍽️  $meal');
      }
      print('');
    }
  } catch (e) {
    print('HATA: $e');
  }
}
