import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/services/cafeteria_scraper_service.dart';
import '../../theme/colors.dart';
import '../../widgets/glass_card.dart';

/// Yemekhane menülerini senkronize etmek için admin sayfası
class CafeteriaSyncPage extends StatefulWidget {
  const CafeteriaSyncPage({super.key});

  @override
  State<CafeteriaSyncPage> createState() => _CafeteriaSyncPageState();
}

class _CafeteriaSyncPageState extends State<CafeteriaSyncPage> {
  bool _isLoading = false;
  String _statusMessage = 'Hazır';
  List<MenuItemData> _fetchedMenus = [];

  Future<void> _syncMenus() async {
    setState(() {
      _isLoading = true;
      _statusMessage = 'Menüler çekiliyor...';
      _fetchedMenus.clear();
    });

    try {
      // Web sitesinden menüleri çek
      final menus = await CafeteriaScraperService.fetchMenuFromWebsite();

      setState(() {
        _fetchedMenus = menus;
        _statusMessage = '${menus.length} menü bulundu. Supabase\'e kaydediliyor...';
      });

      // Supabase'e kaydet
      await CafeteriaScraperService.saveMenusToSupabase(menus);

      setState(() {
        _statusMessage = 'Başarılı! ${menus.length} menü kaydedildi.';
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Hata: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightTop,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Yemekhane Menü Senkronizasyonu'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassCard(
                child: Column(
                  children: [
                    Icon(
                      CupertinoIcons.square_favorites_fill,
                      size: 64,
                      color: AppColors.sunrise,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Yemek Listesi Güncellemesi',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'GIBTU üniversite sitesinden günlük yemek menülerini çeker ve veritabanına kaydeder.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppColors.ink.withValues(alpha: 0.6),
                          ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      _statusMessage,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: _statusMessage.startsWith('Hata')
                                ? AppColors.coral
                                : _statusMessage.startsWith('Başarılı')
                                    ? AppColors.teal
                                    : AppColors.ink,
                            fontWeight: FontWeight.w500,
                          ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        color: AppColors.sunrise,
                        onPressed: _isLoading ? null : _syncMenus,
                        child: _isLoading
                            ? const CupertinoActivityIndicator(
                                color: Colors.white,
                              )
                            : const Text('Menüleri Güncelle'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_fetchedMenus.isNotEmpty)
                Expanded(
                  child: GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Çekilen Menüler',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: ListView.separated(
                            itemCount: _fetchedMenus.length,
                            separatorBuilder: (_, __) => const Divider(height: 16),
                            itemBuilder: (context, index) {
                              final menu = _fetchedMenus[index];
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${menu.menuDate.day}.${menu.menuDate.month}.${menu.menuDate.year}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          color: AppColors.sunrise,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  ...menu.meals.map(
                                    (meal) => Padding(
                                      padding: const EdgeInsets.only(left: 8, top: 2),
                                      child: Text(
                                        '• $meal',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
