import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/notifications/app_notification_service.dart';
import '../../core/notifications/notification_preferences_service.dart';
import '../../core/notifications/notification_scheduler_service.dart';
import '../../core/notifications/push_notification_service.dart';
import '../../widgets/campus_scaffold.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/hero_card.dart';

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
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

  Future<void> _update(
    String key,
    bool value,
  ) async {
    final current = _prefs;
    if (current == null) return;

    final next = switch (key) {
      'Yeni duyurular' => current.copyWith(newAnnouncements: value),
      'Yaklaşan dersler' => current.copyWith(upcomingLessons: value),
      'Yaklaşan ödevler' => current.copyWith(upcomingAssignments: value),
      'Grup mesajlari' => current.copyWith(groupMessages: value),
      'Yemekhane menusu' => current.copyWith(cafeteriaMenu: value),
      'Etkinlik hatirlatmalari' => current.copyWith(eventReminders: value),
      _ => current,
    };

    setState(() => _prefs = next);
    if (key == 'Yeni duyurular') {
      await NotificationPreferencesService.setNewAnnouncements(value);
    } else if (key == 'Yaklaşan dersler') {
      await NotificationPreferencesService.setUpcomingLessons(value);
    } else if (key == 'Yaklaşan ödevler') {
      await NotificationPreferencesService.setUpcomingAssignments(value);
    } else if (key == 'Grup mesajlari') {
      await NotificationPreferencesService.setGroupMessages(value);
    } else if (key == 'Yemekhane menusu') {
      await NotificationPreferencesService.setCafeteriaMenu(value);
    } else if (key == 'Etkinlik hatirlatmalari') {
      await NotificationPreferencesService.setEventReminders(value);
    }

    if (value) {
      await AppNotificationService.requestPermissions();
      await PushNotificationService.requestPermissions();
    }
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
    final toggles = <String, bool>{
      'Yeni duyurular': prefs.newAnnouncements,
      'Yaklaşan dersler': prefs.upcomingLessons,
      'Yaklaşan ödevler': prefs.upcomingAssignments,
      'Grup mesajlari': prefs.groupMessages,
      'Yemekhane menusu': prefs.cafeteriaMenu,
      'Etkinlik hatirlatmalari': prefs.eventReminders,
    };

    return CampusScaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 28, 0, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const HeroCard(
                  title: 'Bildirim Ayarlari',
                  subtitle: 'Akademik ve sosyal akislari kanal bazinda yonet.',
                  badges: [HeroCardBadge(label: '6 kanal')],
                ),
                const SizedBox(height: 18),
                ...toggles.entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      child: Row(
                        children: [
                          const Icon(CupertinoIcons.bell_fill),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              entry.key,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          Switch(
                            value: entry.value,
                            onChanged: (value) =>
                                unawaited(_update(entry.key, value)),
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
