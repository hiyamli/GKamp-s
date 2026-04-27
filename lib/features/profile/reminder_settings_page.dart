import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/notifications/app_notification_service.dart';
import '../../core/notifications/notification_preferences_service.dart';
import '../../core/notifications/notification_scheduler_service.dart';
import '../../widgets/campus_scaffold.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/hero_card.dart';

class ReminderSettingsPage extends StatefulWidget {
  const ReminderSettingsPage({super.key});

  @override
  State<ReminderSettingsPage> createState() => _ReminderSettingsPageState();
}

class _ReminderSettingsPageState extends State<ReminderSettingsPage> {
  NotificationPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await NotificationPreferencesService.load();
    if (!mounted) return;
    setState(() => _prefs = prefs);
  }

  Future<void> _setClassStart(bool value) async {
    final prefs = _prefs;
    if (prefs == null) return;
    setState(() => _prefs = prefs.copyWith(classStart: value));
    await NotificationPreferencesService.setClassStart(value);
    if (value) await AppNotificationService.requestPermissions();
    await NotificationSchedulerService.rebuildSchedules();
  }

  Future<void> _setAssignmentDeadline(bool value) async {
    final prefs = _prefs;
    if (prefs == null) return;
    setState(() => _prefs = prefs.copyWith(assignmentDeadline: value));
    await NotificationPreferencesService.setAssignmentDeadline(value);
    if (value) await AppNotificationService.requestPermissions();
    await NotificationSchedulerService.rebuildSchedules();
  }

  Future<void> _setExamDays(bool value) async {
    final prefs = _prefs;
    if (prefs == null) return;
    setState(() => _prefs = prefs.copyWith(examDays: value));
    await NotificationPreferencesService.setExamDays(value);
    if (value) await AppNotificationService.requestPermissions();
    await NotificationSchedulerService.rebuildSchedules();
  }

  Future<void> _setLeadMinutes(int value) async {
    final prefs = _prefs;
    if (prefs == null) return;
    setState(() => _prefs = prefs.copyWith(reminderLeadMinutes: value));
    await NotificationPreferencesService.setReminderLeadMinutes(value);
    await NotificationSchedulerService.rebuildSchedules();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    if (prefs == null) {
      return const CampusScaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final leadLabel = switch (prefs.reminderLeadMinutes) {
      10 => '10 dk once',
      30 => '30 dk once',
      60 => '1 saat once',
      _ => '30 dk once',
    };

    return CampusScaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 28, 0, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const HeroCard(
                  title: 'Ders Hatırlatmalari',
                  subtitle:
                      'Ders, ödev ve sinav hatirlatma zamanlarini belirle.',
                  badges: [HeroCardBadge(label: 'Kişisel rutin')],
                ),
                const SizedBox(height: 18),
                _toggleCard(
                  context,
                  'Ders baslangici',
                  prefs.classStart,
                  _setClassStart,
                ),
                const SizedBox(height: 10),
                _toggleCard(
                  context,
                  'Ödev teslimi',
                  prefs.assignmentDeadline,
                  _setAssignmentDeadline,
                ),
                const SizedBox(height: 10),
                _toggleCard(
                  context,
                  'Sinav gunleri',
                  prefs.examDays,
                  _setExamDays,
                ),
                const SizedBox(height: 10),
                GlassCard(
                  child: Row(
                    children: [
                      const Icon(CupertinoIcons.clock_fill),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Hatırlatma suresi',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      DropdownButton<String>(
                        value: leadLabel,
                        underline: const SizedBox.shrink(),
                        items: const ['10 dk once', '30 dk once', '1 saat once']
                            .map(
                              (item) => DropdownMenuItem(
                                value: item,
                                child: Text(item),
                              ),
                            )
                            .toList(),
                        onChanged: (value) async {
                          if (value == null) return;
                          final minutes = switch (value) {
                            '10 dk once' => 10,
                            '30 dk once' => 30,
                            '1 saat once' => 60,
                            _ => 30,
                          };
                          await _setLeadMinutes(minutes);
                        },
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleCard(
    BuildContext context,
    String title,
    bool value,
    Future<void> Function(bool) onChanged,
  ) {
    return GlassCard(
      child: Row(
        children: [
          const Icon(CupertinoIcons.check_mark_circled_solid),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          Switch(value: value, onChanged: (next) => unawaited(onChanged(next))),
        ],
      ),
    );
  }
}
