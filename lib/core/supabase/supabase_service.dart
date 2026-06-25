import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/mock_data.dart';
import '../models/mock_models.dart';

class RealtimeTableEvent {
  const RealtimeTableEvent({
    required this.table,
    required this.event,
    required this.record,
  });

  final String table;
  final PostgresChangeEvent event;
  final Map<String, dynamic> record;
}

class MenuNotificationItem {
  const MenuNotificationItem({required this.title, required this.menuDate});

  final String title;
  final DateTime menuDate;
}

class SupabaseService {
  static String _tblProfiles = 'profiles';
  static String _tblCourses = 'courses';
  static String _tblScheduleItems = 'schedule_items';
  static String _tblAssignments = 'assignments';
  static String _tblAnnouncements = 'announcements';
  static String _tblCalendarEvents = 'calendar_events';
  static String _tblGroups = 'groups';
  static String _tblGroupMembers = 'group_members';
  static String _tblMessages = 'messages';
  static String _tblUnreadCounts = 'unread_conversation_counts';
  static String? _tblHiddenConversations;
  static String? _tblDevicePushTokens;
  static String _tblMenuItems = 'menu_items';

  static bool _messagesHasTypeColumn = false;
  static bool _messagesHasPayloadColumn = false;
  static const String _legacyPollPrefix = '__poll_payload__:';

  static bool _tableNamesResolved = false;
  static RealtimeChannel? _conversationChannel;
  static bool _conversationChannelConnecting = false;
  static bool _conversationChannelSubscribed = false;
  static DateTime? _conversationChannelCreatedAt;
  static DateTime? _lastConversationRealtimeEventAt;
  static Timer? _conversationReconnectTimer;
  static int _conversationReconnectAttempts = 0;
  static final StreamController<String> _conversationEventsController =
      StreamController<String>.broadcast();
  static final StreamController<RealtimeTableEvent> _realtimeTableEvents =
      StreamController<RealtimeTableEvent>.broadcast();

  static final Map<String, String> _groupIdByName = <String, String>{};
  static final Map<String, String> _studentIdByNumber = <String, String>{};
  static final Map<String, String> _studentAvatarByNumber = <String, String>{};
  static final Map<String, String> _profileNameById = <String, String>{};
  static final Map<String, Map<String, dynamic>> _courseRowsById =
      <String, Map<String, dynamic>>{};

  static final Map<String, DateTime> _lastFetchAtByKey = <String, DateTime>{};
  static final Map<String, Future<void>> _inflightByKey =
      <String, Future<void>>{};
  static final Map<String, DateTime> _conversationLastFetchAt =
      <String, DateTime>{};
  static final Map<String, int> _hiddenConversationAtByGroupId =
      <String, int>{};

  static const Duration _ttlProfile = Duration(minutes: 10);
  static const Duration _ttlCourses = Duration(minutes: 10);
  static const Duration _ttlSchedules = Duration(minutes: 2);
  static const Duration _ttlAssignments = Duration(minutes: 2);
  static const Duration _ttlAnnouncements = Duration(minutes: 2);
  static const Duration _ttlCalendar = Duration(minutes: 8);
  static const Duration _ttlStudents = Duration(minutes: 8);
  static const Duration _ttlMessages = Duration(seconds: 20);
  static const Duration _ttlMenu = Duration(minutes: 8);

  static Future<void> initialize() async {
    await dotenv.load(fileName: ".env");

    final url = dotenv.get('SUPABASE_URL');
    final anonKey = dotenv.get('SUPABASE_ANON_KEY');

    await Supabase.initialize(url: url, anonKey: anonKey);
  }

  static SupabaseClient get client => Supabase.instance.client;

  static SupabaseClient? get maybeClient {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static Stream<String> get conversationEvents =>
      _conversationEventsController.stream;

  static Stream<RealtimeTableEvent> get realtimeTableEvents =>
      _realtimeTableEvents.stream;

  static String get messagesTableName => _tblMessages;
  static String get unreadCountsTableName => _tblUnreadCounts;
  static String get groupsTableName => _tblGroups;
  static String get groupMembersTableName => _tblGroupMembers;
  static String get assignmentsTableName => _tblAssignments;
  static String get announcementsTableName => _tblAnnouncements;
  static DateTime? get lastConversationRealtimeEventAt =>
      _lastConversationRealtimeEventAt;

  static bool get isAuthenticated => maybeClient?.auth.currentUser != null;

  static String? get currentUserId => maybeClient?.auth.currentUser?.id;

  static void resetAppSessionData() {
    final activeClient = maybeClient;
    if (_conversationChannel != null && activeClient != null) {
      activeClient.removeChannel(_conversationChannel!);
      _conversationChannel = null;
    }
    _conversationChannelConnecting = false;
    _conversationChannelSubscribed = false;
    _conversationChannelCreatedAt = null;
    _lastConversationRealtimeEventAt = null;
    _conversationReconnectAttempts = 0;
    _conversationReconnectTimer?.cancel();
    _conversationReconnectTimer = null;
    MockData.resetStudent();
    MockData.setSchedules(const <ScheduleItem>[]);
    MockData.setAssignments(const <AssignmentItem>[]);
    MockData.setGroups(const <GroupItem>[]);
    MockData.setUnreadConversationCounts(const <String, int>{});
    MockData.setConversationMessages(const <String, List<ChatMessage>>{});
    MockData.setGroupMembers(const <String, List<StudentOption>>{});
    MockData.setConversationPinned(const <String, bool>{});
    MockData.setConversationLastActivity(const <String, int>{});
    MockData.setConversationLastMessage(const <String, String>{});
    MockData.deletedConversationAt.clear();
    MockData.hiddenMessageIdsByConversation.clear();
    MockData.leftConversationGroups.clear();
    MockData.leftConversationMessages.clear();
    _groupIdByName.clear();
    _studentIdByNumber.clear();
    _studentAvatarByNumber.clear();
    _profileNameById.clear();
    _courseRowsById.clear();
    _lastFetchAtByKey.clear();
    _inflightByKey.clear();
    _conversationLastFetchAt.clear();
    _hiddenConversationAtByGroupId.clear();
    _messagesHasTypeColumn = false;
    _messagesHasPayloadColumn = false;
  }

  static Future<StudentProfile?> fetchCurrentProfile() async {
    await _ensureTableNamesResolved();
    final user = client.auth.currentUser;
    if (user == null) return null;

    final response = await client
        .from(_tblProfiles)
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (response == null) return null;
    return StudentProfile.fromJson(response);
  }

  static Future<void> loadCurrentProfileToAppState() async {
    try {
      final profile = await fetchCurrentProfile();
      if (profile != null) {
        MockData.setStudent(profile);
      }
    } catch (_) {
      // Keep current profile in app state when DB read fails.
    }
  }

  static Future<void> loadCurrentUserDataToAppState() async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();

    await loadInitialUserDataToAppState();
    await warmDeferredUserDataInBackground();
  }

  static Future<void> loadInitialUserDataToAppState() async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();

    await ensureProfileLoaded();
    await ensureHomeDataLoaded();
  }

  static Future<void> warmDeferredUserDataInBackground() async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();

    await Future.wait([ensureMessagesDataLoaded(), ensureCalendarDataLoaded()]);
  }

  static Future<void> ensureTabDataLoaded(
    int tabIndex, {
    bool force = false,
  }) async {
    await _ensureTableNamesResolved();
    switch (tabIndex) {
      case 0:
        await ensureHomeDataLoaded(force: force);
        return;
      case 1:
        await ensureMessagesDataLoaded(force: force);
        return;
      case 2:
        await ensureScheduleDataLoaded(force: force);
        return;
      case 3:
        await ensureAssignmentsDataLoaded(force: force);
        return;
      case 4:
        await ensureAnnouncementsDataLoaded(force: force);
        return;
      default:
        await ensureHomeDataLoaded(force: force);
        return;
    }
  }

  static Future<void> ensureProfileLoaded({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await _cachedLoad(
      key: 'profile',
      ttl: _ttlProfile,
      force: force,
      loader: () => _safeLoad(loadCurrentProfileToAppState),
    );
  }

  static Future<void> ensureCoursesLoaded({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await _cachedLoad(
      key: 'courses',
      ttl: _ttlCourses,
      force: force,
      loader: () => _safeLoad(_loadCourses),
    );
  }

  static Future<void> ensureScheduleDataLoaded({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await ensureCoursesLoaded(force: force);
    await ensureCalendarDataLoaded(force: force);
    await _cachedLoad(
      key: 'schedules',
      ttl: _ttlSchedules,
      force: force,
      loader: () => _safeLoad(_loadSchedules),
    );
  }

  static Future<void> ensureAssignmentsDataLoaded({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await ensureCoursesLoaded(force: force);
    await _cachedLoad(
      key: 'assignments',
      ttl: _ttlAssignments,
      force: force,
      loader: () => _safeLoad(_loadAssignments),
    );
  }

  static Future<void> ensureAnnouncementsDataLoaded({
    bool force = false,
  }) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await _cachedLoad(
      key: 'announcements',
      ttl: _ttlAnnouncements,
      force: force,
      loader: () => _safeLoad(_loadAnnouncements),
    );
  }

  static Future<void> ensureCalendarDataLoaded({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await _cachedLoad(
      key: 'calendar',
      ttl: _ttlCalendar,
      force: force,
      loader: () => _safeLoad(_loadCalendarEvents),
    );
  }

  static Future<void> ensureStudentsDataLoaded({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await _cachedLoad(
      key: 'students',
      ttl: _ttlStudents,
      force: force,
      loader: () => _safeLoad(_loadStudents),
    );
  }

  static Future<void> ensureMenuDataLoaded({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await _cachedLoad(
      key: 'menu',
      ttl: _ttlMenu,
      force: force,
      loader: () => _safeLoad(_loadMenuItems),
    );
  }

  static Future<void> ensureHomeDataLoaded({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await Future.wait([
      ensureScheduleDataLoaded(force: force),
      ensureAssignmentsDataLoaded(force: force),
      ensureAnnouncementsDataLoaded(force: force),
      ensureMenuDataLoaded(force: force),
    ]);
  }

  static Future<void> ensureMessagesDataLoaded({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await ensureStudentsDataLoaded();
    await _cachedLoad(
      key: 'messages-bundle',
      ttl: _ttlMessages,
      force: force,
      loader: () async {
        await _safeLoad(_loadGroupsAndMembers);
        await _safeLoad(_loadMessagesAndUnreadCounts);
      },
    );
    await _safeLoad(ensureConversationRealtime);
  }

  static bool isConversationCacheFresh(String groupName) {
    final fetchedAt = _conversationLastFetchAt[groupName];
    if (fetchedAt == null) return false;
    return DateTime.now().difference(fetchedAt) < _ttlMessages;
  }

  static bool _isFresh(String key, Duration ttl) {
    final fetchedAt = _lastFetchAtByKey[key];
    if (fetchedAt == null) return false;
    return DateTime.now().difference(fetchedAt) < ttl;
  }

  static Future<void> _cachedLoad({
    required String key,
    required Duration ttl,
    required Future<void> Function() loader,
    bool force = false,
  }) async {
    if (!force && _isFresh(key, ttl)) return;

    final inflight = _inflightByKey[key];
    if (inflight != null) {
      await inflight;
      return;
    }

    final completer = Completer<void>();
    _inflightByKey[key] = completer.future;
    var success = false;
    try {
      await loader();
      success = true;
      completer.complete();
    } catch (error, stackTrace) {
      completer.completeError(error, stackTrace);
      rethrow;
    } finally {
      if (success) {
        _lastFetchAtByKey[key] = DateTime.now();
      }
      _inflightByKey.remove(key);
    }
  }

  static Future<void> ensureConversationRealtime() async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    if (_conversationChannelConnecting) return;

    final existing = _conversationChannel;
    if (existing != null) {
      final channels = client.getChannels();
      final createdAt = _conversationChannelCreatedAt;
      final creatingWindowActive =
          createdAt != null && DateTime.now().difference(createdAt).inSeconds < 5;
      if (channels.contains(existing) &&
          (_conversationChannelSubscribed || creatingWindowActive)) {
        return;
      }
      try {
        await client.removeChannel(existing);
      } catch (_) {
        // Ignore stale channel cleanup errors.
      }
      _conversationChannel = null;
      _conversationChannelSubscribed = false;
    }

    final uid = currentUserId ?? 'anon';
    _conversationChannelConnecting = true;
    try {
      final channel = client.channel('dm-events-$uid');
      _conversationChannelSubscribed = false;
      _conversationChannelCreatedAt = DateTime.now();
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: _tblMessages,
            callback: (payload) => _emitEventFromPayload(payload, _tblMessages),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: _tblUnreadCounts,
            callback: (payload) =>
                _emitEventFromPayload(payload, _tblUnreadCounts),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: _tblGroups,
            callback: (payload) => _emitEventFromPayload(payload, _tblGroups),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: _tblGroupMembers,
            callback: (payload) =>
                _emitEventFromPayload(payload, _tblGroupMembers),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: _tblAnnouncements,
            callback: (payload) =>
                _emitEventFromPayload(payload, _tblAnnouncements),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: _tblAssignments,
            callback: (payload) =>
                _emitEventFromPayload(payload, _tblAssignments),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: _tblMenuItems,
            callback: (payload) => _emitEventFromPayload(payload, _tblMenuItems),
          )
          .subscribe((status, [error]) {
            _handleConversationRealtimeStatus(status: status, error: error);
          });

      _conversationChannel = channel;
    } finally {
      _conversationChannelConnecting = false;
    }
  }

  static void _handleConversationRealtimeStatus({
    required RealtimeSubscribeStatus status,
    Object? error,
  }) {
    final statusName = status.toString().split('.').last;
    if (statusName == 'subscribed') {
      _conversationChannelSubscribed = true;
      _conversationReconnectAttempts = 0;
      _conversationReconnectTimer?.cancel();
      _conversationReconnectTimer = null;
      _conversationChannelCreatedAt = DateTime.now();
      _conversationEventsController.add('*');
      return;
    }

    if (statusName == 'closed' ||
        statusName == 'timedOut' ||
        statusName == 'channelError') {
      _conversationChannelSubscribed = false;
      _conversationChannelCreatedAt = null;
      if (kDebugMode && statusName == 'channelError') {
        debugPrint(
          '[Realtime] channelError: $error. '
          'Supabase publication setup gerekebilir '
          '(chat_realtime_unread_setup.sql: messages, unread_conversation_counts, groups, group_members).',
        );
      }
      _scheduleConversationRealtimeReconnect();
    }
  }

  static void _scheduleConversationRealtimeReconnect() {
    if (!isAuthenticated) return;
    if (_conversationReconnectTimer != null) return;

    _conversationReconnectAttempts += 1;
    final seconds = _conversationReconnectAttempts <= 1 ? 2 : 3;
    _conversationReconnectTimer = Timer(Duration(seconds: seconds), () async {
      _conversationReconnectTimer = null;
      await _reconnectConversationRealtime();
    });
  }

  static Future<void> _reconnectConversationRealtime() async {
    if (!isAuthenticated) return;

    final previous = _conversationChannel;
    _conversationChannel = null;
    _conversationChannelSubscribed = false;
    _conversationChannelCreatedAt = null;
    if (previous != null) {
      try {
        await client.removeChannel(previous);
      } catch (_) {
        // Ignore cleanup errors.
      }
    }

    _lastFetchAtByKey.remove('messages-bundle');
    _conversationLastFetchAt.clear();
    await ensureConversationRealtime();
    _conversationEventsController.add('*');
  }

  static void _emitEventFromPayload(
    PostgresChangePayload payload,
    String table,
  ) {
    final dynamic record = payload.newRecord.isNotEmpty
        ? payload.newRecord
        : payload.oldRecord;
    if (record is! Map) {
      _invalidateConversationCaches();
      _conversationEventsController.add('*');
      return;
    }

    _realtimeTableEvents.add(
      RealtimeTableEvent(
        table: table,
        event: payload.eventType,
        record: <String, dynamic>{
          for (final entry in record.entries)
            entry.key.toString(): entry.value,
        },
      ),
    );
    _lastConversationRealtimeEventAt = DateTime.now();

    if (table == _tblAnnouncements ||
        table == _tblAssignments ||
        table == _tblMenuItems) {
      return;
    }

    String? groupId;
    if (table == _tblGroups) {
      groupId = record['id']?.toString();
    } else {
      groupId = record['group_id']?.toString();
    }

    if (groupId == null || groupId.isEmpty) {
      _invalidateConversationCaches();
      _conversationEventsController.add('*');
      return;
    }
    final groupName = _groupNameById(groupId);
    _invalidateConversationCaches(groupName: groupName);
    _conversationEventsController.add(groupName ?? '*');
  }

  static void _invalidateConversationCaches({String? groupName}) {
    _lastFetchAtByKey.remove('messages-bundle');
    if (groupName == null || groupName.isEmpty) {
      _conversationLastFetchAt.clear();
      return;
    }
    _conversationLastFetchAt.remove(groupName);
  }

  static String? _groupNameById(String groupId) {
    for (final entry in _groupIdByName.entries) {
      if (entry.value == groupId) return entry.key;
    }
    return null;
  }

  static void resetAppProfile() {
    MockData.resetStudent();
  }

  static Future<void> refreshMessagesData({bool force = true}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await ensureMessagesDataLoaded(force: force);
  }

  static Future<String?> resolveConversationGroupId(String groupName) async {
    if (!isAuthenticated) return null;
    await _ensureTableNamesResolved();
    return _groupIdByName[groupName] ?? await _resolveGroupIdByName(groupName);
  }

  static Future<void> loadMembersForGroup(String groupName) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();

    final groupId = await _resolveGroupIdByName(groupName);
    if (groupId == null) return;

    final memberRows = await client
        .from(_tblGroupMembers)
        .select('profile_id, role')
        .eq('group_id', groupId);
    final profileIds = memberRows
        .map((row) => row['profile_id'] as String?)
        .whereType<String>()
        .toList();
    if (profileIds.isEmpty) {
      MockData.groupMembers[groupName] = <StudentOption>[];
      return;
    }

    final profileRows = await client
        .from(_tblProfiles)
        .select('id, full_name, role, student_number, avatar_path')
        .inFilter('id', profileIds);

    final membershipRoleByProfileId = <String, String>{
      for (final row in memberRows)
        if (row['profile_id'] != null)
          row['profile_id'] as String: _normalizedMembershipRole(
            row['role'] as String?,
          ),
    };

    final members = profileRows
        .map(
          (row) => StudentOption(
            profileId: row['id'] as String?,
            name: (row['full_name'] as String?) ?? 'Öğrenci',
            number: (row['student_number'] as String?) ?? '-',
            role: (row['role'] as String?) ?? 'Öğrenci',
            avatarPath: row['avatar_path'] as String?,
            membershipRole: membershipRoleByProfileId[row['id'] as String?],
          ),
        )
        .toList();
    MockData.groupMembers[groupName] = members;
    print('✅ ${members.length} üye yüklendi: $groupName');
  }

  static Future<void> setConversationMuted({
    required String groupName,
    required bool muted,
    String? mutedUntil,
  }) async {
    await _ensureTableNamesResolved();
    final groupId = _groupIdByName[groupName];
    if (groupId == null) return;
    try {
      await client
          .from(_tblGroups)
          .update({'muted': muted, 'muted_until': muted ? mutedUntil : null})
          .eq('id', groupId);
    } catch (_) {
      // Continue with local state fallback.
    }

    final index = MockData.groups.indexWhere((item) => item.name == groupName);
    if (index != -1) {
      MockData.groups[index] = MockData.groups[index].copyWith(
        muted: muted,
        mutedUntil: muted ? mutedUntil : null,
      );
    }
  }

  static Future<void> deleteConversation(GroupItem group) async {
    await _ensureTableNamesResolved();
    final userId = currentUserId;
    final groupName = group.name;
    final groupId = group.id ?? await _resolveGroupIdByName(groupName);
    if (userId != null && groupId != null) {
      try {
        await client
            .from(_tblGroupMembers)
            .delete()
            .eq('group_id', groupId)
            .eq('profile_id', userId);
      } catch (_) {
        // Fall back to local removal.
      }
      try {
        await client
            .from(_tblUnreadCounts)
            .delete()
            .eq('group_id', groupId)
            .eq('profile_id', userId);
      } catch (_) {
        // Ignore unread cleanup errors.
      }
    }

    MockData.groups.removeWhere((group) => group.name == groupName);
    MockData.groupMembers.remove(groupName);
    MockData.conversationMessages.remove(groupName);
    MockData.unreadConversationCounts.remove(groupName);
    MockData.conversationPinned.remove(groupName);
    MockData.conversationLastActivity.remove(groupName);
    MockData.conversationLastMessage.remove(groupName);
    _groupIdByName.remove(groupName);
  }

  static Future<void> deleteConversationForCurrentUser(GroupItem group) async {
    await _ensureTableNamesResolved();
    final userId = currentUserId;
    final groupId = group.id ?? await _resolveGroupIdByName(group.name);
    final hiddenAt = DateTime.now().millisecondsSinceEpoch;

    if (userId != null && groupId != null) {
      try {
        await client
            .from(_tblUnreadCounts)
            .delete()
            .eq('group_id', groupId)
            .eq('profile_id', userId);
      } catch (_) {
        // Ignore unread cleanup errors.
      }

      try {
        await client
            .from(_tblGroupMembers)
            .delete()
            .eq('group_id', groupId)
            .eq('profile_id', userId);
      } catch (_) {
        // Fallback to hidden conversation if membership delete fails.
      }

      if (_tblHiddenConversations != null) {
        try {
          await client.from(_tblHiddenConversations!).upsert({
            'profile_id': userId,
            'group_id': groupId,
            'hidden_at': DateTime.fromMillisecondsSinceEpoch(
              hiddenAt,
            ).toUtc().toIso8601String(),
          }, onConflict: 'profile_id,group_id');
          _hiddenConversationAtByGroupId[groupId] = hiddenAt;
        } catch (_) {
          // Keep local hide even if persistence fails.
        }
      }
    }

    hideConversationLocally(group.name, groupId: groupId, hiddenAt: hiddenAt);
  }

  static Future<void> leaveGroup(GroupItem group) async {
    await _ensureTableNamesResolved();
    final userId = currentUserId;
    final groupName = group.name;
    final groupId = group.id ?? await _resolveGroupIdByName(groupName);
    if (userId == null || groupId == null) {
      throw Exception('Grup bilgisi çözümlenemedi.');
    }

    if (group.isDirect) {
      await deleteConversationForCurrentUser(group);
      return;
    }

    final existingMessages = List<ChatMessage>.from(
      MockData.conversationMessages[groupName] ?? const <ChatMessage>[],
    );
    final existingMembers = List<StudentOption>.from(
      MockData.groupMembers[groupName] ?? const <StudentOption>[],
    );

    try {
      await client.from(_tblMessages).insert({
        'group_id': groupId,
        'sender_profile_id': userId,
        'message': '${MockData.student.name} gruptan ayrıldı.',
        'time_label': DateTime.now().toIso8601String(),
        'is_me': false,
        'is_system': true,
      });
    } catch (_) {
      // System message optional.
    }

    var deletedWithDirectQuery = true;
    try {
      await client
          .from(_tblGroupMembers)
          .delete()
          .eq('group_id', groupId)
          .eq('profile_id', userId);
    } on PostgrestException {
      deletedWithDirectQuery = false;
    }

    if (!deletedWithDirectQuery) {
      final rpcSuccess = await _leaveGroupViaRpc(groupId);
      if (!rpcSuccess) {
        throw Exception(
          'Gruptan çıkış izni yok. RLS veya leave_group_secure RPC gerekli.',
        );
      }
    }

    await refreshMessagesData();
    final stillVisible = MockData.groups.any((item) => item.name == groupName);
    if (stillVisible) {
      throw Exception(
        'Gruptan çıkış başarısız. RLS policy nedeniyle üyelik silinemedi.',
      );
    }

    try {
      await client
          .from(_tblUnreadCounts)
          .delete()
          .eq('group_id', groupId)
          .eq('profile_id', userId);
    } catch (_) {
      // Ignore unread cleanup errors.
    }

    final readOnlyGroup = group.copyWith(
      isReadOnly: true,
      readOnlyReason: 'Gruptan ayrıldın',
      memberCount: 'Gruptan ayrıldın',
    );

    MockData.leftConversationGroups[groupName] = readOnlyGroup;
    MockData.leftConversationMessages[groupName] = existingMessages;

    final existingIndex = MockData.groups.indexWhere(
      (item) => item.name == groupName,
    );
    if (existingIndex == -1) {
      MockData.groups.insert(0, readOnlyGroup);
    } else {
      MockData.groups[existingIndex] = readOnlyGroup;
    }
    MockData.groupMembers[groupName] = existingMembers;
    MockData.conversationMessages[groupName] = existingMessages;
    MockData.unreadConversationCounts[groupName] = 0;

    if (existingMessages.isNotEmpty) {
      MockData.conversationLastMessage[groupName] =
          existingMessages.last.message;
      final lastAt = existingMessages.last.createdAt;
      if (lastAt != null) {
        MockData.conversationLastActivity[groupName] =
            lastAt.millisecondsSinceEpoch;
      }
    }

    _groupIdByName.remove(groupName);
  }

  static void removeConversationLocal(String groupName) {
    MockData.groups.removeWhere((group) => group.name == groupName);
    MockData.groupMembers.remove(groupName);
    MockData.conversationMessages.remove(groupName);
    MockData.unreadConversationCounts.remove(groupName);
    MockData.conversationPinned.remove(groupName);
    MockData.conversationLastActivity.remove(groupName);
    MockData.conversationLastMessage.remove(groupName);
    _groupIdByName.remove(groupName);
  }

  static void hideConversationLocally(
    String groupName, {
    String? groupId,
    int? hiddenAt,
  }) {
    final timestamp = hiddenAt ?? DateTime.now().millisecondsSinceEpoch;
    MockData.deletedConversationAt[groupName] = timestamp;
    final resolvedGroupId = groupId ?? _groupIdByName[groupName];
    if (resolvedGroupId != null) {
      _hiddenConversationAtByGroupId[resolvedGroupId] = timestamp;
    }
    MockData.leftConversationGroups.remove(groupName);
    MockData.leftConversationMessages.remove(groupName);
    removeConversationLocal(groupName);
  }

  static int _conversationDeleteCutoffMs(
    String groupName, {
    String? groupId,
  }) {
    var cutoff = MockData.deletedConversationAt[groupName] ?? 0;
    final resolvedGroupId = groupId ?? _groupIdByName[groupName];
    if (resolvedGroupId != null) {
      final hiddenCutoff = _hiddenConversationAtByGroupId[resolvedGroupId] ?? 0;
      if (hiddenCutoff > cutoff) {
        cutoff = hiddenCutoff;
      }
    }
    return cutoff;
  }

  static Future<void> hardDeleteConversation(GroupItem group) async {
    await _ensureTableNamesResolved();
    final groupId = group.id ?? await _resolveGroupIdByName(group.name);
    if (groupId == null) return;

    try {
      final messageRows = await client
          .from(_tblMessages)
          .select('attachment')
          .eq('group_id', groupId);

      final storageByBucket = <String, List<String>>{};
      for (final row in messageRows) {
        final raw = row['attachment'] as String?;
        if (raw == null || !raw.contains(':')) continue;
        final idx = raw.indexOf(':');
        final bucket = raw.substring(0, idx);
        final path = raw.substring(idx + 1);
        if (bucket.isEmpty || path.isEmpty) continue;
        storageByBucket.putIfAbsent(bucket, () => <String>[]).add(path);
      }

      for (final entry in storageByBucket.entries) {
        try {
          await client.storage.from(entry.key).remove(entry.value);
        } catch (_) {
          // Ignore storage cleanup errors.
        }
      }
    } catch (_) {
      // Ignore lookup errors, continue delete flow.
    }

    try {
      await client.from(_tblMessages).delete().eq('group_id', groupId);
    } catch (_) {}
    try {
      await client.from(_tblUnreadCounts).delete().eq('group_id', groupId);
    } catch (_) {}
    try {
      await client.from(_tblGroupMembers).delete().eq('group_id', groupId);
    } catch (_) {}
    try {
      await client.from(_tblGroups).delete().eq('id', groupId);
    } catch (_) {}

    removeConversationLocal(group.name);
  }

  static Future<void> deleteMessageForMe({
    required String groupName,
    required ChatMessage message,
  }) async {
    final id = await _resolveMessageId(groupName: groupName, message: message);
    if (id == null) {
      throw Exception('Mesaj kimliği çözümlenemedi.');
    }

    try {
      await client.from(_tblMessages).delete().eq('id', id);
    } catch (_) {
      // Fallback to local-only delete
    }

    final hidden = MockData.hiddenMessageIdsByConversation.putIfAbsent(
      groupName,
      () => <String>{},
    );
    hidden.add(id);

    final existing = List<ChatMessage>.from(
      MockData.conversationMessages[groupName] ?? [],
    );
    existing.removeWhere((item) => item.id == id);
    MockData.conversationMessages[groupName] = existing;
  }

  static Future<void> deleteMessageForEveryone({
    required String groupName,
    required ChatMessage message,
  }) async {
    await _ensureTableNamesResolved();
    if (!message.isMe) {
      throw Exception('Sadece kendi mesajlarınızı herkesten silebilirsiniz.');
    }

    final id = await _resolveMessageId(groupName: groupName, message: message);
    if (id == null) {
      throw Exception('Mesaj kimliği çözümlenemedi.');
    }

    Map<String, dynamic>? updated;
    try {
      updated = await client
          .from(_tblMessages)
          .update({
            'message': 'Bu mesaj silindi',
            'attachment': null,
            'reply_to': null,
          })
          .eq('id', id)
          .eq('sender_profile_id', currentUserId!)
          .select('id')
          .maybeSingle();
    } on PostgrestException {
      updated = null;
    }

    if (updated == null) {
      final rpcSuccess = await _deleteMessageForEveryoneViaRpc(id);
      if (!rpcSuccess) {
        throw Exception(
          'Mesaj herkesten silinemedi. messages update policy veya delete_message_for_everyone_secure RPC gerekli.',
        );
      }
    }

    final existing = List<ChatMessage>.from(
      MockData.conversationMessages[groupName] ?? [],
    );
    final index = existing.indexWhere((item) => item.id == id);
    if (index != -1) {
      existing[index] = existing[index].copyWith(
        message: 'Bu mesaj silindi',
        attachment: null,
        replyTo: null,
      );
      MockData.conversationMessages[groupName] = existing;
      if (index == existing.length - 1) {
        MockData.conversationLastMessage[groupName] = 'Bu mesaj silindi';
      }
    }

    _conversationEventsController.add(groupName);
  }

  static Future<bool> _leaveGroupViaRpc(String groupId) async {
    try {
      final result = await client.rpc(
        'leave_group_secure',
        params: {'p_group_id': groupId},
      );
      if (result is bool) return result;
      if (result is num) return result != 0;
      if (result is String) return result.toLowerCase() == 'true';
      return result != null;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _deleteMessageForEveryoneViaRpc(String messageId) async {
    try {
      final result = await client.rpc(
        'delete_message_for_everyone_secure',
        params: {'p_message_id': messageId},
      );
      if (result is bool) return result;
      if (result is num) return result != 0;
      if (result is String) return result.toLowerCase() == 'true';
      return result != null;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> _resolveMessageId({
    required String groupName,
    required ChatMessage message,
  }) async {
    if ((message.id ?? '').isNotEmpty) return message.id;
    await _ensureTableNamesResolved();
    final groupId = await _resolveGroupIdByName(groupName);
    if (groupId == null) return null;

    final rows = await client
        .from(_tblMessages)
        .select('id, sender_profile_id, message, time_label')
        .eq('group_id', groupId)
        .order('created_at', ascending: false)
        .limit(100);

    for (final row in rows) {
      final sameSender =
          ((row['sender_profile_id'] as String?) == currentUserId) ==
          message.isMe;
      final sameMessage =
          ((row['message'] as String?) ?? '') == message.message;
      if (!sameSender || !sameMessage) continue;
      final id = row['id'] as String?;
      if (id != null && id.isNotEmpty) return id;
    }
    return null;
  }

  static void toggleConversationPinned(String groupName) {
    final current = MockData.conversationPinned[groupName] ?? false;
    MockData.conversationPinned[groupName] = !current;
  }

  static Future<void> loadConversationForGroup(
    String groupName, {
    bool force = false,
  }) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();

    if (!force &&
        isConversationCacheFresh(groupName) &&
        MockData.conversationMessages.containsKey(groupName)) {
      return;
    }

    final groupId = await _resolveGroupIdByName(groupName);
    if (groupId == null) {
      final archived = MockData.leftConversationMessages[groupName];
      if (archived != null) {
        MockData.conversationMessages[groupName] = List<ChatMessage>.from(
          archived,
        );
        MockData.unreadConversationCounts[groupName] = 0;
        _conversationLastFetchAt[groupName] = DateTime.now();
      }
      return;
    }

    await _loadHiddenConversationRows();
    final cutoffMs = _conversationDeleteCutoffMs(groupName, groupId: groupId);

    final messageRows = await client
        .from(_tblMessages)
        .select(_messageSelectColumns())
        .eq('group_id', groupId)
        .order('created_at', ascending: true);

    final senderIds = messageRows
        .map((row) => row['sender_profile_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final unknownSenderIds = senderIds
        .where((id) => !_profileNameById.containsKey(id))
        .toList();
    if (unknownSenderIds.isNotEmpty) {
      try {
        final senderRows = await client
            .from(_tblProfiles)
            .select('id, full_name, avatar_path')
            .inFilter('id', unknownSenderIds);
        for (final row in senderRows) {
          final id = row['id'] as String?;
          if (id == null || id.isEmpty) continue;
          _profileNameById[id] = (row['full_name'] as String?) ?? 'Öğrenci';
        }
      } catch (_) {
        // Keep fallback sender labels.
      }
    }

    final senderAvatarById = <String, String>{};
    if (senderIds.isNotEmpty) {
      try {
        final senderRows = await client
            .from(_tblProfiles)
            .select('id, avatar_path')
            .inFilter('id', senderIds);
        for (final row in senderRows) {
          final id = row['id'] as String?;
          final avatar = (row['avatar_path'] as String?)?.trim();
          if (id == null || id.isEmpty || avatar == null || avatar.isEmpty) {
            continue;
          }
          senderAvatarById[id] = avatar;
        }
      } catch (_) {
        // Keep fallback avatars.
      }
    }

    final messages = messageRows
        .where((row) {
          if (cutoffMs <= 0) return true;
          final createdAt = DateTime.tryParse(
            (row['created_at'] as String?) ?? '',
          );
          if (createdAt == null) return true;
          return createdAt.millisecondsSinceEpoch > cutoffMs;
        })
        .map((row) {
          final senderName =
              _profileNameById[row['sender_profile_id'] as String? ?? ''] ??
              ((row['sender_profile_id'] as String?) == currentUserId
                  ? MockData.student.name
                  : 'Öğrenci');
          return _chatMessageFromRow(
            row,
            senderName: senderName,
            senderAvatarPath:
                senderAvatarById[row['sender_profile_id'] as String? ?? ''],
          );
        })
        .where((message) {
          final hidden = MockData.hiddenMessageIdsByConversation[groupName];
          if (hidden == null || hidden.isEmpty) return true;
          final id = message.id;
          if (id == null || id.isEmpty) return true;
          return !hidden.contains(id);
        })
        .toList();

    MockData.conversationMessages[groupName] = messages;
    MockData.conversationLastMessage[groupName] = messages.isNotEmpty
        ? _conversationPreviewText(messages.last)
        : 'Henüz mesaj yok';
    if (messages.isNotEmpty && messageRows.isNotEmpty) {
      final createdAt = DateTime.tryParse(
        messageRows.last['created_at'] as String? ?? '',
      );
      if (createdAt != null) {
        MockData.conversationLastActivity[groupName] =
            createdAt.millisecondsSinceEpoch;
      }
    }
    _conversationLastFetchAt[groupName] = DateTime.now();
  }

  static Future<void> loadAllConversationPreviews({bool force = false}) async {
    if (!isAuthenticated) return;
    await _ensureTableNamesResolved();
    await ensureMessagesDataLoaded(force: force);
  }

  static Future<bool> setGroupAvatarPath({
    required String groupName,
    String? avatarPath,
  }) async {
    await _ensureTableNamesResolved();
    final groupId = await _resolveGroupIdByName(groupName);
    if (groupId == null) {
      return false;
    }

    var persisted = true;
    try {
      await client
          .from(_tblGroups)
          .update({'avatar_path': avatarPath})
          .eq('id', groupId);
    } catch (_) {
      persisted = false;
    }

    final index = MockData.groups.indexWhere((item) => item.name == groupName);
    if (index != -1) {
      MockData.groups[index] = MockData.groups[index].copyWith(
        avatarPath: avatarPath,
      );
    }

    await refreshMessagesData();
    return persisted;
  }

  static Future<void> addMemberToGroup({
    required String groupName,
    required StudentOption member,
  }) async {
    await _ensureTableNamesResolved();
    final groupId = await _resolveGroupIdByName(groupName);
    final profileId = _studentIdByNumber[member.number];
    if (groupId == null || profileId == null) {
      throw Exception('Grup veya üye bilgisi bulunamadı.');
    }

    await client.from(_tblGroupMembers).upsert([
      {'group_id': groupId, 'profile_id': profileId, 'role': 'member'},
    ], onConflict: 'group_id,profile_id');

    await loadMembersForGroup(groupName);
    final members = MockData.groupMembers[groupName] ?? <StudentOption>[];
    final idx = MockData.groups.indexWhere((g) => g.name == groupName);
    if (idx != -1) {
      MockData.groups[idx] = MockData.groups[idx].copyWith(
        memberCount: '${members.length} uye',
      );
    }
  }

  static String _normalizedMembershipRole(String? rawRole) {
    final normalized = (rawRole ?? '').trim().toLowerCase();
    if (normalized == 'owner') return 'owner';
    if (normalized == 'admin') return 'admin';
    return 'member';
  }

  static void _syncLocalGroupMemberCount(String groupName) {
    final members = MockData.groupMembers[groupName] ?? <StudentOption>[];
    final idx = MockData.groups.indexWhere((item) => item.name == groupName);
    if (idx == -1) return;
    MockData.groups[idx] = MockData.groups[idx].copyWith(
      memberCount: '${members.length} uye',
    );
  }

  static Future<String?> _resolveProfileIdForStudent(
    StudentOption student,
  ) async {
    final direct = student.profileId;
    if (direct != null && direct.isNotEmpty) return direct;

    final byNumber = _studentIdByNumber[student.number];
    if (byNumber != null && byNumber.isNotEmpty) return byNumber;

    try {
      final row = await client
          .from(_tblProfiles)
          .select('id')
          .eq('student_number', student.number)
          .limit(1)
          .maybeSingle();
      final id = row?['id'] as String?;
      if (id != null && id.isNotEmpty) {
        _studentIdByNumber[student.number] = id;
        return id;
      }
    } catch (_) {
      // Keep name fallback below.
    }

    try {
      final row = await client
          .from(_tblProfiles)
          .select('id')
          .eq('full_name', student.name)
          .limit(1)
          .maybeSingle();
      final id = row?['id'] as String?;
      if (id != null && id.isNotEmpty) {
        _studentIdByNumber[student.number] = id;
        return id;
      }
    } catch (_) {
      // Keep null fallback.
    }

    return null;
  }

  static Future<bool> _setGroupMemberRoleViaRpc({
    required String groupId,
    required String targetProfileId,
    required String role,
  }) async {
    try {
      final result = await client.rpc(
        'set_group_member_role_secure',
        params: {
          'p_group_id': groupId,
          'p_target_profile_id': targetProfileId,
          'p_new_role': role,
        },
      );
      if (result is bool) return result;
      if (result is num) return result != 0;
      if (result is String) return result.toLowerCase() == 'true';
      return result != null;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _removeGroupMemberViaRpc({
    required String groupId,
    required String targetProfileId,
  }) async {
    try {
      final result = await client.rpc(
        'remove_group_member_secure',
        params: {'p_group_id': groupId, 'p_target_profile_id': targetProfileId},
      );
      if (result is bool) return result;
      if (result is num) return result != 0;
      if (result is String) return result.toLowerCase() == 'true';
      return result != null;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> _resolveGroupIdByName(String groupName) async {
    var groupId = _groupIdByName[groupName];
    if (groupId != null) return groupId;

    await ensureMessagesDataLoaded();
    groupId = _groupIdByName[groupName];
    if (groupId != null) return groupId;

    try {
      final row = await client
          .from(_tblGroups)
          .select('id, name')
          .eq('name', groupName)
          .limit(1)
          .maybeSingle();
      groupId = row?['id'] as String?;
      if (groupId != null) {
        _groupIdByName[groupName] = groupId;
      }
      return groupId;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _safeLoad(Future<void> Function() loader) async {
    try {
      await loader();
    } catch (_) {
      // Keep current in-memory state if one source fails.
    }
  }

  static Future<void> markConversationRead(String groupName) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;
    final userId = currentUserId!;
    final groupId =
        _groupIdByName[groupName] ?? await _resolveGroupIdByName(groupName);
    if (groupId == null) return;

    await client.from(_tblUnreadCounts).upsert({
      'profile_id': userId,
      'group_id': groupId,
      'unread_count': 0,
    }, onConflict: 'profile_id,group_id');

    MockData.unreadConversationCounts[groupName] = 0;
    _conversationEventsController.add(groupName);
  }

  static Future<bool?> isDirectConversationReadByPeer(String groupName) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return null;

    final userId = currentUserId!;
    final groupId =
        _groupIdByName[groupName] ?? await _resolveGroupIdByName(groupName);
    if (groupId == null) return null;

    try {
      final rpcResult = await client.rpc(
        'is_direct_conversation_read_by_peer',
        params: {'p_group_id': groupId},
      );
      if (rpcResult is bool) return rpcResult;
      if (rpcResult is num) return rpcResult != 0;
      if (rpcResult is String) {
        final normalized = rpcResult.toLowerCase().trim();
        if (normalized == 'true') return true;
        if (normalized == 'false') return false;
      }
    } catch (_) {
      // Fallback to direct query if RPC is missing.
    }

    try {
      final rows = await client
          .from(_tblUnreadCounts)
          .select('profile_id, unread_count')
          .eq('group_id', groupId)
          .neq('profile_id', userId);
      if (rows.isEmpty) return null;
      for (final row in rows) {
        final unread = (row['unread_count'] as int?) ?? 0;
        if (unread > 0) return false;
      }
      return true;
    } catch (_) {
      return null;
    }
  }

  static Future<StudentProfile?> fetchProfileById(String profileId) async {
    await _ensureTableNamesResolved();
    if (profileId.trim().isEmpty) return null;

    final row = await client
        .from(_tblProfiles)
        .select()
        .eq('id', profileId)
        .limit(1)
        .maybeSingle();
    if (row == null) return null;
    return StudentProfile.fromJson(row);
  }

  static Future<String?> currentUserGroupMembershipRole(
    String groupName,
  ) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return null;
    final userId = currentUserId!;
    final groupId =
        _groupIdByName[groupName] ?? await _resolveGroupIdByName(groupName);
    if (groupId == null) return null;

    try {
      final row = await client
          .from(_tblGroupMembers)
          .select('role')
          .eq('group_id', groupId)
          .eq('profile_id', userId)
          .limit(1)
          .maybeSingle();
      return _normalizedMembershipRole(row?['role'] as String?);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setGroupMemberAsAdmin({
    required String groupName,
    required StudentOption member,
    bool admin = true,
  }) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;

    final groupId =
        _groupIdByName[groupName] ?? await _resolveGroupIdByName(groupName);
    if (groupId == null) {
      throw Exception('Grup bulunamadı.');
    }

    final targetProfileId = await _resolveProfileIdForStudent(member);
    if (targetProfileId == null) {
      throw Exception('Üye profili bulunamadı.');
    }

    final targetRole = admin ? 'admin' : 'member';
    var updated = false;
    try {
      final rows = await client
          .from(_tblGroupMembers)
          .update({'role': targetRole})
          .eq('group_id', groupId)
          .eq('profile_id', targetProfileId)
          .select('profile_id');
      updated = rows.isNotEmpty;
    } catch (_) {
      updated = false;
    }

    if (!updated) {
      final rpcOk = await _setGroupMemberRoleViaRpc(
        groupId: groupId,
        targetProfileId: targetProfileId,
        role: targetRole,
      );
      if (!rpcOk) {
        throw Exception(
          'Yönetici atama başarısız. group_members update policy veya set_group_member_role_secure RPC gerekli.',
        );
      }
    }

    await loadMembersForGroup(groupName);
    _syncLocalGroupMemberCount(groupName);
    _conversationEventsController.add(groupName);
  }

  static Future<void> removeMemberFromGroup({
    required String groupName,
    required StudentOption member,
  }) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;

    final groupId =
        _groupIdByName[groupName] ?? await _resolveGroupIdByName(groupName);
    if (groupId == null) {
      throw Exception('Grup bulunamadı.');
    }

    final targetProfileId = await _resolveProfileIdForStudent(member);
    if (targetProfileId == null) {
      throw Exception('Çıkarılacak üye profili bulunamadı.');
    }

    var removed = false;
    try {
      final rows = await client
          .from(_tblGroupMembers)
          .delete()
          .eq('group_id', groupId)
          .eq('profile_id', targetProfileId)
          .select('profile_id');
      removed = rows.isNotEmpty;
    } catch (_) {
      removed = false;
    }

    if (!removed) {
      final rpcOk = await _removeGroupMemberViaRpc(
        groupId: groupId,
        targetProfileId: targetProfileId,
      );
      if (!rpcOk) {
        throw Exception(
          'Üye çıkarma başarısız. group_members delete policy veya remove_group_member_secure RPC gerekli.',
        );
      }
    }

    try {
      await client
          .from(_tblUnreadCounts)
          .delete()
          .eq('group_id', groupId)
          .eq('profile_id', targetProfileId);
    } catch (_) {
      // Ignore unread cleanup errors.
    }

    await loadMembersForGroup(groupName);
    _syncLocalGroupMemberCount(groupName);
    _conversationEventsController.add(groupName);
  }

  static Future<void> updateCurrentProfile({String? bio}) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;
    final userId = currentUserId!;
    final payload = <String, dynamic>{};
    if (bio != null) payload['bio'] = bio;

    if (payload.isEmpty) return;

    await client.from(_tblProfiles).update(payload).eq('id', userId);
    await loadCurrentProfileToAppState();
  }

  static Future<void> updateCurrentProfileFields(
    Map<String, dynamic> fields,
  ) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated || fields.isEmpty) return;
    final userId = currentUserId!;
    await client.from(_tblProfiles).update(fields).eq('id', userId);
    await loadCurrentProfileToAppState();
  }

  static Future<String> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileExt,
  }) async {
    if (!isAuthenticated) throw Exception('Oturum bulunamadı.');
    final userId = currentUserId!;
    final ext = fileExt.toLowerCase().replaceAll('.', '');
    final path = '$userId/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await client.storage
        .from('avatars')
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );

    final publicUrl = client.storage.from('avatars').getPublicUrl(path);
    await updateCurrentProfileFields({'avatar_path': publicUrl});
    return publicUrl;
  }

  static Future<String> uploadChatAttachment({
    required Uint8List bytes,
    required String fileName,
    required bool isImage,
  }) async {
    if (!isAuthenticated) throw Exception('Oturum bulunamadı.');
    final userId = currentUserId!;
    final safeName = fileName.replaceAll(' ', '_');
    final bucket = isImage ? 'avatars' : 'assignments';
    final path =
        '$userId/chat_${DateTime.now().millisecondsSinceEpoch}_$safeName';
    await client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );
    return '$bucket:$path';
  }

  static Future<String> uploadGroupPhoto({
    required Uint8List bytes,
    required String fileExt,
  }) async {
    if (!isAuthenticated) throw Exception('Oturum bulunamadı.');
    final userId = currentUserId!;
    final ext = fileExt.toLowerCase().replaceAll('.', '');
    final path = '$userId/group_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await client.storage
        .from('avatars')
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );
    return client.storage.from('avatars').getPublicUrl(path);
  }

  static Future<void> sendMessage({
    required String groupName,
    required String message,
    String? replyTo,
    String? attachment,
    String messageType = 'text',
    Map<String, dynamic>? payload,
  }) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;
    GroupItem? targetGroup;
    for (final group in MockData.groups) {
      if (group.name == groupName) {
        targetGroup = group;
        break;
      }
    }
    if (targetGroup != null && targetGroup.isReadOnly) {
      throw Exception('Bu gruptan ayrıldın. Mesaj gönderemezsin.');
    }
    final groupId = await resolveConversationGroupId(groupName);
    final userId = currentUserId!;
    if (groupId == null || groupId.isEmpty) {
      throw Exception('Bu konuşma artık aktif değil.');
    }

    final effectiveType = messageType.trim().isEmpty ? 'text' : messageType;
    final row = <String, dynamic>{
      'group_id': groupId,
      'sender_profile_id': userId,
      'message': message,
      'time_label': DateTime.now().toIso8601String(),
      'is_me': true,
      'reply_to': replyTo,
      'attachment': attachment,
      'is_system': false,
    };

    if (_messagesHasTypeColumn && _messagesHasPayloadColumn) {
      row['message_type'] = effectiveType;
      row['payload_json'] = payload;
      if (effectiveType == 'poll' && message.trim().isEmpty) {
        row['message'] = '';
      }
    } else if (effectiveType == 'poll' && payload != null) {
      row['message'] = _encodeLegacyPollPayload(payload);
    }

    await client.from(_tblMessages).insert(row);

    await _loadMessagesAndUnreadCounts();
    _conversationEventsController.add(groupName);
  }

  static Future<void> forwardMessage({
    required String targetGroupName,
    required String message,
    String? attachment,
  }) async {
    await sendMessage(
      groupName: targetGroupName,
      message: message,
      attachment: attachment,
    );
  }

  static String? resolveGroupNameById(String? groupId) {
    if (groupId == null || groupId.isEmpty) return null;
    return _groupNameById(groupId);
  }

  static Future<List<MenuNotificationItem>> fetchUpcomingMenuItems({
    int limit = 7,
  }) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return const <MenuNotificationItem>[];
    final rows = await client
        .from(_tblMenuItems)
        .select('title, menu_date')
        .order('menu_date', ascending: true)
        .limit(limit);
    final now = DateTime.now();
    final items = <MenuNotificationItem>[];
    for (final row in rows) {
      final title = ((row['title'] as String?) ?? '').trim();
      if (title.isEmpty) continue;
      final parsed = DateTime.tryParse((row['menu_date'] as String?) ?? '');
      if (parsed == null) continue;
      final local = parsed.toLocal();
      if (local.add(const Duration(days: 1)).isBefore(now)) continue;
      items.add(MenuNotificationItem(title: title, menuDate: local));
    }
    return items;
  }

  static Future<void> upsertDevicePushToken({
    required String token,
    required String platform,
    required bool enabled,
  }) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;
    final table = _tblDevicePushTokens;
    if (table == null) return;

    final userId = currentUserId!;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final payload = <String, dynamic>{
      'profile_id': userId,
      'device_token': token,
      'platform': platform,
      'enabled': enabled,
      'last_seen_at': nowIso,
      'updated_at': nowIso,
    };
    try {
      await client
          .from(table)
          .upsert(payload, onConflict: 'profile_id,device_token');
    } catch (_) {
      try {
        await client.from(table).upsert(payload, onConflict: 'device_token');
      } catch (_) {
        // Keep app flow even if push-token table/policy is unavailable.
      }
    }
  }

  static Future<void> disableDevicePushTokensForCurrentUser() async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;
    final table = _tblDevicePushTokens;
    final userId = currentUserId;
    if (table == null || userId == null) return;
    try {
      await client.from(table).update({
        'enabled': false,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('profile_id', userId);
    } catch (_) {
      // Ignore token-disable failures.
    }
  }

  static Future<void> votePollOption({
    required String groupName,
    required String messageId,
    required String optionId,
  }) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;
    final userId = currentUserId;
    if (userId == null || userId.isEmpty) return;

    final selectedColumns = _messagesHasTypeColumn && _messagesHasPayloadColumn
        ? 'id, message, message_type, payload_json'
        : 'id, message';
    final row = await client
        .from(_tblMessages)
        .select(selectedColumns)
        .eq('id', messageId)
        .limit(1)
        .maybeSingle();
    if (row == null) {
      throw Exception('Anket mesajı bulunamadı.');
    }

    final decoded = _decodeMessageFields(row);
    if (decoded.type != 'poll' || decoded.payload == null) {
      throw Exception('Bu mesaj bir anket değil.');
    }

    final payload = Map<String, dynamic>.from(decoded.payload!);
    final optionsRaw = payload['options'];
    if (optionsRaw is! List) {
      throw Exception('Anket seçenekleri okunamadı.');
    }

    var targetFound = false;
    final updatedOptions = <Map<String, dynamic>>[];
    for (final item in optionsRaw) {
      if (item is! Map) continue;
      final option = Map<String, dynamic>.from(item.cast<String, dynamic>());
      final id = (option['id'] as String?) ?? '';
      final voters = ((option['voters'] as List?) ?? const <dynamic>[])
          .whereType<String>()
          .toSet();
      voters.remove(userId);
      if (id == optionId) {
        targetFound = true;
        voters.add(userId);
      }
      option['voters'] = voters.toList(growable: false);
      updatedOptions.add(option);
    }

    if (!targetFound) {
      throw Exception('Seçilen anket seçeneği bulunamadı.');
    }

    payload['options'] = updatedOptions;

    if (_messagesHasTypeColumn && _messagesHasPayloadColumn) {
      await client.from(_tblMessages).update({
        'message': '',
        'message_type': 'poll',
        'payload_json': payload,
      }).eq('id', messageId);
    } else {
      await client
          .from(_tblMessages)
          .update({'message': _encodeLegacyPollPayload(payload)})
          .eq('id', messageId);
    }

    await _loadMessagesAndUnreadCounts();
    _conversationEventsController.add(groupName);
  }

  static Future<void> createDirectMessage({
    required StudentOption target,
    required String initialMessage,
  }) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;
    final userId = currentUserId!;

    final targetProfileId = await _resolveTargetProfileId(target);
    if (targetProfileId == null) {
      throw Exception('Seçilen kullanıcı profil kimliği bulunamadı.');
    }
    if (targetProfileId == userId) {
      throw Exception('Kendine direkt mesaj gönderemezsin.');
    }

    final targetProfile = await client
        .from(_tblProfiles)
        .select('full_name, avatar_path')
        .eq('id', targetProfileId)
        .maybeSingle();
    final directName =
        (targetProfile?['full_name'] as String?)?.trim().isNotEmpty == true
        ? (targetProfile!['full_name'] as String).trim()
        : target.name;
    final directAvatarPath = targetProfile?['avatar_path'] as String?;

    final selfMembershipRows = await client
        .from(_tblGroupMembers)
        .select('group_id')
        .eq('profile_id', userId);
    final selfGroupIds = selfMembershipRows
        .map((row) => row['group_id'] as String?)
        .whereType<String>()
        .toList();

    Map<String, dynamic>? existingGroup;
    if (selfGroupIds.isNotEmpty) {
      final commonRows = await client
          .from(_tblGroupMembers)
          .select('group_id')
          .eq('profile_id', targetProfileId)
          .inFilter('group_id', selfGroupIds);

      final commonGroupIds = commonRows
          .map((row) => row['group_id'] as String?)
          .whereType<String>()
          .toList();

      if (commonGroupIds.isNotEmpty) {
        existingGroup = await client
            .from(_tblGroups)
            .select()
            .eq('is_direct', true)
            .inFilter('id', commonGroupIds)
            .limit(1)
            .maybeSingle();
      }
    }

    if (existingGroup == null && selfGroupIds.isNotEmpty) {
      existingGroup = await client
          .from(_tblGroups)
          .select()
          .eq('is_direct', true)
          .eq('name', directName)
          .inFilter('id', selfGroupIds)
          .limit(1)
          .maybeSingle();
    }

    late final String groupId;
    if (existingGroup == null) {
      final created = await client
          .from(_tblGroups)
          .insert({
            'name': directName,
            'member_count': 'Direkt mesaj',
            'muted': false,
            'color': '#31A8AD',
            'avatar_index': 0,
            'avatar_path':
                directAvatarPath ?? _studentAvatarByNumber[target.number],
            'is_direct': true,
          })
          .select()
          .single();
      groupId = created['id'] as String;

      await client.from(_tblGroupMembers).upsert([
        {'group_id': groupId, 'profile_id': userId, 'role': 'member'},
      ], onConflict: 'group_id,profile_id');
      try {
        await client.from(_tblGroupMembers).upsert([
          {
            'group_id': groupId,
            'profile_id': targetProfileId,
            'role': 'member',
          },
        ], onConflict: 'group_id,profile_id');
      } catch (_) {
        // Some RLS policies allow only own membership insert.
      }
    } else {
      groupId = existingGroup['id'] as String;
      try {
        await client
            .from(_tblGroups)
            .update({
              'name': directName,
              'avatar_path':
                  directAvatarPath ?? _studentAvatarByNumber[target.number],
            })
            .eq('id', groupId);
      } catch (_) {
        // Ignore direct conversation metadata sync errors.
      }
      await client.from(_tblGroupMembers).upsert([
        {'group_id': groupId, 'profile_id': userId, 'role': 'member'},
      ], onConflict: 'group_id,profile_id');
      try {
        await client.from(_tblGroupMembers).upsert([
          {
            'group_id': groupId,
            'profile_id': targetProfileId,
            'role': 'member',
          },
        ], onConflict: 'group_id,profile_id');
      } catch (_) {
        // Some RLS policies allow only own membership insert.
      }
    }

    await client.from(_tblMessages).insert({
      'group_id': groupId,
      'sender_profile_id': userId,
      'message': initialMessage,
      'time_label': DateTime.now().toIso8601String(),
      'is_me': true,
      'is_system': false,
    });

    await refreshMessagesData();
    _conversationEventsController.add(directName);
  }

  static Future<String?> _resolveTargetProfileId(StudentOption target) async {
    await ensureStudentsDataLoaded();

    final cached = _studentIdByNumber[target.number];
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }

    try {
      final byStudentNumber = await client
          .from(_tblProfiles)
          .select('id, student_number, full_name, avatar_path')
          .eq('student_number', target.number)
          .limit(1)
          .maybeSingle();
      final id = byStudentNumber?['id'] as String?;
      if (id != null && id.isNotEmpty) {
        _studentIdByNumber[target.number] = id;
        final avatar = byStudentNumber?['avatar_path'] as String?;
        if (avatar != null && avatar.isNotEmpty) {
          _studentAvatarByNumber[target.number] = avatar;
        }
        _profileNameById[id] =
            (byStudentNumber?['full_name'] as String?) ?? target.name;
        return id;
      }
    } catch (_) {
      // Continue with name fallback.
    }

    try {
      final byName = await client
          .from(_tblProfiles)
          .select('id, student_number, full_name, avatar_path')
          .eq('full_name', target.name)
          .limit(1)
          .maybeSingle();
      final id = byName?['id'] as String?;
      if (id != null && id.isNotEmpty) {
        final resolvedNumber =
            (byName?['student_number'] as String?)?.trim() ?? target.number;
        _studentIdByNumber[resolvedNumber] = id;
        _studentIdByNumber[target.number] = id;
        final avatar = byName?['avatar_path'] as String?;
        if (avatar != null && avatar.isNotEmpty) {
          _studentAvatarByNumber[resolvedNumber] = avatar;
          _studentAvatarByNumber[target.number] = avatar;
        }
        _profileNameById[id] = (byName?['full_name'] as String?) ?? target.name;
        return id;
      }
    } catch (_) {
      // Return null; caller will surface error.
    }

    return null;
  }

  static Future<void> createGroup({
    required String name,
    required String topic,
    required int avatarIndex,
    required List<StudentOption> members,
    String? avatarPath,
  }) async {
    await _ensureTableNamesResolved();
    if (!isAuthenticated) return;

    // Öğrenci verilerini yükle (student ID mapping için gerekli)
    await ensureStudentsDataLoaded();

    final userId = currentUserId!;
    final payload = <String, dynamic>{
      'name': name,
      'member_count': '${members.length + 1} üye',
      'muted': false,
      'color': '#31A8AD',
      'avatar_index': avatarIndex,
      'is_direct': false,
      if (avatarPath != null && avatarPath.isNotEmpty)
        'avatar_path': avatarPath,
    };

    Map<String, dynamic> created;
    try {
      created = await client.from(_tblGroups).insert(payload).select().single();
    } catch (_) {
      payload.remove('avatar_path');
      created = await client.from(_tblGroups).insert(payload).select().single();
    }

    final groupId = created['id'] as String;

    // Önce her üye için profile ID'yi resolve et
    final resolvedMembers = <Map<String, dynamic>>[];
    for (final member in members) {
      print('🔍 Resolving member: ${member.name} (${member.number})');
      final memberId = await _resolveProfileIdForStudent(member);
      if (memberId != null && memberId.isNotEmpty) {
        print('✅ Resolved to profile ID: $memberId');
        resolvedMembers.add({
          'group_id': groupId,
          'profile_id': memberId,
          'role': 'member',
        });
      } else {
        print('❌ Could not resolve member: ${member.name}');
      }
    }

    final allMembers = <Map<String, dynamic>>[
      {'group_id': groupId, 'profile_id': userId, 'role': 'owner'},
      ...resolvedMembers,
    ];

    // Owner'ı ekle
    await client.from(_tblGroupMembers).upsert([
      {'group_id': groupId, 'profile_id': userId, 'role': 'owner'},
    ], onConflict: 'group_id,profile_id');

    // Diğer üyeleri ekle
    for (final member in allMembers.skip(1)) {
      try {
        await client.from(_tblGroupMembers).upsert([
          member,
        ], onConflict: 'group_id,profile_id');
      } catch (e) {
        print('Üye eklenemedi: ${member['profile_id']}, hata: $e');
      }
    }

    await client.from(_tblMessages).insert({
      'group_id': groupId,
      'sender_profile_id': userId,
      'message': topic.isEmpty
          ? 'Yeni grup oluşturuldu.'
          : '$topic oluşturuldu.',
      'time_label': DateTime.now().toIso8601String(),
      'is_me': false,
      'is_system': true,
    });

    // Üyeleri yükle
    await loadMembersForGroup(name);
    print('✅ Grup oluşturuldu: $name, ${resolvedMembers.length + 1} üye');

    await refreshMessagesData();
    _conversationEventsController.add(name);
  }

  static Future<void> _loadCourses() async {
    final rows = await client
        .from(_tblCourses)
        .select()
        .order('title', ascending: true);

    _courseRowsById
      ..clear()
      ..addEntries(
        rows
            .where((row) => row['id'] != null)
            .map((row) => MapEntry(row['id'] as String, row)),
      );

    final courseTitles = rows
        .map((row) => (row['title'] as String?)?.trim())
        .whereType<String>()
        .where((title) => title.isNotEmpty)
        .toList();

    MockData.setCourses(courseTitles);
  }

  static Future<void> _loadSchedules() async {
    final userId = currentUserId;
    if (userId == null) return;

    if (_courseRowsById.isEmpty) {
      await _safeLoad(_loadCourses);
    }
    final coursesById = Map<String, Map<String, dynamic>>.from(_courseRowsById);

    final rows = await client
        .from(_tblScheduleItems)
        .select()
        .eq('profile_id', userId)
        .order('created_at', ascending: true);

    final schedules = rows.map((row) {
      final course = coursesById[row['course_id'] as String? ?? ''];
      final time =
          (row['time_label'] as String?) ??
          (row['day_label'] as String?) ??
          '-';
      return ScheduleItem(
        course: (course?['title'] as String?) ?? 'Ders',
        time: time,
        location: (row['location'] as String?) ?? '-',
        instructor: (course?['instructor'] as String?) ?? '-',
        color: colorFromJson(row['color'] ?? '#31A8AD'),
        badge: (row['badge'] as String?) ?? 'Program',
        credit: (course?['credit'] as String?) ?? '-',
        ects: (course?['ects'] as String?) ?? '-',
        examSummary: (row['exam_summary'] as String?) ?? '-',
        letter: (row['letter'] as String?) ?? '-',
        startsAt: DateTime.tryParse((row['starts_at'] as String?) ?? ''),
      );
    }).toList();

    MockData.setSchedules(schedules);
  }

  static Future<void> _loadAssignments() async {
    final userId = currentUserId;
    if (userId == null) return;

    if (_courseRowsById.isEmpty) {
      await _safeLoad(_loadCourses);
    }
    final courseRows = _courseRowsById.values;
    final courseTitleById = <String, String>{
      for (final row in courseRows)
        if (row['id'] != null)
          row['id'] as String: (row['title'] as String?) ?? 'Ders',
    };

    final rows = await client
        .from(_tblAssignments)
        .select()
        .eq('profile_id', userId)
        .order('created_at', ascending: false);

    final assignments = rows.map((row) {
      final deadlineRaw = row['deadline'] as String?;
      final deadline = _formatDate(deadlineRaw);
      final isCompleted = (row['is_completed'] as bool?) ?? false;
      final isOverdue = (row['is_overdue'] as bool?) ?? false;
      return AssignmentItem(
        title: (row['title'] as String?) ?? 'Ödev',
        course: courseTitleById[row['course_id'] as String? ?? ''] ?? 'Ders',
        description: (row['description'] as String?) ?? '-',
        deadline: deadline,
        timeLeft: _timeLeft(deadlineRaw, isCompleted: isCompleted),
        status: (row['status'] as String?) ?? 'Aktif',
        documentInfo: row['document_info'] as String?,
        submissionNote: row['submission_note'] as String?,
        isCompleted: isCompleted,
        isOverdue: isOverdue,
        deadlineAt: DateTime.tryParse(deadlineRaw ?? ''),
      );
    }).toList();

    MockData.setAssignments(assignments);
  }

  static Future<void> _loadAnnouncements() async {
    final rows = await client
        .from(_tblAnnouncements)
        .select()
        .order('published_at', ascending: false);

    final announcements = rows.map((row) {
      final published = row['published_at'] as String?;
      return AnnouncementItem(
        title: (row['title'] as String?) ?? 'Duyuru',
        description: (row['description'] as String?) ?? '-',
        scope: scopeTypeFromString((row['scope'] as String?) ?? 'universite'),
        date: _timeAgo(published),
        isNew: (row['is_new'] as bool?) ?? false,
        publishedAt: DateTime.tryParse((published ?? '').trim()),
      );
    }).toList();

    MockData.setAnnouncements(announcements);
  }

  static Future<void> _loadCalendarEvents() async {
    final rows = await client
        .from(_tblCalendarEvents)
        .select()
        .order('created_at', ascending: false);

    final events = rows
        .map(
          (row) => CalendarEvent(
            title: (row['title'] as String?) ?? 'Takvim Etkinliği',
            range: (row['range_label'] as String?) ?? '-',
            color: colorFromJson(row['color'] ?? '#31A8AD'),
            startsAt: DateTime.tryParse((row['starts_at'] as String?) ?? ''),
            endsAt: DateTime.tryParse((row['ends_at'] as String?) ?? ''),
            eventType: (row['event_type'] as String?)?.trim(),
          ),
        )
        .toList();

    MockData.setCalendarEvents(events);
  }

  static Future<void> _loadStudents() async {
    final rows = await client.from(_tblProfiles).select();
    _studentIdByNumber.clear();
    _studentAvatarByNumber.clear();
    _profileNameById.clear();
    final students = rows.map((row) {
      final rawStudentNumber = (row['student_number'] as String?)?.trim();
      final profileId = row['id'] as String?;
      final studentNumber =
          (rawStudentNumber != null && rawStudentNumber.isNotEmpty)
          ? rawStudentNumber
          : (profileId ?? '-');
      if (profileId != null) {
        _studentIdByNumber[studentNumber] = profileId;
      }
      final avatarPath = row['avatar_path'] as String?;
      if (avatarPath != null && avatarPath.isNotEmpty) {
        _studentAvatarByNumber[studentNumber] = avatarPath;
      }
      if (profileId != null) {
        _profileNameById[profileId] =
            (row['full_name'] as String?) ??
            (row['student_number'] as String?) ??
            'Öğrenci';
      }
      return StudentOption(
        profileId: profileId,
        name:
            (row['full_name'] as String?) ??
            (row['student_number'] as String?) ??
            'Öğrenci',
        number: studentNumber,
        role: (row['role'] as String?) ?? 'Öğrenci',
        avatarPath: avatarPath,
      );
    }).toList();

    MockData.setStudents(students);
  }

  static Future<void> _loadGroupsAndMembers() async {
    final userId = currentUserId;
    if (userId == null) return;

    await _loadHiddenConversationRows();

    _groupIdByName.clear();

    final memberRows = await client
        .from(_tblGroupMembers)
        .select('group_id, role')
        .eq('profile_id', userId);

    final groupIds = memberRows
        .map((row) => row['group_id'] as String?)
        .whereType<String>()
        .toList();
    if (groupIds.isEmpty) {
      MockData.setGroups(MockData.leftConversationGroups.values);
      MockData.setGroupMembers(const <String, List<StudentOption>>{});
      for (final entry in MockData.leftConversationGroups.entries) {
        MockData.groupMembers[entry.key] = <StudentOption>[];
      }
      return;
    }

    final groupRows = await client
        .from(_tblGroups)
        .select()
        .inFilter('id', groupIds)
        .order('created_at', ascending: false);

    final groupsById = <String, GroupItem>{};
    for (final row in groupRows) {
      final name = (row['name'] as String?) ?? 'Grup';
      final id = row['id'] as String;
      final isDirect = (row['is_direct'] as bool?) ?? false;

      groupsById[id] = GroupItem(
        id: id,
        name: name,
        memberCount: (row['member_count'] as String?) ?? 'Üye yok',
        muted: (row['muted'] as bool?) ?? false,
        color: colorFromJson(row['color'] ?? '#31A8AD'),
        avatarIndex: (row['avatar_index'] as int?) ?? 0,
        isDirect: isDirect,
        mutedUntil: row['muted_until'] as String?,
        avatarPath: row['avatar_path'] as String?,
      );
    }

    final groupMemberRows = await client
        .from(_tblGroupMembers)
        .select('group_id, profile_id, role')
        .inFilter('group_id', groupIds);

    final profileIds = groupMemberRows
        .map((row) => row['profile_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final profileRows = profileIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await client
              .from(_tblProfiles)
              .select('id, full_name, role, student_number, avatar_path')
              .inFilter('id', profileIds);
    final profileById = <String, Map<String, dynamic>>{
      for (final row in profileRows)
        if (row['id'] != null) row['id'] as String: row,
    };

    final memberIdsByGroupId = <String, List<String>>{};
    for (final row in groupMemberRows) {
      final groupId = row['group_id'] as String?;
      final profileId = row['profile_id'] as String?;
      if (groupId == null || profileId == null) continue;
      memberIdsByGroupId.putIfAbsent(groupId, () => <String>[]).add(profileId);
    }

    final finalizedGroups = <GroupItem>[];
    final seenDirectNames = <String>{};
    _groupIdByName.clear();
    for (final group in groupsById.values) {
      if (group.id != null && _hiddenConversationAtByGroupId.containsKey(group.id)) {
        continue;
      }

      var displayName = group.name;
      var displayAvatar = group.avatarPath;

      if (group.isDirect) {
        final participantIds =
            (memberIdsByGroupId[group.id] ?? const <String>[])
                .where((id) => id != userId)
                .toList();
        if (participantIds.isNotEmpty) {
          final peerProfile = profileById[participantIds.first];
          final peerName = (peerProfile?['full_name'] as String?)?.trim() ?? '';
          if (peerName.isNotEmpty) {
            displayName = peerName;
          }
          final peerAvatar = peerProfile?['avatar_path'] as String?;
          if (peerAvatar != null && peerAvatar.isNotEmpty) {
            displayAvatar = peerAvatar;
          }
        }

        if (seenDirectNames.contains(displayName)) {
          continue;
        }
        seenDirectNames.add(displayName);
      }

      final adjustedGroup = group.copyWith(
        name: displayName,
        avatarPath: displayAvatar,
      );
      finalizedGroups.add(adjustedGroup);
      if (adjustedGroup.id != null) {
        _groupIdByName[adjustedGroup.name] = adjustedGroup.id!;
      }
    }

    final mergedGroups = <GroupItem>[...finalizedGroups];
    for (final left in MockData.leftConversationGroups.values) {
      final exists = mergedGroups.any((item) => item.name == left.name);
      if (!exists) mergedGroups.add(left);
    }
    MockData.setGroups(mergedGroups);

    final membersByGroup = <String, List<StudentOption>>{};
    final groupNameById = <String, String>{
      for (final entry in _groupIdByName.entries) entry.value: entry.key,
    };
    for (final row in groupMemberRows) {
      final groupId = row['group_id'] as String?;
      final profile = profileById[row['profile_id'] as String? ?? ''];
      if (groupId == null || profile == null) continue;
      final name = groupNameById[groupId] ?? '';
      if (name.isEmpty) continue;
      final member = StudentOption(
        profileId: profile['id'] as String?,
        name: (profile['full_name'] as String?) ?? 'Öğrenci',
        number: (profile['student_number'] as String?) ?? '-',
        role: (profile['role'] as String?) ?? 'Öğrenci',
        avatarPath: profile['avatar_path'] as String?,
        membershipRole: _normalizedMembershipRole(row['role'] as String?),
      );
      membersByGroup.putIfAbsent(name, () => <StudentOption>[]).add(member);
    }

    for (final leftName in MockData.leftConversationGroups.keys) {
      membersByGroup.putIfAbsent(leftName, () => <StudentOption>[]);
    }

    MockData.setGroupMembers(membersByGroup);
  }

  static Future<void> _loadMessagesAndUnreadCounts() async {
    if (_groupIdByName.isEmpty || currentUserId == null) {
      MockData.setConversationMessages(
        Map<String, List<ChatMessage>>.from(MockData.leftConversationMessages),
      );
      MockData.setUnreadConversationCounts(const <String, int>{});
      for (final leftName in MockData.leftConversationGroups.keys) {
        MockData.unreadConversationCounts[leftName] = 0;
      }
      return;
    }

    await _loadHiddenConversationRows();

    final groupIds = _groupIdByName.values.toList();

    final messageRows = await client
        .from(_tblMessages)
        .select(_messageSelectColumns())
        .inFilter('group_id', groupIds)
        .order('created_at', ascending: true);

    final senderIds = messageRows
        .map((row) => row['sender_profile_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final senderRows = senderIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await client
              .from(_tblProfiles)
              .select('id, full_name, avatar_path')
              .inFilter('id', senderIds);
    final senderNameById = <String, String>{
      for (final row in senderRows)
        if (row['id'] != null)
          row['id'] as String: (row['full_name'] as String?) ?? 'Öğrenci',
    };
    final senderAvatarById = <String, String>{
      for (final row in senderRows)
        if (row['id'] != null && (row['avatar_path'] as String?) != null)
          row['id'] as String: (row['avatar_path'] as String).trim(),
    };

    final messagesByGroup = <String, List<ChatMessage>>{};
    final lastActivityByGroup = <String, int>{};
    final lastMessageByGroup = <String, String>{};
    final groupNameById = <String, String>{
      for (final entry in _groupIdByName.entries) entry.value: entry.key,
    };
    final hiddenByGroupId = Map<String, int>.from(_hiddenConversationAtByGroupId);
    for (final entry in MockData.deletedConversationAt.entries) {
      final groupId = _groupIdByName[entry.key];
      if (groupId == null) continue;
      final existing = hiddenByGroupId[groupId] ?? 0;
      if (entry.value > existing) {
        hiddenByGroupId[groupId] = entry.value;
      }
    }
    for (final row in messageRows) {
      final groupId = row['group_id'] as String?;
      if (groupId == null) continue;
      final groupName = groupNameById[groupId] ?? '';
      if (groupName.isEmpty) continue;

      final createdAt = DateTime.tryParse((row['created_at'] as String?) ?? '');
      final cutoffMs = hiddenByGroupId[groupId] ?? 0;
      if (cutoffMs > 0 && createdAt != null) {
        if (createdAt.millisecondsSinceEpoch <= cutoffMs) {
          continue;
        }
      }

      final senderName =
          senderNameById[row['sender_profile_id'] as String? ?? ''] ??
          ((row['sender_profile_id'] as String?) == currentUserId
              ? MockData.student.name
              : 'Öğrenci');

      final message = _chatMessageFromRow(
        row,
        senderName: senderName,
        senderAvatarPath:
            senderAvatarById[row['sender_profile_id'] as String? ?? ''],
      );

      final hiddenMessageIds =
          MockData.hiddenMessageIdsByConversation[groupName];
      if (hiddenMessageIds != null &&
          hiddenMessageIds.isNotEmpty &&
          message.id != null &&
          hiddenMessageIds.contains(message.id!)) {
        continue;
      }

      messagesByGroup
          .putIfAbsent(groupName, () => <ChatMessage>[])
          .add(message);
      lastMessageByGroup[groupName] = _conversationPreviewText(message);

      if (createdAt != null) {
        final ms = createdAt.millisecondsSinceEpoch;
        if (ms > (lastActivityByGroup[groupName] ?? 0)) {
          lastActivityByGroup[groupName] = ms;
        }
      }
    }

    MockData.setConversationMessages(messagesByGroup);
    MockData.setConversationLastActivity(lastActivityByGroup);
    MockData.setConversationLastMessage(lastMessageByGroup);

    for (final entry in MockData.leftConversationMessages.entries) {
      messagesByGroup[entry.key] = List<ChatMessage>.from(entry.value);
      if (entry.value.isNotEmpty) {
        lastMessageByGroup[entry.key] = _conversationPreviewText(entry.value.last);
        final createdAt = entry.value.last.createdAt;
        if (createdAt != null) {
          lastActivityByGroup[entry.key] = createdAt.millisecondsSinceEpoch;
        }
      }
    }

    MockData.setConversationMessages(messagesByGroup);
    MockData.setConversationLastActivity(lastActivityByGroup);
    MockData.setConversationLastMessage(lastMessageByGroup);

    final now = DateTime.now();
    for (final groupName in messagesByGroup.keys) {
      _conversationLastFetchAt[groupName] = now;
    }

    final toHide = <String>[];
    hiddenByGroupId.forEach((groupId, hiddenAt) {
      final name = groupNameById[groupId];
      if (name == null || name.isEmpty) return;
      final latest = lastActivityByGroup[name] ?? 0;
      if (latest > hiddenAt) {
        return;
      }
      toHide.add(name);
      MockData.deletedConversationAt[name] = hiddenAt;
    });

    for (final name in toHide) {
      MockData.groups.removeWhere((group) => group.name == name);
      MockData.groupMembers.remove(name);
      MockData.conversationMessages.remove(name);
      MockData.unreadConversationCounts.remove(name);
      MockData.conversationPinned.remove(name);
      MockData.conversationLastActivity.remove(name);
      MockData.conversationLastMessage.remove(name);
    }

    final unreadRows = await client
        .from(_tblUnreadCounts)
        .select('group_id, unread_count')
        .eq('profile_id', currentUserId!);

    final unreadByName = <String, int>{};
    for (final row in unreadRows) {
      final groupId = row['group_id'] as String?;
      if (groupId == null) continue;
      final groupName = groupNameById[groupId] ?? '';
      if (groupName.isNotEmpty) {
        if (MockData.leftConversationGroups.containsKey(groupName)) {
          unreadByName[groupName] = 0;
          continue;
        }
        if (toHide.contains(groupName)) continue;
        unreadByName[groupName] = (row['unread_count'] as int?) ?? 0;
      }
    }

    for (final leftName in MockData.leftConversationGroups.keys) {
      unreadByName[leftName] = 0;
    }
    MockData.setUnreadConversationCounts(unreadByName);
  }

  static Future<void> _loadHiddenConversationRows() async {
    if (_tblHiddenConversations == null || currentUserId == null) {
      _hiddenConversationAtByGroupId.clear();
      return;
    }

    try {
      final rows = await client
          .from(_tblHiddenConversations!)
          .select('group_id, hidden_at')
          .eq('profile_id', currentUserId!);

      _hiddenConversationAtByGroupId
        ..clear()
        ..addEntries(
          rows
              .map((row) {
                final groupId = row['group_id'] as String?;
                if (groupId == null || groupId.isEmpty) {
                  return const MapEntry<String, int>('', 0);
                }
                final hiddenAt =
                    DateTime.tryParse(
                      (row['hidden_at'] as String?) ?? '',
                    )?.toLocal().millisecondsSinceEpoch ??
                    0;
                return MapEntry(groupId, hiddenAt);
              })
              .where((entry) => entry.key.isNotEmpty && entry.value > 0),
        );
    } catch (_) {
      // If table/policy is missing, keep in-memory fallback behavior.
      _tblHiddenConversations = null;
      _hiddenConversationAtByGroupId.clear();
    }
  }

  static Future<void> _loadMenuItems() async {
    final rows = await client
        .from(_tblMenuItems)
        .select('title')
        .order('menu_date', ascending: false);

    final items = rows
        .map((row) => (row['title'] as String?)?.trim())
        .whereType<String>()
        .where((title) => title.isNotEmpty)
        .toList();

    MockData.setMenuItems(items);
  }

  static String _formatDate(String? isoDate) {
    if (isoDate == null) return '-';
    final date = DateTime.tryParse(isoDate)?.toLocal();
    if (date == null) return '-';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  static String _formatTime(String? isoDate) {
    final date = DateTime.tryParse(isoDate ?? '')?.toLocal();
    if (date == null) return '-';
    final h = date.hour.toString().padLeft(2, '0');
    final m = date.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static String _timeAgo(String? isoDate) {
    final date = DateTime.tryParse(isoDate ?? '')?.toLocal();
    if (date == null) return 'Bugün';
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} saat önce';
    return '${diff.inDays} gün önce';
  }

  static String _timeLeft(String? isoDate, {required bool isCompleted}) {
    if (isCompleted) return 'Tamamlandı';
    final date = DateTime.tryParse(isoDate ?? '')?.toLocal();
    if (date == null) return 'Tarih yok';
    final diff = date.difference(DateTime.now());
    if (diff.isNegative) return 'Gecikti';
    if (diff.inHours < 24) return '${diff.inHours} saat';
    return '${diff.inDays} gün';
  }

  static String _messageSelectColumns() {
    final base =
        'id, group_id, sender_profile_id, message, time_label, is_me, reply_to, attachment, is_system, created_at';
    if (_messagesHasTypeColumn && _messagesHasPayloadColumn) {
      return '$base, message_type, payload_json';
    }
    return base;
  }

  static ({String text, String type, Map<String, dynamic>? payload})
  _decodeMessageFields(Map<String, dynamic> row) {
    var text = (row['message'] as String?) ?? '';
    var type = 'text';
    Map<String, dynamic>? payload;

    if (_messagesHasTypeColumn && _messagesHasPayloadColumn) {
      final rawType = (row['message_type'] as String?)?.trim();
      if (rawType != null && rawType.isNotEmpty) type = rawType;
      payload = (row['payload_json'] as Map?)?.cast<String, dynamic>();
      return (text: text, type: type, payload: payload);
    }

    if (text.startsWith(_legacyPollPrefix)) {
      final encoded = text.substring(_legacyPollPrefix.length);
      try {
        final decoded = jsonDecode(encoded);
        if (decoded is Map<String, dynamic>) {
          payload = decoded;
          type = 'poll';
          text = '';
        } else if (decoded is Map) {
          payload = decoded.cast<String, dynamic>();
          type = 'poll';
          text = '';
        }
      } catch (_) {
        // Keep legacy text fallback.
      }
    }

    return (text: text, type: type, payload: payload);
  }

  static String _encodeLegacyPollPayload(Map<String, dynamic> payload) {
    return '$_legacyPollPrefix${jsonEncode(payload)}';
  }

  static String _conversationPreviewText(ChatMessage message) {
    if (message.messageType == 'poll') {
      final question = (message.payload?['question'] as String?)?.trim() ?? '';
      if (question.isNotEmpty) return 'Anket: $question';
      return 'Anket';
    }
    return message.message.isEmpty ? 'Ek dosya' : message.message;
  }

  static ChatMessage _chatMessageFromRow(
    Map<String, dynamic> row, {
    required String senderName,
    required String? senderAvatarPath,
  }) {
    final decoded = _decodeMessageFields(row);
    return ChatMessage(
      id: row['id'] as String?,
      senderProfileId: row['sender_profile_id'] as String?,
      senderAvatarPath: senderAvatarPath,
      sender: senderName,
      message: decoded.text,
      time: _formatTime(row['time_label'] as String?),
      isMe: (row['sender_profile_id'] as String?) == currentUserId,
      replyTo: row['reply_to'] as String?,
      attachment: row['attachment'] as String?,
      messageType: decoded.type,
      payload: decoded.payload,
      isSystem: (row['is_system'] as bool?) ?? false,
      createdAt: DateTime.tryParse((row['created_at'] as String?) ?? ''),
      sendStatus: ChatSendStatus.sent,
    );
  }

  static Future<void> _ensureTableNamesResolved() async {
    if (_tableNamesResolved) return;

    _tblProfiles = await _pickExistingTable('profiles', 'profiller');
    _tblCourses = await _pickExistingTable('courses', 'dersler');
    _tblScheduleItems = await _pickExistingTable(
      'schedule_items',
      'ders_programi',
    );
    _tblAssignments = await _pickExistingTable('assignments', 'odevler');
    _tblAnnouncements = await _pickExistingTable('announcements', 'duyurular');
    _tblCalendarEvents = await _pickExistingTable(
      'calendar_events',
      'akademik_takvim',
    );
    _tblGroups = await _pickExistingTable('groups', 'gruplar');
    _tblGroupMembers = await _pickExistingTable(
      'group_members',
      'grup_uyeleri',
    );
    _tblMessages = await _pickExistingTable('messages', 'mesajlar');
    _tblUnreadCounts = await _pickExistingTable(
      'unread_conversation_counts',
      'okunmayan_mesaj_sayilari',
    );
    _tblHiddenConversations = await _pickExistingOptionalTable(
      'hidden_conversations',
      'gizlenen_konusmalar',
      probeColumn: 'group_id',
    );
    _tblDevicePushTokens = await _pickExistingOptionalTable(
      'device_push_tokens',
      'cihaz_push_tokenlari',
      probeColumn: 'device_token',
    );
    _tblMenuItems = await _pickExistingTable('menu_items', 'menu_ogeleri');
    await _detectMessageExtendedColumns();

    _tableNamesResolved = true;
  }

  static Future<void> _detectMessageExtendedColumns() async {
    _messagesHasTypeColumn = false;
    _messagesHasPayloadColumn = false;
    try {
      final rows = await client
          .from('information_schema.columns')
          .select('column_name')
          .eq('table_schema', 'public')
          .eq('table_name', _tblMessages)
          .inFilter('column_name', <String>['message_type', 'payload_json']);
      for (final row in rows) {
        final name = (row['column_name'] as String?)?.trim();
        if (name == 'message_type') _messagesHasTypeColumn = true;
        if (name == 'payload_json') _messagesHasPayloadColumn = true;
      }
    } catch (_) {
      // Keep legacy message format if schema metadata is unavailable.
    }
  }

  static Future<String> _pickExistingTable(
    String preferred,
    String fallback,
  ) async {
    try {
      await client.from(preferred).select('id').limit(1);
      return preferred;
    } catch (_) {
      return fallback;
    }
  }

  static Future<String?> _pickExistingOptionalTable(
    String preferred,
    String fallback,
    {required String probeColumn}
  ) async {
    try {
      await client.from(preferred).select(probeColumn).limit(1);
      return preferred;
    } catch (_) {
      try {
        await client.from(fallback).select(probeColumn).limit(1);
        return fallback;
      } catch (_) {
        return null;
      }
    }
  }
}
