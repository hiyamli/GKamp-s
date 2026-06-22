import 'package:flutter_test/flutter_test.dart';
import 'package:kampusapp/core/services/cafeteria_scraper_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://btzwgbavwwdltjngrcbq.supabase.co',
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJ0endnYmF2d3dkbHRqbmdyY2JxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3MzM5NDk0NTcsImV4cCI6MjA0OTUyNTQ1N30.hPiMTvxOEqXx3wXdrkE9LVCECaJ2TxZVv5y5eQI1RqE',
    );
  });

  test('Bugünkü menüyü getir', () async {
    final menu = await CafeteriaScraperService.getTodayMenu();
    print('\n=== BUGÜNKÜ MENÜ ===');
    print('Sonuç: $menu');
    
    if (menu != null) {
      print('\n✅ Menü bulundu:');
      final meals = menu.split(',').map((e) => e.trim()).toList();
      for (var meal in meals) {
        print('  • $meal');
      }
    } else {
      print('\n❌ Menü bulunamadı');
    }
  });
}
