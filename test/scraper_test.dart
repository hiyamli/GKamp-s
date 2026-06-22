import 'package:flutter_test/flutter_test.dart';
import 'package:kampusapp/core/services/cafeteria_scraper_service.dart';

void main() {
  test('Scraper menüleri çekebilmeli', () async {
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
    
    expect(menus.length, greaterThan(0));
  });
}
