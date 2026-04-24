import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../data/repository_provider.dart';
import '../models/mock_models.dart';
import '../supabase/supabase_service.dart';
import 'app_notification_service.dart';
import 'notification_preferences_service.dart';

class NotificationSchedulerService {
  static Future<void> clearScheduledReminders() async {
    final existing = await AppNotificationService.pending();
    for (final pending in existing) {
      final payload = pending.payload ?? '';
      if (!payload.startsWith('rem|')) continue;
      await AppNotificationService.cancel(pending.id);
    }
  }

  static Future<void> rebuildSchedules() async {
    final prefs = await NotificationPreferencesService.load();
    final now = DateTime.now();
    final lead = Duration(minutes: prefs.reminderLeadMinutes);
    final requests = <_ReminderRequest>[];

    if (prefs.upcomingAssignments && prefs.assignmentDeadline) {
      for (final assignment in appRepository.assignments) {
        final deadline = assignment.deadlineAt;
        if (deadline == null) continue;
        if (assignment.isCompleted) continue;
        final at = deadline.toLocal().subtract(lead);
        if (at.isBefore(now.add(const Duration(seconds: 20)))) continue;
        requests.add(
          _ReminderRequest(
            key: 'assignment:${assignment.title}:${deadline.toIso8601String()}',
            when: at,
            title: 'Ödev Teslim Hatırlatması',
            body: '${assignment.title} • ${assignment.course}',
          ),
        );
      }
    }

    if (prefs.upcomingLessons && prefs.classStart) {
      for (final schedule in appRepository.schedules) {
        final startAt = _resolveNextLessonStart(schedule);
        if (startAt == null) continue;
        final at = startAt.subtract(lead);
        if (at.isBefore(now.add(const Duration(seconds: 20)))) continue;
        requests.add(
          _ReminderRequest(
            key: 'lesson:${schedule.course}:${startAt.toIso8601String()}',
            when: at,
            title: 'Ders Başlangıcı Yaklaşıyor',
            body: '${schedule.course} • ${schedule.time}',
          ),
        );
      }
    }

    if (prefs.eventReminders || prefs.examDays) {
      for (final event in appRepository.calendarEvents) {
        final startAt = event.startsAt;
        if (startAt == null) continue;
        final normalizedType = (event.eventType ?? '').toLowerCase();
        final titleLower = event.title.toLowerCase();
        final examLike = normalizedType == 'exam' ||
            titleLower.contains('sınav') ||
            titleLower.contains('sinav') ||
            titleLower.contains('vize') ||
            titleLower.contains('final');
        if (examLike && !prefs.examDays) continue;
        if (!examLike && !prefs.eventReminders) continue;

        final at = startAt.toLocal().subtract(lead);
        if (at.isBefore(now.add(const Duration(seconds: 20)))) continue;
        requests.add(
          _ReminderRequest(
            key: 'calendar:${event.title}:${startAt.toIso8601String()}',
            when: at,
            title: examLike ? 'Sınav Hatırlatması' : 'Etkinlik Hatırlatması',
            body: event.title,
          ),
        );
      }
    }

    if (prefs.cafeteriaMenu) {
      final menus = await SupabaseService.fetchUpcomingMenuItems(limit: 5);
      for (final item in menus) {
        final notifyAt = DateTime(
          item.menuDate.year,
          item.menuDate.month,
          item.menuDate.day,
          9,
          0,
        );
        if (notifyAt.isBefore(now.add(const Duration(seconds: 20)))) continue;
        requests.add(
          _ReminderRequest(
            key: 'menu:${item.title}:${item.menuDate.toIso8601String()}',
            when: notifyAt,
            title: 'Yemekhane Menüsü',
            body: item.title,
          ),
        );
      }
    }

    final desired = <int>{};
    for (final request in requests) {
      final id = _stableNotificationId(request.key);
      desired.add(id);
      await AppNotificationService.scheduleReminder(
        id: id,
        title: request.title,
        body: request.body,
        when: request.when,
        payload: 'rem|${jsonEncode({'key': request.key})}',
      );
    }

    final existing = await AppNotificationService.pending();
    for (final pending in existing) {
      final payload = pending.payload ?? '';
      if (!payload.startsWith('rem|')) continue;
      if (desired.contains(pending.id)) continue;
      await AppNotificationService.cancel(pending.id);
    }
  }

  static DateTime? _resolveNextLessonStart(ScheduleItem schedule) {
    final startAt = schedule.startsAt;
    if (startAt != null) {
      final local = startAt.toLocal();
      return local.isBefore(DateTime.now()) ? null : local;
    }

    final match = RegExp(
      r'^(Pzt|Sal|Çar|Car|Per|Cum|Cmt|Paz)\s+(\d{1,2}):(\d{2})',
      caseSensitive: false,
    ).firstMatch(schedule.time.trim());
    if (match == null) return null;

    final rawDay = match.group(1)?.toLowerCase() ?? '';
    final hour = int.tryParse(match.group(2) ?? '');
    final minute = int.tryParse(match.group(3) ?? '');
    if (hour == null || minute == null) return null;

    final weekday = switch (rawDay) {
      'pzt' => DateTime.monday,
      'sal' => DateTime.tuesday,
      'çar' || 'car' => DateTime.wednesday,
      'per' => DateTime.thursday,
      'cum' => DateTime.friday,
      'cmt' => DateTime.saturday,
      'paz' => DateTime.sunday,
      _ => 0,
    };
    if (weekday == 0) return null;

    final now = DateTime.now();
    var daysAhead = weekday - now.weekday;
    if (daysAhead < 0) daysAhead += 7;
    var candidate = DateTime(
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    ).add(Duration(days: daysAhead));
    if (candidate.isBefore(now)) {
      candidate = candidate.add(const Duration(days: 7));
    }
    return candidate;
  }

  static int _stableNotificationId(String key) {
    final digest = sha1.convert(utf8.encode(key)).toString();
    final hex = digest.substring(0, 8);
    final value = int.parse(hex, radix: 16);
    return value & 0x7fffffff;
  }
}

class _ReminderRequest {
  const _ReminderRequest({
    required this.key,
    required this.when,
    required this.title,
    required this.body,
  });

  final String key;
  final DateTime when;
  final String title;
  final String body;
}
