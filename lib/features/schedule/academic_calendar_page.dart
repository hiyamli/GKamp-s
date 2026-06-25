import 'package:flutter/material.dart';

import '../../core/data/repository_provider.dart';
import '../../theme/colors.dart';
import '../../widgets/campus_scaffold.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/hero_card.dart';

class AcademicCalendarPage extends StatelessWidget {
  const AcademicCalendarPage({super.key});

  @override
  Widget build(BuildContext context) {
    final events = appRepository.calendarEvents;

    final academikPdf = appRepository.announcements
        .where((a) =>
            a.title.toLowerCase().contains('akademik') ||
            a.title.toLowerCase().contains('takvim'))
        .map((a) => a.description)
        .where((d) => d.contains('.pdf'))
        .toList();

    return CampusScaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 16, 0, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const HeroCard(
                  title: 'Akademik Takvim',
                  subtitle: '',
                  badges: [HeroCardBadge(label: 'Dönem takvimi')],
                ),
                const SizedBox(height: 18),
                if (academikPdf.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: GlassCard(
                      child: Row(
                        children: [
                          const Icon(Icons.picture_as_pdf,
                              color: Colors.redAccent, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Akademik Takvim PDF',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Duyurularda yayınlandı',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: AppColors.slate),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (events.isEmpty && academikPdf.isEmpty)
                  GlassCard(
                    child: Text(
                      'Henüz akademik takvim bilgisi bulunmuyor.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  )
                else if (events.isEmpty && academikPdf.isNotEmpty)
                  GlassCard(
                    child: Text(
                      'Akademik takvim duyurusu yayında.\nPDF\'i açarak görüntüleyebilirsiniz.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  )
                else
                  ...events.map(
                    (event) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: GlassCard(
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: event.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    event.title,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    event.range,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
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
}
