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
    final plans = _buildExamPlans();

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
                  badges: [HeroCardBadge(label: 'Yaklaşan sınavlar')],
                ),
                const SizedBox(height: 18),
                ...plans.map(
                  (plan) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlassCard(
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: AppColors.teal,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  plan.course,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${plan.examType}: ${plan.dateLabel}',
                                  style: Theme.of(context).textTheme.bodyMedium,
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

  List<_ExamPlanItem> _buildExamPlans() {
    final uniqueCourses = <String>{
      for (final item in appRepository.schedules) item.course,
    }.toList();

    final fallback = <_ExamPlanItem>[
      const _ExamPlanItem(
        course: 'Mobil Programlama',
        examType: 'Vize',
        dateLabel: '12 Mayıs 10:00',
      ),
      const _ExamPlanItem(
        course: 'Veritabanı Sistemleri',
        examType: 'Vize',
        dateLabel: '14 Mayıs 13:30',
      ),
      const _ExamPlanItem(
        course: 'Yazılım Testi',
        examType: 'Final',
        dateLabel: '07 Haziran 09:30',
      ),
    ];

    if (uniqueCourses.isEmpty) return fallback;

    final seededDates = <String>[
      '12 Mayıs 10:00',
      '14 Mayıs 13:30',
      '16 Mayıs 09:00',
      '07 Haziran 09:30',
      '10 Haziran 14:00',
    ];

    return List<_ExamPlanItem>.generate(uniqueCourses.length, (index) {
      final examType = index.isEven ? 'Vize' : 'Final';
      return _ExamPlanItem(
        course: uniqueCourses[index],
        examType: examType,
        dateLabel: seededDates[index % seededDates.length],
      );
    });
  }
}

class _ExamPlanItem {
  const _ExamPlanItem({
    required this.course,
    required this.examType,
    required this.dateLabel,
  });

  final String course;
  final String examType;
  final String dateLabel;
}
