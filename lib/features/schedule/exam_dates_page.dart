import 'package:flutter/material.dart';

import '../../core/data/repository_provider.dart';
import '../../theme/colors.dart';
import '../../widgets/campus_scaffold.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/hero_card.dart';

class ExamDatesPage extends StatelessWidget {
  const ExamDatesPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Kullanıcının kayıtlı derslerini al
    final registeredCourses = <String>{};
    for (final s in appRepository.schedules) {
      if (s.course.isNotEmpty && s.course != 'Ders') {
        registeredCourses.add(s.course.toLowerCase().trim());
      }
    }

    // Tüm sınav etkinliklerini al, sadece eşleşenleri göster
    final examEvents = appRepository.calendarEvents
        .where((e) => e.title.startsWith('[SINAV]'))
        .where((e) {
      final title = e.title.toLowerCase();
      return registeredCourses.any((course) =>
          title.contains(course) || _courseCodeMatches(title, course));
    }).toList();

    // Tarih ve saate göre sırala
    examEvents.sort((a, b) {
      final aDate = _parseSortKey(a.range);
      final bDate = _parseSortKey(b.range);
      return aDate.compareTo(bDate);
    });

    return CampusScaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 16, 0, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const HeroCard(
                  title: 'Sınav Tarihleri',
                  subtitle: '',
                  badges: [HeroCardBadge(label: 'Final takvimi')],
                ),
                const SizedBox(height: 18),
                if (examEvents.isEmpty)
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          registeredCourses.isEmpty
                              ? 'Henüz kayıtlı dersiniz yok.'
                              : 'Kayıtlı dersleriniz için sınav bulunamadı.',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        if (registeredCourses.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Dersleriniz:',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          ...registeredCourses.map((c) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text('• $c',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium),
                              )),
                        ],
                      ],
                    ),
                  )
                else
                  ...examEvents.map(
                    (event) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: GlassCard(
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: AppColors.coral,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    event.title
                                        .replaceFirst('[SINAV] ', ''),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    event.range,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: AppColors.slate),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  /// Sıralama anahtarı oluşturur (GG.AA.YYYY SS:dd)
  String _parseSortKey(String range) {
    final match = RegExp(r'(\d{2})\.(\d{2})\.(\d{4})\s+(\d{2}:\d{2})')
        .firstMatch(range);
    if (match == null) return range;
    return '${match.group(3)}-${match.group(2)}-${match.group(1)}T${match.group(4)}';
  }

  /// Ders kodu eşleştirmesi (ör: "bmb410.1" ile "[sinav] bmb410" eşleşmeli)
  bool _courseCodeMatches(String examTitle, String courseName) {
    final codeMatch = RegExp(r'[a-z]{3}\d{3}').firstMatch(courseName);
    if (codeMatch == null) return false;
    final code = codeMatch.group(0)!;
    return examTitle.contains(code);
  }
}
