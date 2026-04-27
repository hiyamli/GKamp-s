import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase/supabase_service.dart';
import 'active_conversation_service.dart';
import 'app_notification_service.dart';
import 'notification_preferences_service.dart';

class NotificationRuntimeService {
  static StreamSubscription<RealtimeTableEvent>? _realtimeSubscription;
  static StreamSubscription<RemoteMessage>? _pushForegroundSubscription;
  static final Set<String> _seenMessageIds = <String>{};
  static final Set<String> _seenAnnouncementIds = <String>{};
  static bool _started = false;

  static Future<void> start() async {
    if (_started) return;
    _started = true;
    _realtimeSubscription = SupabaseService.realtimeTableEvents.listen((event) {
      unawaited(_handleRealtime(event));
    });
    _pushForegroundSubscription = FirebaseMessaging.onMessage.listen((message) {
      unawaited(_handleForegroundPush(message));
    });
  }

  static Future<void> stop() async {
    await _realtimeSubscription?.cancel();
    await _pushForegroundSubscription?.cancel();
    _realtimeSubscription = null;
    _pushForegroundSubscription = null;
    _started = false;
    _seenMessageIds.clear();
    _seenAnnouncementIds.clear();
  }

  static Future<void> _handleRealtime(RealtimeTableEvent event) async {
    if (event.event != PostgresChangeEvent.insert) return;
    final prefs = await NotificationPreferencesService.load();
    if (event.table == SupabaseService.messagesTableName) {
      await _handleMessageInsert(event.record, prefs);
      return;
    }
    if (event.table == SupabaseService.announcementsTableName) {
      await _handleAnnouncementInsert(event.record, prefs);
      return;
    }
    if (event.table == 'menu_items') {
      if (!prefs.cafeteriaMenu) return;
      final title = ((event.record['title'] as String?) ?? '').trim();
      if (title.isEmpty) return;
      await AppNotificationService.showForeground(
        id: _stableId('menu:${event.record['id'] ?? title}'),
        title: 'Yemekhane Menüsü',
        body: title,
      );
    }
  }

  static Future<void> _handleMessageInsert(
    Map<String, dynamic> record,
    NotificationPreferences prefs,
  ) async {
    if (!prefs.groupMessages) return;
    final senderProfileId = (record['sender_profile_id'] as String?) ?? '';
    if (senderProfileId.isNotEmpty && senderProfileId == SupabaseService.currentUserId) {
      return;
    }
    final messageId = ((record['id'] as String?) ?? '').trim();
    if (messageId.isNotEmpty && !_seenMessageIds.add(messageId)) return;

    final groupId = (record['group_id'] as String?) ?? '';
    final groupName = SupabaseService.resolveGroupNameById(groupId) ?? 'Sohbet';
    if (ActiveConversationService.activeConversationName.value == groupName) {
      return;
    }

    final text = ((record['message'] as String?) ?? '').trim();
    final hasAttachment = ((record['attachment'] as String?) ?? '').isNotEmpty;
    final body = text.isNotEmpty
        ? text
        : (hasAttachment ? 'Ek dosya gönderildi.' : 'Yeni mesaj');
    await AppNotificationService.showForeground(
      id: _stableId('message:$messageId:$groupId'),
      title: groupName,
      body: body,
      payload: 'chat|$groupId',
    );
  }

  static Future<void> _handleAnnouncementInsert(
    Map<String, dynamic> record,
    NotificationPreferences prefs,
  ) async {
    if (!prefs.newAnnouncements) return;
    final id = ((record['id'] as String?) ?? '').trim();
    if (id.isNotEmpty && !_seenAnnouncementIds.add(id)) return;
    final title = ((record['title'] as String?) ?? 'Yeni duyuru').trim();
    final desc = ((record['description'] as String?) ?? '').trim();
    await AppNotificationService.showForeground(
      id: _stableId('announcement:${id.isEmpty ? title : id}'),
      title: title,
      body: desc.isEmpty ? 'Yeni bir duyuru yayınlandı.' : desc,
    );
  }

  static Future<void> _handleForegroundPush(RemoteMessage message) async {
    final prefs = await NotificationPreferencesService.load();
    final data = message.data;
    final category = (data['category'] ?? '').toString().trim().toLowerCase();
    if (!_isCategoryEnabled(category, prefs)) return;

    final title = message.notification?.title ??
        data['title']?.toString() ??
        'Yeni bildirim';
    final body = message.notification?.body ??
        data['body']?.toString() ??
        'Yeni bir bildirim var.';
    await AppNotificationService.showForeground(
      id: _stableId('push:${message.messageId ?? title + body}'),
      title: title,
      body: body,
      payload: 'push|${message.messageId ?? ''}',
    );
  }

  static bool _isCategoryEnabled(
    String category,
    NotificationPreferences prefs,
  ) {
    return switch (category) {
      'announcement' => prefs.newAnnouncements,
      'group_message' => prefs.groupMessages,
      'menu' => prefs.cafeteriaMenu,
      'lesson' => prefs.upcomingLessons,
      'assignment' => prefs.upcomingAssignments,
      'event' => prefs.eventReminders,
      'exam' => prefs.examDays,
      _ => true,
    };
  }

  static int _stableId(String value) {
    return value.hashCode & 0x7fffffff;
  }
}
