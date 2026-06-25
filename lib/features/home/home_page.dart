import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/data/repository_provider.dart';
import '../../core/models/mock_models.dart';
import '../../core/services/cafeteria_scraper_service.dart';
import '../../theme/colors.dart';
import '../../widgets/announcement_card.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/hero_card.dart';
import '../../widgets/schedule_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/tag_badge.dart';
import '../assignments/assignment_detail_page.dart';
import '../announcements/announcement_detail_page.dart';
import '../cafeteria/cafeteria_menu_page.dart';
import '../schedule/schedule_detail_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? _todayMenu;
  bool _isLoadingMenu = true;

  static const _weekdayToShort = {
    DateTime.monday: 'Pzt',
    DateTime.tuesday: 'Sal',
    DateTime.wednesday: 'Car',
    DateTime.thursday: 'Per',
    DateTime.friday: 'Cum',
    DateTime.saturday: 'Cmt',
    DateTime.sunday: 'Paz',
  };

  String get _todayShort {
    final now = DateTime.now();
    // Hafta içi kontrolü: Pazartesi=1 ... Pazar=7
    if (now.weekday >= 1 && now.weekday <= 7) {
      return _weekdayToShort[now.weekday] ?? 'Pzt';
    }
    return 'Pzt';
  }

  List<ScheduleItem> get _todaySchedules {
    final short = _todayShort;
    return appRepository.schedules
        .where((s) => s.time.startsWith(short))
        .toList()
      ..sort((a, b) => a.time.compareTo(b.time));
  }

  int get _todayScheduleCount => _todaySchedules.length;

  @override
  void initState() {
    super.initState();
    _syncAndLoadMenu();
  }

  Future<void> _syncAndLoadMenu() async {
    try {
      // Arka planda menüleri güncelle (hata olsa bile devam et)
      CafeteriaScraperService.syncMenus().then((_) {
        print('Menüler güncellendi');
      }).catchError((e) {
        print('Menü senkronizasyonu hatası: $e');
      });

      // Bugünkü menüyü yükle
      print('HomePage: Bugünkü menü yükleniyor...');
      final menu = await CafeteriaScraperService.getTodayMenu();
      print('HomePage: Gelen menü: $menu');
      if (mounted) {
        setState(() {
          _todayMenu = menu;
          _isLoadingMenu = false;
        });
        print('HomePage: State güncellendi, menü: $_todayMenu');
      }
    } catch (e) {
      print('Menü yükleme hatası: $e');
      if (mounted) {
        setState(() {
          _isLoadingMenu = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(0, 24, 0, 120),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              HeroCard(
                compact: true,
                title: 'Günaydın, ${appRepository.student.name}',
                subtitle: '',
                badges: [
                  _HeroCardWhiteBadge(label: 'Bugun $_todayScheduleCount dersin var'),
                  const _HeroCardWhiteBadge(
                    label: '3 sinav yaklasiyor',
                    variant: TagBadgeVariant.accent,
                  ),
                ],
              ),
              const SizedBox(height: 28),
              const SectionHeader(
                title: 'Bugünkü Dersler',
                subtitle: 'Takvimine gore siradaki akademik akışın',
              ),
              const SizedBox(height: 16),
              ..._todaySchedules.take(3).map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: ScheduleCard(
                        item: item,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ScheduleDetailPage(item: item),
                          ),
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: 12),
              const SectionHeader(
                title: 'Günlük Yemekhane',
                subtitle: 'Bugunun sicak servis araligi ve menu listesi',
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () {
                  print('Merkez Yemekhane kartına tıklandı!');
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CafeteriaMenuPage(),
                    ),
                  );
                },
                behavior: HitTestBehavior.opaque,
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppColors.sunrise.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Icon(
                              CupertinoIcons.square_favorites_fill,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Merkez Yemekhane',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 16),
                    if (_isLoadingMenu)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16.0),
                          child: CupertinoActivityIndicator(),
                        ),
                      )
                    else if (_todayMenu != null)
                      ..._todayMenu!.split(',').map((meal) => meal.trim()).where((m) => m.isNotEmpty).map(
                            (menu) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '• $menu',
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ),
                          )
                    else
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          'Bugün için menü bilgisi bulunamadı',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: AppColors.muted,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'Yaklaşan Ödevler',
                subtitle: 'Oncelikli teslimler ve kalan gunler',
              ),
              const SizedBox(height: 16),
              ...appRepository.assignments
                  .take(3)
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: GlassCard(
                        child: InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AssignmentDetailPage(item: item),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: item.isOverdue
                                      ? AppColors.coral.withValues(alpha: 0.16)
                                      : AppColors.teal.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(
                                  item.isCompleted
                                      ? Icons.check_rounded
                                      : Icons.upload_file_rounded,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.deadline,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              TagBadge(
                                label: item.timeLeft,
                                variant: item.isOverdue
                                    ? TagBadgeVariant.warning
                                    : TagBadgeVariant.success,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'Son Duyurular',
                subtitle: 'Üniversite, fakülte ve ders kaynakli güncellemeler',
              ),
              const SizedBox(height: 16),
              ...appRepository.announcements
                  .take(3)
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AnnouncementCard(
                        item: item,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AnnouncementDetailPage(item: item),
                          ),
                        ),
                      ),
                    ),
                  ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _HeroCardWhiteBadge extends StatelessWidget {
  const _HeroCardWhiteBadge({
    required this.label,
    this.variant = TagBadgeVariant.unread,
  });

  final String label;
  final TagBadgeVariant variant;

  @override
  Widget build(BuildContext context) {
    final bgColor = switch (variant) {
      TagBadgeVariant.accent => AppColors.teal.withValues(alpha: 0.16),
      TagBadgeVariant.unread => AppColors.sunrise.withValues(alpha: 0.18),
      TagBadgeVariant.warning => AppColors.coral.withValues(alpha: 0.16),
      TagBadgeVariant.success => const Color(0x1425B86F),
      TagBadgeVariant.neutral => const Color(0x14263B53),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
