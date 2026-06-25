import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/colors.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/tag_badge.dart';
import 'add_menu_page.dart';

/// Yemekhane menülerini tarihleriyle birlikte gösteren sayfa
class CafeteriaMenuPage extends StatefulWidget {
  const CafeteriaMenuPage({super.key});

  @override
  State<CafeteriaMenuPage> createState() => _CafeteriaMenuPageState();
}

class _CafeteriaMenuPageState extends State<CafeteriaMenuPage> {
  List<MenuItemDisplay> _menus = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadMenus();
  }

  Future<void> _loadMenus() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final supabase = Supabase.instance.client;

      // Tüm menüleri tarihe göre sıralı olarak getir
      final response = await supabase
          .from('menu_items')
          .select('menu_date, title')
          .order('menu_date', ascending: true);

      if (response.isEmpty) {
        setState(() {
          _menus = [];
          _isLoading = false;
        });
        return;
      }

      final menus = (response as List).map((item) {
        final menuDate = DateTime.parse(item['menu_date'] as String);
        final title = item['title'] as String;

        return MenuItemDisplay(
          menuDate: menuDate,
          meals: title.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        );
      }).toList();

      // Aynı tarihten yalnızca bir tane göster
      final seenDates = <DateTime>{};
      final uniqueMenus = <MenuItemDisplay>[];
      for (final menu in menus) {
        final dateOnly = DateTime(menu.menuDate.year, menu.menuDate.month, menu.menuDate.day);
        if (seenDates.add(dateOnly)) {
          uniqueMenus.add(menu);
        }
      }

      setState(() {
        _menus = uniqueMenus;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Menüler yüklenirken hata: $e';
        _isLoading = false;
      });
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final dateOnly = DateTime(date.year, date.month, date.day);

    if (dateOnly == today) {
      return 'Bugün';
    } else if (dateOnly == tomorrow) {
      return 'Yarın';
    } else {
      // Türkçe ay isimleri
      final months = [
        'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
        'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'
      ];

      // Türkçe gün isimleri
      final weekdays = [
        'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'
      ];

      final weekday = weekdays[date.weekday - 1];
      final day = date.day;
      final month = months[date.month - 1];
      final year = date.year;

      return '$day $month $year, $weekday';
    }
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
           date.month == now.month &&
           date.day == now.day;
  }

  bool _isPast(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateOnly = DateTime(date.year, date.month, date.day);
    return dateOnly.isBefore(today);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightTop,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Yemekhane Menüleri'),
        actions: [
          IconButton(
            icon: const Icon(CupertinoIcons.add),
            onPressed: () async {
              final result = await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AddMenuPage(),
                ),
              );

              // Eğer menü eklendiyse listeyi yenile
              if (result == true) {
                _loadMenus();
              }
            },
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.refresh),
            onPressed: _isLoading ? null : _loadMenus,
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CupertinoActivityIndicator(radius: 16),
              )
            : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            CupertinoIcons.exclamationmark_triangle,
                            size: 64,
                            color: AppColors.coral,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _errorMessage!,
                            style: Theme.of(context).textTheme.bodyLarge,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          CupertinoButton(
                            color: AppColors.sunrise,
                            onPressed: _loadMenus,
                            child: const Text('Tekrar Dene'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _menus.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                CupertinoIcons.tray,
                                size: 64,
                                color: AppColors.muted,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Henüz menü eklenmemiş',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      color: AppColors.muted,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Menüler otomatik olarak güncellenmektedir',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: AppColors.muted,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadMenus,
                        color: AppColors.sunrise,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                          itemCount: _menus.length,
                          itemBuilder: (context, index) {
                            final menu = _menus[index];
                            final isToday = _isToday(menu.menuDate);
                            final isPast = _isPast(menu.menuDate);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: GlassCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            _formatDate(menu.menuDate),
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                  color: isPast
                                                      ? AppColors.muted
                                                      : isToday
                                                          ? AppColors.sunrise
                                                          : AppColors.ink,
                                                  fontWeight: isToday
                                                      ? FontWeight.bold
                                                      : FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        if (isToday)
                                          const TagBadge(
                                            label: 'Bugün',
                                            variant: TagBadgeVariant.accent,
                                          ),
                                        if (isPast && !isToday)
                                          const TagBadge(
                                            label: 'Geçmiş',
                                            variant: TagBadgeVariant.neutral,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${menu.menuDate.day.toString().padLeft(2, '0')}.${menu.menuDate.month.toString().padLeft(2, '0')}.${menu.menuDate.year}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: AppColors.muted,
                                          ),
                                    ),
                                    const SizedBox(height: 16),
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: isPast
                                            ? AppColors.ink.withValues(alpha: 0.03)
                                            : isToday
                                                ? AppColors.sunrise.withValues(alpha: 0.08)
                                                : AppColors.teal.withValues(alpha: 0.06),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                CupertinoIcons.square_favorites_fill,
                                                size: 20,
                                                color: isPast
                                                    ? AppColors.muted
                                                    : isToday
                                                        ? AppColors.sunrise
                                                        : AppColors.teal,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Günün Menüsü',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelLarge
                                                    ?.copyWith(
                                                      color: isPast
                                                          ? AppColors.muted
                                                          : isToday
                                                              ? AppColors.sunrise
                                                              : AppColors.teal,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          ...menu.meals.map(
                                            (meal) => Padding(
                                              padding: const EdgeInsets.only(bottom: 8),
                                              child: Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '•  ',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodyLarge
                                                        ?.copyWith(
                                                          color: isPast
                                                              ? AppColors.muted
                                                              : AppColors.ink,
                                                        ),
                                                  ),
                                                  Expanded(
                                                    child: Text(
                                                      meal,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodyLarge
                                                          ?.copyWith(
                                                            color: isPast
                                                                ? AppColors.muted
                                                                : AppColors.ink,
                                                          ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isToday) ...[
                                      const SizedBox(height: 12),
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: AppColors.sunrise.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              CupertinoIcons.clock,
                                              size: 16,
                                              color: AppColors.sunrise,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Servis Saati: 11:30 - 14:00',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: AppColors.sunrise,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
      ),
    );
  }
}

/// Menü gösterim modeli
class MenuItemDisplay {
  final DateTime menuDate;
  final List<String> meals;

  MenuItemDisplay({
    required this.menuDate,
    required this.meals,
  });
}
