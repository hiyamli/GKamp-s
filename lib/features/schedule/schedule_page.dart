import 'package:flutter/material.dart';

import '../../core/data/repository_provider.dart';
import '../../core/services/ubys_schedule_scraper_service.dart';
import '../../core/supabase/supabase_service.dart';
import '../../widgets/app_filter_chip.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/hero_card.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/schedule_card.dart';
import '../../widgets/tag_badge.dart';
import 'academic_calendar_page.dart';
import 'exam_dates_page.dart';
import 'schedule_detail_page.dart';

class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key});

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  String selectedDay = 'Pzt';
  bool _isScraping = false;
  String? _scrapeError;

  @override
  Widget build(BuildContext context) {
    final visibleSchedules = appRepository.schedules
        .where((s) => s.time.startsWith(selectedDay))
        .toList();
    visibleSchedules.sort((a, b) => a.time.compareTo(b.time));

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 120),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Text(
                'Program',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              const _HeaderBadgeRow(
                badges: [
                  HeroCardBadge(label: '8 oturum'),
                  HeroCardBadge(
                    label: '1 sınav',
                    variant: TagBadgeVariant.accent,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: GlassCard(
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AcademicCalendarPage(),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Akademik',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassCard(
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ExamDatesPage(),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sınavlar',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_scrapeError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GlassCard(
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline,
                            color: Colors.redAccent, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _scrapeError!,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: Colors.redAccent),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => setState(() => _scrapeError = null),
                          child: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                  ),
                ),
              PrimaryButton(
                label: _isScraping
                    ? 'Getiriliyor...'
                    : 'UBYS\'den Ders Programını Getir',
                icon: _isScraping ? null : Icons.download_rounded,
                onTap: _isScraping ? null : _showPasswordDialog,
              ),
              const SizedBox(height: 18),
              Row(
                children: ['Pzt', 'Sal', 'Car', 'Per', 'Cum']
                    .map(
                      (day) => Expanded(
                        child: Padding(
                          padding:
                              EdgeInsets.only(right: day == 'Cum' ? 0 : 8),
                          child: AppFilterChip(
                            label: day,
                            selected: selectedDay == day,
                            onTap: () => setState(() => selectedDay = day),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 18),
              ...visibleSchedules.map(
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
              if (visibleSchedules.isEmpty)
                GlassCard(
                  child: Text(
                    'Secili gunde planlanmis ders bulunmuyor.',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
            ]),
          ),
        ),
      ],
    );
  }

  Future<void> _showPasswordDialog() async {
    final passwordController = TextEditingController();
    final studentNumber = appRepository.student.number;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('UBYS Giriş'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'UBYS\'den ders programını çekmek için şifrenizi girin.',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Öğrenci No: $studentNumber',
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: Theme.of(ctx).colorScheme.primary,
                  ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'UBYS Şifresi',
                prefixIcon: Icon(Icons.lock_outline, size: 20),
              ),
              onSubmitted: (_) => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Getir'),
          ),
        ],
      ),
    );

    final password = passwordController.text;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      passwordController.dispose();
    });

    if (result == true && password.isNotEmpty) {
      await _startScraping(password);
    }
  }

  Future<void> _startScraping(String password) async {
    setState(() {
      _isScraping = true;
      _scrapeError = null;
    });

    try {
      final items = await UbysScheduleScraperService.fetchAndSaveSchedule(
        username: appRepository.student.number,
        password: password,
      );

      await SupabaseService.ensureScheduleDataLoaded(force: true);

      if (mounted) {
        setState(() {
          _isScraping = false;
          _scrapeError = null;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${items.length} ders başarıyla getirildi!'),
            backgroundColor: Colors.green.shade700,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isScraping = false;
          _scrapeError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }
}

class _HeaderBadgeRow extends StatelessWidget {
  const _HeaderBadgeRow({required this.badges});

  final List<Widget> badges;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8, children: badges);
  }
}
