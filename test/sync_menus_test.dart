import 'package:flutter_test/flutter_test.dart';
import 'package:kampusapp/core/services/cafeteria_scraper_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('Menüleri senkronize et', () async {
    // Supabase'i başlat
    await Supabase.initialize(
      url: 'https://btzwgbavwwdltjngrcbq.supabase.co',
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJ0endnYmF2d3dkbHRqbmdyY2JxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3MzM5NDk0NTcsImV4cCI6MjA0OTUyNTQ1N30.hPiMTvxOEqXx3wXdrkE9LVCECaJ2TxZVv5y5eQI1RqE',
    );
    
    print('\n=== Menüler çekiliyor ===\n');
    final count = await CafeteriaScraperService.syncMenus();
    print('\n=== ✅ $count menü başarıyla kaydedildi ===\n');
    
    expect(count, greaterThan(0));
  });
}
