import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:app_settings/app_settings.dart';
import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/mock_data.dart';
import '../../core/data/repository_provider.dart';
import '../../core/media/media_cache_service.dart';
import '../../core/models/mock_models.dart';
import '../../core/notifications/active_conversation_service.dart';
import '../../core/supabase/supabase_service.dart';
import '../../theme/colors.dart';
import '../../widgets/campus_scaffold.dart';
import '../../widgets/floating_icon_button.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/tag_badge.dart';
import '../profile/public_profile_page.dart';
import 'group_info_page.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.group});

  final GroupItem group;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  final TextEditingController messageController = TextEditingController();
  final FocusNode _composerFocusNode = FocusNode();
  final ScrollController scrollController = ScrollController();
  late List<ChatMessage> messages;
  StreamSubscription<String>? _conversationSubscription;
  StreamSubscription<List<Map<String, dynamic>>>?
  _activeMessageRowsSubscription;
  StreamSubscription<List<Map<String, dynamic>>>?
  _activeUnreadRowsSubscription;
  RealtimeChannel? _activeConversationRealtimeChannel;
  String? _activeGroupId;
  String? replyTo;
  String? pendingAttachment;
  int? pendingAttachmentBytes;
  bool _showJumpToBottom = false;
  bool _showAttachmentTray = false;
  bool? _lastOutgoingReadByPeer;
  bool _useInstantBottomScroll = true;
  bool _bottomScrollQueued = false;
  bool _queuedScrollAnimated = true;
  bool _autoScrollAnimating = false;
  bool _programmaticScrollInFlight = false;
  bool _initialBottomPinActive = true;
  Timer? _initialBottomPinTimer;
  Timer? _pollingTimer;
  Timer? _activeConversationRealtimeReconnectTimer;
  bool _activeConversationRealtimeConnecting = false;
  bool _activeConversationRealtimeSubscribed = false;
  bool _activeConversationRefreshInFlight = false;
  bool _activeConversationRefreshQueued = false;
  int _lastRealtimeServerCount = -1;
  String _lastRealtimeServerTail = '';
  final Map<String, String> _messageReactions = <String, String>{};
  final Set<String> _pollVoteInFlight = <String>{};

  List<String> _conversationImageAttachments() {
    final seen = <String>{};
    final images = <String>[];
    for (final message in messages) {
      final raw = message.attachment;
      if (raw == null || !_isImageAttachment(raw)) continue;
      if (seen.add(raw)) {
        images.add(raw);
      }
    }
    return images;
  }

  String _messageReactionKey(ChatMessage message) {
    return message.id ??
        message.localTempId ??
        [
          message.senderProfileId ?? '',
          message.sender,
          message.message,
          message.attachment ?? '',
          message.createdAt?.toIso8601String() ?? message.time,
        ].join('|');
  }

  String? _reactionFor(ChatMessage message) {
    return _messageReactions[_messageReactionKey(message)];
  }

  String _stablePayloadSignature(Map<String, dynamic>? payload) {
    if (payload == null || payload.isEmpty) return '{}';
    return _stableJson(payload);
  }

  String _stableJson(Object? value) {
    if (value is Map) {
      final entries = value.entries.toList()
        ..sort((a, b) => a.key.toString().compareTo(b.key.toString()));
      return '{${entries.map((entry) => '${jsonEncode(entry.key.toString())}:${_stableJson(entry.value)}').join(',')}}';
    }
    if (value is List) {
      return '[${value.map(_stableJson).join(',')}]';
    }
    return jsonEncode(value);
  }

  GroupItem get _currentGroup {
    for (final group in appRepository.groups) {
      if (group.name == widget.group.name) return group;
    }
    return widget.group;
  }

  bool get _isReadOnlyConversation => _currentGroup.isReadOnly;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ActiveConversationService.setActive(widget.group.name);
    _reloadMessagesFromRepository();
    unawaited(_prefetchConversationAttachments());
    scrollController.addListener(_onScroll);
    appRepository.unreadConversationCounts[widget.group.name] = 0;
    unawaited(SupabaseService.markConversationRead(widget.group.name));
    unawaited(_bindRealtime());
    unawaited(_refreshFromDatabase(force: true));
    _initialBottomPinTimer = Timer(const Duration(milliseconds: 1800), () {
      _initialBottomPinActive = false;
    });
    _startPolling();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToBottom(animated: false),
    );
  }

  Future<void> _bindRealtime() async {
    await SupabaseService.ensureConversationRealtime();
    await _bindActiveConversationRealtime();
    _conversationSubscription = SupabaseService.conversationEvents.listen((
      name,
    ) {
      // Active conversation messages are handled by dedicated group_id stream.
      // Keep global bus only as fallback for full reconnect events.
      if (name != '*') return;
      unawaited(_refreshFromDatabase(keepScrollPosition: true, force: true));
    });
  }

  Future<void> _bindActiveConversationRealtime() async {
    await _activeMessageRowsSubscription?.cancel();
    await _activeUnreadRowsSubscription?.cancel();
    _activeConversationRealtimeReconnectTimer?.cancel();
    _activeGroupId = await SupabaseService.resolveConversationGroupId(
      widget.group.name,
    );
    final groupId = _activeGroupId;
    if (groupId == null || groupId.isEmpty) {
      _scheduleActiveConversationRealtimeReconnect();
      return;
    }

    // Stream-based subscription KALDIRILDI - PostgresChanges kullanıyoruz
    print('🔌 Realtime subscription başlatılıyor: $groupId');

    unawaited(_ensureActiveConversationRealtimeChannel(groupId));
  }

  Future<void> _ensureActiveConversationRealtimeChannel(String groupId) async {
    if (!mounted) return;
    if (_activeConversationRealtimeConnecting) return;

    final existing = _activeConversationRealtimeChannel;
    if (existing != null) {
      final channels = SupabaseService.client.getChannels();
      if (channels.contains(existing) && _activeConversationRealtimeSubscribed) {
        return;
      }
      try {
        await SupabaseService.client.removeChannel(existing);
      } catch (_) {
        // Ignore cleanup errors.
      }
      _activeConversationRealtimeChannel = null;
      _activeConversationRealtimeSubscribed = false;
    }

    _activeConversationRealtimeConnecting = true;
    try {
      final channel = SupabaseService.client.channel(
        'active-chat-$groupId-${DateTime.now().millisecondsSinceEpoch}',
      );
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: SupabaseService.messagesTableName,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'group_id',
              value: groupId,
            ),
            callback: (payload) {
              print('📨 Realtime mesaj event: ${payload.eventType}');
              _onActiveConversationTableEvent(
                table: SupabaseService.messagesTableName,
                payload: payload,
              );
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: SupabaseService.unreadCountsTableName,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'group_id',
              value: groupId,
            ),
            callback: (payload) {
              print('📊 Realtime unread event: ${payload.eventType}');
              _onActiveConversationTableEvent(
                table: SupabaseService.unreadCountsTableName,
                payload: payload,
              );
            },
          )
          .subscribe((status, [error]) {
            print('🔌 Realtime status: $status');
            _onActiveConversationRealtimeStatus(status: status, error: error);
          });
      _activeConversationRealtimeChannel = channel;
    } finally {
      _activeConversationRealtimeConnecting = false;
    }
  }

  void _onActiveConversationTableEvent({
    required String table,
    required PostgresChangePayload payload,
  }) {
    if (!mounted) return;
    final dynamic raw = payload.newRecord.isNotEmpty
        ? payload.newRecord
        : payload.oldRecord;
    if (raw is! Map) return;
    final record = <String, dynamic>{
      for (final entry in raw.entries) entry.key.toString(): entry.value,
    };
    final groupId = (record['group_id'] as String?) ?? '';
    if (_activeGroupId == null || groupId != _activeGroupId) {
      return;
    }

    if (table == SupabaseService.unreadCountsTableName && widget.group.isDirect) {
      final profileId = (record['profile_id'] as String?) ?? '';
      final myId = SupabaseService.currentUserId;
      if (myId != null && myId.isNotEmpty && profileId != myId) {
        final unread = (record['unread_count'] as int?) ?? 0;
        final readByPeer = unread <= 0;
        if (_lastOutgoingReadByPeer != readByPeer) {
          setState(() {
            _lastOutgoingReadByPeer = readByPeer;
          });
        }
      }
      return;
    }

    if (table == SupabaseService.messagesTableName) {
      // HER INSERT EVENT'İ İÇİN REFRESH YAP
      // Kendi mesajın da, karşı tarafın mesajı da gelsin
      print('📨 Yeni mesaj realtime event: ${payload.eventType}');
      _queueActiveConversationRefresh();
    }

    if (table == SupabaseService.unreadCountsTableName) {
      print('📊 Unread count realtime event');
      _queueActiveConversationRefresh();
    }
  }

  void _onActiveConversationRealtimeStatus({
    required RealtimeSubscribeStatus status,
    Object? error,
  }) {
    final statusName = status.toString().split('.').last;
    if (statusName == 'subscribed') {
      _activeConversationRealtimeSubscribed = true;
      _activeConversationRealtimeReconnectTimer?.cancel();
      _activeConversationRealtimeReconnectTimer = null;
      _queueActiveConversationRefresh();
      return;
    }
    if (statusName == 'closed' ||
        statusName == 'timedOut' ||
        statusName == 'channelError') {
      _activeConversationRealtimeSubscribed = false;
      _scheduleActiveConversationRealtimeReconnect();
      if (statusName == 'channelError' && error != null && kDebugMode) {
        debugPrint(
          '[ActiveChatRealtime] channelError: $error. '
          'chat_realtime_unread_setup.sql canlı DBde çalıştırılmalı.',
        );
      }
    }
  }

  void _scheduleActiveConversationRealtimeReconnect() {
    if (!mounted) return;
    if (_activeConversationRealtimeReconnectTimer != null) return;
    _activeConversationRealtimeReconnectTimer = Timer(
      const Duration(milliseconds: 900),
      () async {
        _activeConversationRealtimeReconnectTimer = null;
        final groupId = _activeGroupId;
        if (groupId == null || groupId.isEmpty) {
          await _bindActiveConversationRealtime();
          return;
        }
        await _ensureActiveConversationRealtimeChannel(groupId);
        _queueActiveConversationRefresh();
      },
    );
  }

  void _queueActiveConversationRefresh() {
    if (_activeConversationRefreshInFlight) {
      _activeConversationRefreshQueued = true;
      return;
    }
    _activeConversationRefreshInFlight = true;
    final shouldStickBottom = _isNearBottom() || _programmaticScrollInFlight;
    unawaited(() async {
      try {
        await _refreshFromDatabase(keepScrollPosition: true, force: true);
      } finally {
        _activeConversationRefreshInFlight = false;
      }
      if (mounted && shouldStickBottom) {
        _scheduleScrollToBottom(animated: false);
      }
      if (_activeConversationRefreshQueued) {
        _activeConversationRefreshQueued = false;
        _queueActiveConversationRefresh();
      }
    }());
  }

  void _applyRealtimeUnreadRows(List<Map<String, dynamic>> rows) {
    final myId = SupabaseService.currentUserId;
    if (myId == null || myId.isEmpty) return;
    int? peerUnread;
    for (final row in rows) {
      final profileId = (row['profile_id'] as String?) ?? '';
      if (profileId.isEmpty || profileId == myId) continue;
      peerUnread = (row['unread_count'] as int?) ?? 0;
      break;
    }
    final readByPeer = peerUnread == null ? null : peerUnread <= 0;
    if (_lastOutgoingReadByPeer == readByPeer) return;

    print('👀 Görüldü durumu değişti: $_lastOutgoingReadByPeer -> $readByPeer');

    setState(() {
      _lastOutgoingReadByPeer = readByPeer;
    });
  }

  void _applyRealtimeRows(List<Map<String, dynamic>> rows) {
    final serverMessages = <ChatMessage>[];
    final cutoffMs = MockData.deletedConversationAt[widget.group.name] ?? 0;
    for (final row in rows) {
      final parsed = _messageFromRealtimeRecord(row);
      if (parsed != null) {
        if (cutoffMs > 0 && parsed.createdAt != null) {
          if (parsed.createdAt!.millisecondsSinceEpoch <= cutoffMs) {
            continue;
          }
        }
        serverMessages.add(parsed);
      }
    }
    serverMessages.sort((a, b) {
      final aMs = a.createdAt?.millisecondsSinceEpoch ?? 0;
      final bMs = b.createdAt?.millisecondsSinceEpoch ?? 0;
      if (aMs != bMs) return aMs.compareTo(bMs);
      final aId = (a.id ?? '').trim();
      final bId = (b.id ?? '').trim();
      return aId.compareTo(bId);
    });

    final serverCount = serverMessages.length;
    final serverTail = serverMessages.isEmpty
        ? ''
        : '${serverMessages.last.id ?? ''}|${serverMessages.last.createdAt?.millisecondsSinceEpoch ?? 0}';
    final serverChanged =
        serverCount != _lastRealtimeServerCount || serverTail != _lastRealtimeServerTail;
    _lastRealtimeServerCount = serverCount;
    _lastRealtimeServerTail = serverTail;

    final localPending = messages
        .where((item) => (item.id ?? '').trim().isEmpty)
        .where((item) => item.sendStatus != ChatSendStatus.sent)
        .where((item) => !_isPendingDuplicateOfServer(item, serverMessages))
        .toList();

    final merged = _deduplicateMessages([...serverMessages, ...localPending]);
    final currentSignature = messages
        .map(
          (item) => [
            item.id ?? item.localTempId ?? '',
            item.message,
            item.messageType,
            item.attachment ?? '',
            item.replyTo ?? '',
            _stablePayloadSignature(item.payload),
            item.sendStatus.name,
          ].join('|'),
        )
        .join('||');
    final nextSignature = merged
        .map(
          (item) => [
            item.id ?? item.localTempId ?? '',
            item.message,
            item.messageType,
            item.attachment ?? '',
            item.replyTo ?? '',
            _stablePayloadSignature(item.payload),
            item.sendStatus.name,
          ].join('|'),
        )
        .join('||');
    if (currentSignature == nextSignature && merged.length == messages.length) {
      return;
    }

    final wasNearBottom = _isNearBottom();
    setState(() {
      messages = merged;
    });
    final latest = serverMessages.isEmpty ? null : serverMessages.last;
    if (latest != null && !latest.isMe && !latest.isSystem) {
      appRepository.unreadConversationCounts[widget.group.name] = 0;
      unawaited(SupabaseService.markConversationRead(widget.group.name));
    }
    if (wasNearBottom && serverChanged) {
      _scheduleScrollToBottom();
    }
  }

  bool _isPendingDuplicateOfServer(
    ChatMessage pending,
    List<ChatMessage> server,
  ) {
    if (!pending.isMe) return false;
    for (final row in server) {
      if (!row.isMe) continue;
      if ((row.messageType).trim() != (pending.messageType).trim()) continue;
      if ((row.message).trim() != (pending.message).trim()) continue;
      if ((row.attachment ?? '').trim() != (pending.attachment ?? '').trim()) {
        continue;
      }
      if ((row.replyTo ?? '').trim() != (pending.replyTo ?? '').trim()) {
        continue;
      }
      final pendingAt = pending.createdAt;
      final rowAt = row.createdAt;
      if (pendingAt == null || rowAt == null) return true;
      final delta = (rowAt.millisecondsSinceEpoch -
              pendingAt.millisecondsSinceEpoch)
          .abs();
      if (delta <= 5000) return true;
    }
    return false;
  }

  ChatMessage? _messageFromRealtimeRecord(Map<String, dynamic> record) {
    final id = ((record['id'] as String?) ?? '').trim();
    if (id.isEmpty) return null;

    final senderProfileId = (record['sender_profile_id'] as String?)?.trim();
    final isMe = senderProfileId == SupabaseService.currentUserId;
    final knownFromTimeline = messages.firstWhere(
      (item) => item.senderProfileId == senderProfileId,
      orElse: () => const ChatMessage(
        sender: 'Öğrenci',
        message: '',
        time: '-',
        isMe: false,
      ),
    );
    final senderOption = appRepository.students.firstWhere(
      (item) => item.profileId == senderProfileId,
      orElse: () => const StudentOption(name: 'Öğrenci', number: '-', role: '-'),
    );

    var messageText = (record['message'] as String?) ?? '';
    var messageType =
        ((record['message_type'] as String?) ?? 'text').trim().isEmpty
        ? 'text'
        : ((record['message_type'] as String?) ?? 'text').trim();

    final rawPayload = record['payload_json'];
    Map<String, dynamic>? payload = switch (rawPayload) {
      Map<String, dynamic> value => value,
      Map value => value.cast<String, dynamic>(),
      _ => null,
    };

    if (payload == null && messageText.startsWith('__poll_payload__:')) {
      final encoded = messageText.substring('__poll_payload__:'.length);
      try {
        final decoded = jsonDecode(encoded);
        if (decoded is Map<String, dynamic>) {
          payload = decoded;
          messageType = 'poll';
          messageText = '';
        } else if (decoded is Map) {
          payload = decoded.cast<String, dynamic>();
          messageType = 'poll';
          messageText = '';
        }
      } catch (_) {
        // Keep text fallback.
      }
    }

    return ChatMessage(
      id: id,
      senderProfileId: senderProfileId,
      senderAvatarPath: isMe
          ? appRepository.student.avatarPath
          : (senderOption.avatarPath ?? knownFromTimeline.senderAvatarPath),
      sender: isMe
          ? appRepository.student.name
          : (senderOption.name == 'Öğrenci'
                ? knownFromTimeline.sender
                : senderOption.name),
      message: messageText,
      time: _formatRealtimeTime((record['time_label'] as String?) ?? ''),
      isMe: isMe,
      replyTo: record['reply_to'] as String?,
      attachment: record['attachment'] as String?,
      messageType: messageType,
      payload: payload,
      isSystem: (record['is_system'] as bool?) ?? false,
      createdAt: DateTime.tryParse((record['created_at'] as String?) ?? ''),
      sendStatus: ChatSendStatus.sent,
    );
  }

  String _formatRealtimeTime(String isoDate) {
    final date = DateTime.tryParse(isoDate)?.toLocal();
    if (date == null) return TimeOfDay.now().format(context);
    final h = date.hour.toString().padLeft(2, '0');
    final m = date.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(_bindActiveConversationRealtime());
    unawaited(_refreshFromDatabase(keepScrollPosition: true, force: true));
  }

  Future<void> _refreshFromDatabase({
    bool keepScrollPosition = false,
    bool force = false,
  }) async {
    await SupabaseService.loadConversationForGroup(
      widget.group.name,
      force: force,
    );
    final readByPeer = widget.group.isDirect
        ? await SupabaseService.isDirectConversationReadByPeer(
            widget.group.name,
          )
        : null;
    if (!mounted) return;
    setState(() {
      _reloadMessagesFromRepository();
      _lastOutgoingReadByPeer = readByPeer;
      appRepository.unreadConversationCounts[widget.group.name] = 0;
    });
    unawaited(_prefetchConversationAttachments());
    if (!keepScrollPosition) {
      _scheduleScrollToBottom();
    }
    if (_useInstantBottomScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _scrollToBottom(animated: false);
        _useInstantBottomScroll = false;
      });
    }
  }

  Future<void> _prefetchConversationAttachments() async {
    await MediaCacheService.prefetchAttachments(messages, maxCount: 12);
  }

  Future<void> _openAttachment(String attachmentRef) async {
    try {
      final file = await MediaCacheService.ensureLocal(attachmentRef);
      await OpenFilex.open(file.path);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Dosya açılamadı: $error')));
    }
  }

  void _reloadMessagesFromRepository() {
    final source = List<ChatMessage>.of(
      appRepository.conversationMessages[widget.group.name] ?? <ChatMessage>[],
    );
    messages = _deduplicateMessages(source);
  }

  List<ChatMessage> _deduplicateMessages(List<ChatMessage> source) {
    final seenIds = <String>{};
    final seenFallbackKeys = <String>{};
    final output = <ChatMessage>[];

    for (final message in source) {
      final id = (message.id ?? '').trim();
      if (id.isNotEmpty) {
        if (!seenIds.add(id)) continue;
        output.add(message);
        continue;
      }

      final fallbackKey = [
        message.senderProfileId ?? '',
        message.senderAvatarPath ?? '',
        message.sender,
        message.message,
        message.messageType,
        _stablePayloadSignature(message.payload),
        message.replyTo ?? '',
        message.attachment ?? '',
        message.isMe ? '1' : '0',
        message.isSystem ? '1' : '0',
        message.createdAt?.toIso8601String() ?? message.time,
      ].join('|');

      if (!seenFallbackKeys.add(fallbackKey)) continue;
      output.add(message);
    }

    // Mesajları tarihe göre sırala (eskiden yeniye)
    output.sort((a, b) {
      final aMs = a.createdAt?.millisecondsSinceEpoch ?? 0;
      final bMs = b.createdAt?.millisecondsSinceEpoch ?? 0;
      if (aMs != bMs) return aMs.compareTo(bMs);
      // Tarih aynıysa ID'ye göre sırala
      final aId = (a.id ?? a.localTempId ?? '').trim();
      final bId = (b.id ?? b.localTempId ?? '').trim();
      return aId.compareTo(bId);
    });

    return output;
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) {
        unawaited(_refreshFromDatabase(keepScrollPosition: true, force: true));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (ActiveConversationService.activeConversationName.value ==
        widget.group.name) {
      ActiveConversationService.setActive(null);
    }
    _initialBottomPinTimer?.cancel();
    _pollingTimer?.cancel();
    _activeConversationRealtimeReconnectTimer?.cancel();
    _activeMessageRowsSubscription?.cancel();
    _activeUnreadRowsSubscription?.cancel();
    final activeChannel = _activeConversationRealtimeChannel;
    if (activeChannel != null) {
      unawaited(SupabaseService.client.removeChannel(activeChannel));
      _activeConversationRealtimeChannel = null;
    }
    _conversationSubscription?.cancel();
    scrollController.removeListener(_onScroll);
    _composerFocusNode.dispose();
    messageController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  bool _isNearBottom() {
    if (!scrollController.hasClients) return true;
    return (scrollController.position.maxScrollExtent -
            scrollController.offset) <
        120;
  }

  void _onScroll() {
    if (!scrollController.hasClients) return;
    if (_initialBottomPinActive && !_programmaticScrollInFlight && !_isNearBottom()) {
      _initialBottomPinActive = false;
      _initialBottomPinTimer?.cancel();
    }
    final shouldShow = !_isNearBottom();
    if (shouldShow == _showJumpToBottom) return;
    setState(() => _showJumpToBottom = shouldShow);
  }

  void _onImageBubbleLayoutSettled() {
    if (!_initialBottomPinActive) return;
    if (!scrollController.hasClients) return;
    _scheduleScrollToBottom(animated: false);
  }

  void _scheduleScrollToBottom({bool animated = true}) {
    if (_bottomScrollQueued) {
      _queuedScrollAnimated = _queuedScrollAnimated && animated;
      return;
    }
    _bottomScrollQueued = true;
    _queuedScrollAnimated = animated;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bottomScrollQueued = false;
      if (!mounted) return;
      final shouldAnimate = _queuedScrollAnimated;
      _queuedScrollAnimated = true;
      _scrollToBottom(animated: shouldAnimate);
    });
  }

  StudentProfile get _directProfile {
    StudentOption? option;
    for (final student in appRepository.students) {
      if (student.name == widget.group.name) {
        option = student;
        break;
      }
    }

    return StudentProfile(
      name: widget.group.name,
      number: option?.number ?? appRepository.student.number,
      department: appRepository.student.department,
      grade: appRepository.student.grade,
      gpa: appRepository.student.gpa,
      bio: '${widget.group.name} ile doğrudan iletişim profili.',
      role: option?.role ?? 'Öğrenci',
      courseCount: appRepository.student.courseCount,
      notificationsEnabled: true,
      avatarPath: _currentGroup.avatarPath,
    );
  }

  void _scrollToBottom({bool animated = true}) {
    if (!scrollController.hasClients) return;
    if (_autoScrollAnimating) return;
    final target = scrollController.position.maxScrollExtent;
    final distance = (target - scrollController.offset).abs();
    if (distance < 8) return;
    final shouldAnimate = animated && !_useInstantBottomScroll;
    if (!shouldAnimate) {
      _programmaticScrollInFlight = true;
      scrollController.jumpTo(target);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _programmaticScrollInFlight = false;
      });
      return;
    }
    _programmaticScrollInFlight = true;
    _autoScrollAnimating = true;
    scrollController
        .animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          _autoScrollAnimating = false;
          _programmaticScrollInFlight = false;
        });
  }

  Future<void> _pickDocumentAttachment() async {
    if (_isReadOnlyConversation) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        withData: true,
      );
      final files = result?.files;
      final file = (files == null || files.isEmpty) ? null : files.first;
      if (file == null || file.bytes == null) return;
      final bytes = file.bytes!;

      final uploadedPath = await SupabaseService.uploadChatAttachment(
        bytes: bytes,
        fileName: file.name,
        isImage: false,
      );

      if (!mounted) return;
      setState(() {
        pendingAttachment = uploadedPath;
        pendingAttachmentBytes = bytes.length;
        _showAttachmentTray = false;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Dosya eklenemedi: $error')));
    }
  }

  Future<void> _uploadAndStageAttachment({
    required Uint8List bytes,
    required String fileName,
    required bool isImage,
  }) async {
    final uploadedPath = await SupabaseService.uploadChatAttachment(
      bytes: bytes,
      fileName: fileName,
      isImage: isImage,
    );

    if (!mounted) return;
    setState(() {
      pendingAttachment = uploadedPath;
      pendingAttachmentBytes = bytes.length;
      _showAttachmentTray = false;
    });
  }

  Future<void> _pickMediaAttachment() async {
    if (_isReadOnlyConversation) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        withData: true,
        type: FileType.media,
      );
      final file = result?.files.firstOrNull;
      if (file == null || file.bytes == null) return;
      final ext = (file.extension ?? '').toLowerCase();
      final isImage = <String>{
        'jpg',
        'jpeg',
        'png',
        'webp',
        'heic',
        'heif',
        'gif',
      }.contains(ext);
      await _uploadAndStageAttachment(
        bytes: file.bytes!,
        fileName: file.name,
        isImage: isImage,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Medya eklenemedi: $error')));
    }
  }

  Future<void> _openCustomCamera() async {
    if (_isReadOnlyConversation) return;
    final capture = await Navigator.of(context).push<_CapturedMediaResult>(
      MaterialPageRoute(builder: (_) => const _ChatCameraPage()),
    );
    if (capture == null) return;
    try {
      final bytes = await capture.file.readAsBytes();
      await _uploadAndStageAttachment(
        bytes: bytes,
        fileName: capture.file.path.split('/').last,
        isImage: capture.type == _CapturedMediaType.image,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Kamera dosyası işlenemedi: $error')));
    }
  }

  Future<void> _onPlusTapped() async {
    if (_isReadOnlyConversation) return;
    final hadKeyboard = MediaQuery.of(context).viewInsets.bottom > 0 ||
        _composerFocusNode.hasFocus;
    _composerFocusNode.unfocus();
    if (hadKeyboard) {
      await Future<void>.delayed(const Duration(milliseconds: 110));
    }
    if (!mounted) return;
    setState(() => _showAttachmentTray = !_showAttachmentTray);
  }

  Future<void> _openDetails() async {
    if (_isReadOnlyConversation) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bu gruptan ayrıldın. Artık grubu düzenleyemezsin.'),
        ),
      );
      return;
    }

    if (widget.group.isDirect) {
      var profile = _directProfile;
      final members =
          appRepository.groupMembers[widget.group.name] ??
          const <StudentOption>[];
      final peer = members
          .where((member) => member.number != appRepository.student.number)
          .firstOrNull;
      final peerProfileId = (peer?.profileId ?? '').trim();
      if (peerProfileId.isNotEmpty) {
        try {
          final fresh = await SupabaseService.fetchProfileById(peerProfileId);
          if (fresh != null) {
            profile = fresh;
          }
        } catch (_) {
          // Keep local fallback profile.
        }
      }

      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PublicProfilePage(
            profile: profile,
            avatarIndex: 0,
            compactDirect: true,
            commonCourses: const ['Mobil Programlama', 'UI Design Studio'],
          ),
        ),
      );
      return;
    }

    final latest = appRepository.groups.firstWhere(
      (group) => group.name == widget.group.name,
      orElse: () => widget.group,
    );

    final leftGroup = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => GroupInfoPage(group: latest)),
    );

    if (leftGroup == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _openImageViewer(String initialAttachment) async {
    final images = _conversationImageAttachments();
    if (images.isEmpty) return;
    final initialIndex = images.indexOf(initialAttachment);
    if (initialIndex < 0) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ChatImageViewerPage(
          imageAttachments: images,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  void _searchMessages() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _MessageSearchSheet(messages: messages),
    );
  }

  Future<void> _openPollComposer() async {
    if (_isReadOnlyConversation) return;
    final draft = await showModalBottomSheet<_PollDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _PollComposerSheet(),
    );
    if (draft == null) return;
    await _sendPollMessage(draft);
  }

  Future<void> _sendPollMessage(_PollDraft draft) async {
    final payload = draft.toPayload();
    final localTempId = DateTime.now().microsecondsSinceEpoch.toString();
    final optimistic = ChatMessage(
      localTempId: localTempId,
      senderProfileId: SupabaseService.currentUserId,
      senderAvatarPath: appRepository.student.avatarPath,
      sender: appRepository.student.name,
      message: '',
      time: TimeOfDay.now().format(context),
      isMe: true,
      messageType: 'poll',
      payload: payload,
      createdAt: DateTime.now(),
      sendStatus: ChatSendStatus.sending,
    );

    setState(() {
      messages = [...messages, optimistic];
      _showAttachmentTray = false;
      if (widget.group.isDirect) {
        _lastOutgoingReadByPeer = false;
      }
    });
    _scheduleScrollToBottom();

    try {
      await SupabaseService.sendMessage(
        groupName: widget.group.name,
        message: '',
        messageType: 'poll',
        payload: payload,
      );
      if (!mounted) return;
      setState(_reloadMessagesFromRepository);
      _scheduleScrollToBottom();
    } catch (error) {
      if (!mounted) return;
      final failedIndex = messages.lastIndexWhere(
        (item) => item.localTempId == localTempId,
      );
      if (failedIndex != -1) {
        setState(() {
          messages[failedIndex] = messages[failedIndex].copyWith(
            sendStatus: ChatSendStatus.failed,
          );
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Anket gönderilemedi. Tekrar deneyin. $error')),
      );
    }
  }

  Future<void> _votePoll(ChatMessage message, String optionId) async {
    final id = message.id;
    if (id == null || id.isEmpty) return;
    if (_pollVoteInFlight.contains(id)) return;
    setState(() => _pollVoteInFlight.add(id));
    try {
      await SupabaseService.votePollOption(
        groupName: widget.group.name,
        messageId: id,
        optionId: optionId,
      );
      if (!mounted) return;
      setState(_reloadMessagesFromRepository);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Anket oyu kaydedilemedi: $error')));
    } finally {
      if (mounted) {
        setState(() => _pollVoteInFlight.remove(id));
      }
    }
  }

  Future<void> _sendMessage() async {
    if (_isReadOnlyConversation) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bu gruptan ayrıldın. Mesaj gönderemezsin.'),
        ),
      );
      return;
    }
    final text = messageController.text.trim();
    if (text.isEmpty && pendingAttachment == null) return;

    final localTempId = DateTime.now().microsecondsSinceEpoch.toString();
    final optimistic = ChatMessage(
      localTempId: localTempId,
      senderProfileId: SupabaseService.currentUserId,
      senderAvatarPath: appRepository.student.avatarPath,
      sender: appRepository.student.name,
      message: text,
      time: TimeOfDay.now().format(context),
      isMe: true,
      replyTo: replyTo,
      attachment: pendingAttachment,
      createdAt: DateTime.now(),
      sendStatus: ChatSendStatus.sending,
    );

    // Scroll pozisyonunu kaydet
    final wasNearBottom = _isNearBottom();

    setState(() {
      messages = [...messages, optimistic];
      messageController.clear();
      replyTo = null;
      pendingAttachment = null;
      pendingAttachmentBytes = null;
      if (widget.group.isDirect) {
        _lastOutgoingReadByPeer = false;
      }
    });

    // Mesaj gönderdikten sonra scroll yap
    if (wasNearBottom) {
      _scheduleScrollToBottom();
    }

    try {
      await SupabaseService.sendMessage(
        groupName: widget.group.name,
        message: text,
        replyTo: optimistic.replyTo,
        attachment: optimistic.attachment,
      );

      // Mesaj gönderildi - Realtime otomatik getirecek
      // Gereksiz refresh yapma, sadece optimistic güncelle
      if (!mounted) return;

      final sentIndex = messages.lastIndexWhere(
        (item) => item.localTempId == localTempId,
      );
      if (sentIndex != -1) {
        setState(() {
          messages[sentIndex] = messages[sentIndex].copyWith(
            sendStatus: ChatSendStatus.sent,
          );
        });
      }

      // Realtime event gelince zaten refresh olacak
      // Scroll pozisyonu korunacak
      print('✅ Mesaj gönderildi, realtime bekleniyor...');
    } catch (error) {
      if (!mounted) return;
      final failedIndex = messages.lastIndexWhere(
        (item) => item.localTempId == localTempId,
      );
      if (failedIndex != -1) {
        setState(() {
          messages[failedIndex] = messages[failedIndex].copyWith(
            sendStatus: ChatSendStatus.failed,
          );
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesaj gönderilemedi. Tekrar deneyin. $error')),
      );
    }
  }

  Future<void> _retryFailedMessage(ChatMessage failed) async {
    if (failed.sendStatus != ChatSendStatus.failed) return;
    final index = messages.indexWhere(
      (item) => item.localTempId == failed.localTempId,
    );
    if (index == -1) return;

    setState(() {
      messages[index] = failed.copyWith(sendStatus: ChatSendStatus.sending);
      if (widget.group.isDirect) {
        _lastOutgoingReadByPeer = false;
      }
    });

    try {
      await SupabaseService.sendMessage(
        groupName: widget.group.name,
        message: failed.message,
        replyTo: failed.replyTo,
        attachment: failed.attachment,
        messageType: failed.messageType,
        payload: failed.payload,
      );
      if (!mounted) return;
      setState(_reloadMessagesFromRepository);
      _scheduleScrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        messages[index] = failed.copyWith(sendStatus: ChatSendStatus.failed);
      });
    }
  }

  Future<void> _showMessageActions(
    ChatMessage message,
    LongPressStartDetails details,
  ) async {
    await HapticFeedback.mediumImpact();
    final selected = await _showMessageFocusOverlay(message, details);
    if (!mounted || selected == null) return;

    if (selected == 'reply') {
      setState(() => replyTo = message.message);
      return;
    }
    if (selected == 'forward') {
      await _showForwardSheet(message);
      return;
    }
    if (selected == 'copy') {
      await Clipboard.setData(ClipboardData(text: message.message));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Mesaj kopyalandı.')));
      return;
    }
    if (selected == 'retry') {
      await _retryFailedMessage(message);
      return;
    }
    if (selected == 'delete') {
      await _showDeleteMessageActions(message);
      return;
    }

    if (selected.startsWith('react:')) {
      final reaction = selected.split(':').last;
      setState(() {
        _messageReactions[_messageReactionKey(message)] = reaction;
      });
      return;
    }
    if (selected == 'reaction:remove') {
      setState(() {
        _messageReactions.remove(_messageReactionKey(message));
      });
    }
  }

  double _estimateOverlayBubbleHeight(ChatMessage message) {
    var height = 54.0;
    if (message.replyTo != null) {
      height += 42;
    }
    if (message.attachment != null) {
      height += _isImageAttachment(message.attachment!) ? 236 : 52;
    }
    final text = message.message.trim();
    if (text.isNotEmpty) {
      final estimatedLines = ((text.length / 30).ceil()).clamp(1, 8);
      height += estimatedLines * 18.0;
    }
    if (message.sendStatus == ChatSendStatus.failed) {
      height += 20;
    }
    return height.clamp(72.0, 360.0);
  }

  Future<String?> _showMessageFocusOverlay(
    ChatMessage message,
    LongPressStartDetails details,
  ) {
    final currentReaction = _reactionFor(message);
    const reactions = <String>['👍', '❤️', '😂', '😮', '😢', '🙏'];

    return showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Mesaj işlemleri',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 180),
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOut,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.02),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.965, end: 1).animate(curved),
              child: child,
            ),
          ),
        );
      },
      pageBuilder: (context, _, __) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final media = MediaQuery.of(context);
        final bubbleWidth = (media.size.width - 32)
            .clamp(260.0, 360.0)
            .toDouble();
        final bubbleHeight = _estimateOverlayBubbleHeight(message);
        const reactionBarHeight = 52.0;
        const verticalGap = 6.0;
        final actionCount = message.sendStatus == ChatSendStatus.failed ? 5 : 4;
        final actionHeight = actionCount * 54.0;
        final safeTop = media.padding.top + 6;
        final safeBottom = media.size.height - media.padding.bottom - 6;
        final leftInset = message.isMe
            ? (media.size.width - bubbleWidth - 16)
            : 16.0;
        final minBubbleTop = safeTop + reactionBarHeight + verticalGap;
        final maxBubbleTop =
            safeBottom - actionHeight - verticalGap - bubbleHeight;
        final preferredBubbleTop =
            details.globalPosition.dy - (bubbleHeight * 0.55);
        final bubbleTop = (maxBubbleTop < minBubbleTop)
            ? minBubbleTop
            : preferredBubbleTop.clamp(minBubbleTop, maxBubbleTop);
        final actionTop = bubbleTop + bubbleHeight + verticalGap;

        return Material(
          color: Colors.transparent,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.34 : 0.22,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: leftInset,
                top: bubbleTop - reactionBarHeight - verticalGap,
                child: _OverlayReactionBar(
                  reactions: reactions,
                  currentReaction: currentReaction,
                  onSelected: (value) =>
                      Navigator.of(context).pop('react:$value'),
                  onRemove: currentReaction == null
                      ? null
                      : () => Navigator.of(context).pop('reaction:remove'),
                ),
              ),
              Positioned(
                left: leftInset,
                top: bubbleTop,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: bubbleWidth),
                  child: _MessageBubble(
                    message: message,
                    showSenderName: false,
                    showSenderAvatar: false,
                    reserveAvatarSpace: false,
                    isReadByPeer: false,
                    reaction: _reactionFor(message),
                    onImageTap: null,
                    onAttachmentTap: null,
                  ),
                ),
              ),
              Positioned(
                left: leftInset,
                top: actionTop,
                child: _OverlayActionSheet(
                  width: bubbleWidth,
                  items: [
                    _OverlayActionItem(
                      label: 'Yanıtla',
                      icon: CupertinoIcons.reply,
                      value: 'reply',
                    ),
                    _OverlayActionItem(
                      label: 'İlet',
                      icon: CupertinoIcons.arrowshape_turn_up_right,
                      value: 'forward',
                    ),
                    _OverlayActionItem(
                      label: 'Kopyala',
                      icon: CupertinoIcons.doc_on_doc,
                      value: 'copy',
                    ),
                    if (message.sendStatus == ChatSendStatus.failed)
                      _OverlayActionItem(
                        label: 'Tekrar',
                        icon: CupertinoIcons.refresh,
                        value: 'retry',
                      ),
                    _OverlayActionItem(
                      label: 'Sil',
                      icon: CupertinoIcons.delete,
                      value: 'delete',
                      destructive: true,
                    ),
                  ],
                  onSelected: (value) => Navigator.of(context).pop(value),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showDeleteMessageActions(ChatMessage message) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 6),
            ListTile(
              leading: const Icon(CupertinoIcons.delete_solid),
              title: const Text('Benden Sil'),
              onTap: () => Navigator.of(context).pop('me'),
            ),
            if (message.isMe)
              ListTile(
                leading: const Icon(CupertinoIcons.trash),
                title: const Text('Herkesten Sil'),
                onTap: () => Navigator.of(context).pop('all'),
              ),
          ],
        ),
      ),
    );

    if (selected == null || !mounted) return;

    if (selected == 'me') {
      try {
        await SupabaseService.deleteMessageForMe(
          groupName: widget.group.name,
          message: message,
        );
        if (!mounted) return;
        setState(_reloadMessagesFromRepository);
      } catch (error) {
        if (message.id == null && message.localTempId != null) {
          setState(() {
            messages = messages
                .where((item) => item.localTempId != message.localTempId)
                .toList();
          });
          return;
        }
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Mesaj silinemedi: $error')));
      }
      return;
    }

    if (selected == 'all') {
      try {
        await SupabaseService.deleteMessageForEveryone(
          groupName: widget.group.name,
          message: message,
        );
        await SupabaseService.loadConversationForGroup(widget.group.name);
        if (!mounted) return;
        setState(_reloadMessagesFromRepository);
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Mesaj herkesten silinemedi. Policy gerekir: $error'),
          ),
        );
      }
    }
  }

  Future<void> _showForwardSheet(ChatMessage sourceMessage) async {
    final target = await showModalBottomSheet<GroupItem>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _ForwardMessageSheet(
        currentGroupName: widget.group.name,
        groups: appRepository.groups,
      ),
    );

    if (target == null || !mounted) return;

    try {
      await SupabaseService.forwardMessage(
        targetGroupName: target.name,
        message: sourceMessage.message,
        attachment: sourceMessage.attachment,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesaj ${target.name} sohbetine iletildi.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Mesaj iletilemedi: $error')));
    }
  }

  List<_ChatTimelineEntry> _timelineEntries() {
    final entries = <_ChatTimelineEntry>[];
    DateTime? previousDate;
    final unreadCount =
        appRepository.unreadConversationCounts[widget.group.name] ?? 0;
    var unreadStartIndex = -1;
    if (unreadCount > 0) {
      final incomingIndexes = <int>[];
      for (var i = 0; i < messages.length; i++) {
        final item = messages[i];
        if (!item.isMe && !item.isSystem) {
          incomingIndexes.add(i);
        }
      }
      if (incomingIndexes.isNotEmpty) {
        final from = (incomingIndexes.length - unreadCount).clamp(
          0,
          incomingIndexes.length - 1,
        );
        unreadStartIndex = incomingIndexes[from];
      }
    }

    for (var index = 0; index < messages.length; index++) {
      final message = messages[index];
      final messageDate = _resolveMessageDate(message);
      if (messageDate != null) {
        if (previousDate == null ||
            previousDate.year != messageDate.year ||
            previousDate.month != messageDate.month ||
            previousDate.day != messageDate.day) {
          entries.add(_ChatTimelineEntry.date(_formatDateLabel(messageDate)));
          previousDate = messageDate;
        }
      }

      if (index == unreadStartIndex) {
        entries.add(const _ChatTimelineEntry.unread('Okunmayan Mesajlar'));
      }

      entries.add(_ChatTimelineEntry.message(message));
    }

    return entries;
  }

  DateTime? _resolveMessageDate(ChatMessage message) {
    if (message.createdAt != null) return message.createdAt!.toLocal();
    final now = DateTime.now();
    final parts = message.time.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final candidate = DateTime(date.year, date.month, date.day);
    final diff = today.difference(candidate).inDays;
    if (diff == 0) return 'Bugün';
    if (diff == 1) return 'Dün';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  ChatMessage? _timelineMessageAt(
    List<_ChatTimelineEntry> timeline,
    int index,
  ) {
    if (index < 0 || index >= timeline.length) return null;
    final entry = timeline[index];
    if (entry.type != _ChatTimelineType.message) return null;
    return entry.message;
  }

  ChatMessage? _previousTimelineMessage(
    List<_ChatTimelineEntry> timeline,
    int index,
  ) {
    if (index <= 0) return null;
    return _timelineMessageAt(timeline, index - 1);
  }

  ChatMessage? _nextTimelineMessage(
    List<_ChatTimelineEntry> timeline,
    int index,
  ) {
    if (index + 1 >= timeline.length) return null;
    return _timelineMessageAt(timeline, index + 1);
  }

  bool _sameSender(ChatMessage a, ChatMessage b) {
    final aId = (a.senderProfileId ?? '').trim();
    final bId = (b.senderProfileId ?? '').trim();
    if (aId.isNotEmpty && bId.isNotEmpty) {
      return aId == bId;
    }
    return a.sender == b.sender && a.isMe == b.isMe;
  }

  int _avatarIndexForName(String seed) {
    return seed.hashCode.abs() % 4;
  }

  Future<void> _openSenderProfile(ChatMessage message) async {
    if (message.isSystem) return;

    StudentProfile profile;
    final senderId = (message.senderProfileId ?? '').trim();
    if (senderId.isNotEmpty) {
      try {
        final fresh = await SupabaseService.fetchProfileById(senderId);
        if (fresh != null) {
          profile = fresh;
        } else {
          profile = StudentProfile(
            name: message.sender,
            number: '-',
            department: appRepository.student.department,
            grade: '-',
            gpa: '-',
            bio: '${message.sender} profili',
            role: 'Öğrenci',
            courseCount: appRepository.student.courseCount,
            notificationsEnabled: true,
            avatarPath: message.senderAvatarPath,
          );
        }
      } catch (_) {
        profile = StudentProfile(
          name: message.sender,
          number: '-',
          department: appRepository.student.department,
          grade: '-',
          gpa: '-',
          bio: '${message.sender} profili',
          role: 'Öğrenci',
          courseCount: appRepository.student.courseCount,
          notificationsEnabled: true,
          avatarPath: message.senderAvatarPath,
        );
      }
    } else {
      final known = appRepository.students
          .where((student) => student.name == message.sender)
          .firstOrNull;
      if (known != null) {
        profile = StudentProfile(
          name: known.name,
          number: known.number,
          department: appRepository.student.department,
          grade: appRepository.student.grade,
          gpa: appRepository.student.gpa,
          bio: '${known.name} profili',
          role: known.role,
          courseCount: appRepository.student.courseCount,
          notificationsEnabled: true,
          avatarPath: known.avatarPath ?? message.senderAvatarPath,
        );
      } else {
        profile = StudentProfile(
          name: message.sender,
          number: '-',
          department: appRepository.student.department,
          grade: '-',
          gpa: '-',
          bio: '${message.sender} profili',
          role: 'Öğrenci',
          courseCount: appRepository.student.courseCount,
          notificationsEnabled: true,
          avatarPath: message.senderAvatarPath,
        );
      }
    }

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicProfilePage(
          profile: profile,
          avatarIndex: _avatarIndexForName(profile.name),
          compactDirect: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final timeline = _timelineEntries();
    final imageAttachments = _conversationImageAttachments();
    final readOnly = _isReadOnlyConversation;
    final canSend =
        !readOnly &&
        (messageController.text.trim().isNotEmpty || pendingAttachment != null);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surface = isDark
        ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.88)
        : theme.colorScheme.surface.withValues(alpha: 0.74);
    final borderColor = isDark
        ? theme.colorScheme.outline.withValues(alpha: 0.7)
        : Colors.white.withValues(alpha: 0.4);
    final composerBorderColor = isDark
        ? theme.colorScheme.outline.withValues(alpha: 0.62)
        : Colors.white.withValues(alpha: 0.34);

    return CampusScaffold(
      body: Stack(
        children: [
          Column(
            children: [
              SafeArea(
                bottom: false,
                child: Container(
                  margin: const EdgeInsets.only(left: 34),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [widget.group.color, AppColors.ink],
                          ),
                          shape: BoxShape.circle,
                          image:
                              (widget.group.avatarPath != null &&
                                  widget.group.avatarPath!.isNotEmpty)
                              ? DecorationImage(
                                  image: NetworkImage(widget.group.avatarPath!),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child:
                            (widget.group.avatarPath == null ||
                                widget.group.avatarPath!.isEmpty)
                            ? Icon(
                                widget.group.isDirect
                                    ? CupertinoIcons.person_fill
                                    : CupertinoIcons.person_3_fill,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: _openDetails,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _currentGroup.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _currentGroup.memberCount,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      FloatingIconButton(
                        icon: CupertinoIcons.search,
                        onTap: _searchMessages,
                        size: 42,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                  itemBuilder: (context, index) {
                    final entry = timeline[index];
                    if (entry.type == _ChatTimelineType.date) {
                      return _TimelineChip(label: entry.label!);
                    }
                    if (entry.type == _ChatTimelineType.unread) {
                      return _UnreadDivider(label: entry.label!);
                    }
                    final message = entry.message!;
                    final previousMessage = _previousTimelineMessage(
                      timeline,
                      index,
                    );
                    final nextMessage = _nextTimelineMessage(timeline, index);
                    final isIncoming = !message.isMe;
                    final shouldGroupSenderMeta =
                        !widget.group.isDirect &&
                        isIncoming &&
                        !message.isSystem;
                    final sameAsPrevious =
                        previousMessage != null &&
                        !previousMessage.isSystem &&
                        _sameSender(previousMessage, message);
                    final sameAsNext =
                        nextMessage != null &&
                        !nextMessage.isSystem &&
                        _sameSender(nextMessage, message);
                    final showSenderName =
                        shouldGroupSenderMeta && !sameAsPrevious;
                    final showSenderAvatar =
                        shouldGroupSenderMeta && !sameAsNext;
                    final showReadByPeer =
                        widget.group.isDirect &&
                        message.isMe &&
                        (_lastOutgoingReadByPeer ?? false);

                    if (message.isSystem) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _MessageBubble(
                          message: message,
                          showSenderName: false,
                          showSenderAvatar: false,
                          reserveAvatarSpace: false,
                          isReadByPeer: false,
                          reaction: _reactionFor(message),
                          onImageTap: null,
                          onAttachmentTap: null,
                        ),
                      );
                    }

                    final imageAttachment = message.attachment;
                    final canOpenImage =
                        imageAttachment != null &&
                        _isImageAttachment(imageAttachment) &&
                        imageAttachments.contains(imageAttachment);
                    return GestureDetector(
                      onLongPressStart: (details) =>
                          unawaited(_showMessageActions(message, details)),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _MessageBubble(
                          message: message,
                          showSenderName: showSenderName,
                          showSenderAvatar: showSenderAvatar,
                          reserveAvatarSpace:
                              shouldGroupSenderMeta && !showSenderAvatar,
                          isReadByPeer: showReadByPeer,
                          reaction: _reactionFor(message),
                          onImageTap: canOpenImage
                              ? () =>
                                    unawaited(_openImageViewer(imageAttachment))
                              : null,
                          onAttachmentTap:
                              imageAttachment != null && !canOpenImage
                              ? () =>
                                    unawaited(_openAttachment(imageAttachment))
                              : null,
                          onImageLayoutSettled: _onImageBubbleLayoutSettled,
                          onPollVote: message.messageType == 'poll'
                              ? (optionId) => unawaited(_votePoll(message, optionId))
                              : null,
                          isPollVoting: message.id != null &&
                              _pollVoteInFlight.contains(message.id!),
                          onSenderTap: () =>
                              unawaited(_openSenderProfile(message)),
                        ),
                      ),
                    );
                  },
                  itemCount: timeline.length,
                ),
              ),
              if (readOnly)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(CupertinoIcons.lock_fill, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _currentGroup.readOnlyReason ??
                                'Bu gruptan ayrıldın. Sadece eski mesajları görebilirsin.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: composerBorderColor),
                ),
                child: Column(
                  children: [
                    if (replyTo != null || pendingAttachment != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0x66313E52)
                              : AppColors.sunrise.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              pendingAttachment != null
                                  ? CupertinoIcons.paperclip
                                  : CupertinoIcons.reply,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: pendingAttachment != null
                                  ? Row(
                                      children: [
                                        if (_isImageAttachment(
                                          pendingAttachment!,
                                        ))
                                          Container(
                                            width: 34,
                                            height: 34,
                                            margin: const EdgeInsets.only(
                                              right: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              image: DecorationImage(
                                                image: NetworkImage(
                                                  _attachmentUrl(
                                                    pendingAttachment!,
                                                  ),
                                                ),
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          ),
                                        Expanded(
                                          child: Text(
                                            _formatBytes(
                                              pendingAttachmentBytes,
                                            ),
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      'Yanıt: $replyTo',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() {
                                replyTo = null;
                                pendingAttachment = null;
                                pendingAttachmentBytes = null;
                              }),
                              child: const Icon(CupertinoIcons.xmark, size: 16),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FloatingIconButton(
                          icon: CupertinoIcons.plus,
                          onTap: () {
                            if (readOnly) return;
                            unawaited(_onPlusTapped());
                          },
                          size: 42,
                          opacity: _showAttachmentTray ? 0.9 : 0.5,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? theme.colorScheme.surface.withValues(
                                      alpha: 0.95,
                                    )
                                  : Colors.white.withValues(alpha: 0.52),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  onPressed: readOnly
                                      ? null
                                      : () => unawaited(_openCustomCamera()),
                                  icon: const Icon(
                                    CupertinoIcons.camera_fill,
                                    size: 18,
                                  ),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: messageController,
                                    focusNode: _composerFocusNode,
                                    enabled: !readOnly,
                                    onTap: () {
                                      if (_showAttachmentTray) {
                                        setState(() => _showAttachmentTray = false);
                                      }
                                    },
                                    onChanged: (_) => setState(() {}),
                                    minLines: 1,
                                    maxLines: 4,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      height: 1.3,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Mesaj',
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      contentPadding: EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: FloatingActionButton(
                            heroTag: null,
                            elevation: 0,
                            onPressed: canSend
                                ? () => unawaited(_sendMessage())
                                : null,
                            child: const Icon(
                              CupertinoIcons.arrow_up,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: _showAttachmentTray && !readOnly
                          ? Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: _AttachmentTray(
                                onPhotosTap: () => unawaited(_pickMediaAttachment()),
                                onCameraTap: () => unawaited(_openCustomCamera()),
                                onDocumentTap: () =>
                                    unawaited(_pickDocumentAttachment()),
                                onPollTap: () => unawaited(_openPollComposer()),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
          if (_showJumpToBottom)
            Positioned(
              right: 10,
              bottom: 92,
              child: FloatingActionButton.small(
                heroTag: null,
                onPressed: _scrollToBottom,
                child: const Icon(CupertinoIcons.chevron_down),
              ),
            ),
        ],
      ),
    );
  }
}

enum _ChatTimelineType { date, unread, message }

class _ChatTimelineEntry {
  const _ChatTimelineEntry._({required this.type, this.label, this.message});

  const _ChatTimelineEntry.date(String label)
    : this._(type: _ChatTimelineType.date, label: label);
  const _ChatTimelineEntry.unread(String label)
    : this._(type: _ChatTimelineType.unread, label: label);
  const _ChatTimelineEntry.message(ChatMessage message)
    : this._(type: _ChatTimelineType.message, message: message);

  final _ChatTimelineType type;
  final String? label;
  final ChatMessage? message;
}

class _TimelineChip extends StatelessWidget {
  const _TimelineChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0x70303F56)
                : Colors.white.withValues(alpha: 0.52),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ),
      ),
    );
  }
}

class _UnreadDivider extends StatelessWidget {
  const _UnreadDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
          const SizedBox(width: 8),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

class _OverlayReactionBar extends StatelessWidget {
  const _OverlayReactionBar({
    required this.reactions,
    required this.currentReaction,
    required this.onSelected,
    this.onRemove,
  });

  final List<String> reactions;
  final String? currentReaction;
  final ValueChanged<String> onSelected;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xE6222A35) : const Color(0xF3FFFFFF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final emoji in reactions)
            _ReactionIconButton(
              emoji: emoji,
              selected: currentReaction == emoji,
              onTap: () => onSelected(emoji),
            ),
          if (onRemove != null)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _SmallRoundIconButton(
                icon: CupertinoIcons.xmark,
                onTap: onRemove!,
              ),
            ),
        ],
      ),
    );
  }
}

class _ReactionIconButton extends StatefulWidget {
  const _ReactionIconButton({
    required this.emoji,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ReactionIconButton> createState() => _ReactionIconButtonState();
}

class _ReactionIconButtonState extends State<_ReactionIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      duration: const Duration(milliseconds: 110),
      scale: _pressed ? 0.9 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () async {
            await HapticFeedback.selectionClick();
            widget.onTap();
          },
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.selected
                  ? Colors.white.withValues(alpha: 0.16)
                  : null,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(widget.emoji, style: const TextStyle(fontSize: 26)),
          ),
        ),
      ),
    );
  }
}

class _SmallRoundIconButton extends StatefulWidget {
  const _SmallRoundIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_SmallRoundIconButton> createState() => _SmallRoundIconButtonState();
}

class _SmallRoundIconButtonState extends State<_SmallRoundIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedScale(
      duration: const Duration(milliseconds: 110),
      scale: _pressed ? 0.9 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () async {
            await HapticFeedback.selectionClick();
            widget.onTap();
          },
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.black.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Icon(widget.icon, size: 16),
          ),
        ),
      ),
    );
  }
}

class _OverlayActionItem {
  const _OverlayActionItem({
    required this.label,
    required this.icon,
    required this.value,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final String value;
  final bool destructive;
}

class _OverlayActionSheet extends StatelessWidget {
  const _OverlayActionSheet({
    required this.width,
    required this.items,
    required this.onSelected,
  });

  final double width;
  final List<_OverlayActionItem> items;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xE6222A35) : const Color(0xF3FFFFFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++)
            _OverlayActionRow(
              item: items[i],
              showDivider: i != items.length - 1,
              onTap: () => onSelected(items[i].value),
            ),
        ],
      ),
    );
  }
}

class _OverlayActionRow extends StatefulWidget {
  const _OverlayActionRow({
    required this.item,
    required this.showDivider,
    required this.onTap,
  });

  final _OverlayActionItem item;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  State<_OverlayActionRow> createState() => _OverlayActionRowState();
}

class _OverlayActionRowState extends State<_OverlayActionRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = widget.item.destructive
        ? AppColors.coral
        : theme.colorScheme.onSurface;
    return AnimatedScale(
      duration: const Duration(milliseconds: 110),
      scale: _pressed ? 0.985 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            await HapticFeedback.selectionClick();
            widget.onTap();
          },
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              border: widget.showDivider
                  ? Border(
                      bottom: BorderSide(
                        color: theme.colorScheme.outline.withValues(
                          alpha: 0.32,
                        ),
                      ),
                    )
                  : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.item.label,
                    style: theme.textTheme.titleMedium?.copyWith(color: color),
                  ),
                ),
                Icon(widget.item.icon, size: 20, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.showSenderName,
    required this.showSenderAvatar,
    required this.reserveAvatarSpace,
    required this.isReadByPeer,
    this.reaction,
    this.onImageTap,
    this.onAttachmentTap,
    this.onImageLayoutSettled,
    this.onPollVote,
    this.isPollVoting = false,
    this.onSenderTap,
  });

  final ChatMessage message;
  final bool showSenderName;
  final bool showSenderAvatar;
  final bool reserveAvatarSpace;
  final bool isReadByPeer;
  final String? reaction;
  final VoidCallback? onImageTap;
  final VoidCallback? onAttachmentTap;
  final VoidCallback? onImageLayoutSettled;
  final ValueChanged<String>? onPollVote;
  final bool isPollVoting;
  final VoidCallback? onSenderTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (message.isSystem) {
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0x7A32435B)
                : Colors.white.withValues(alpha: 0.58),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            message.message,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }

    final alignment = message.isMe
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;
    final hasImageAttachment =
        message.attachment != null && _isImageAttachment(message.attachment!);
    final hasOnlyImage =
        hasImageAttachment &&
        (message.message.trim().isEmpty) &&
        message.replyTo == null &&
        !(message.messageType == 'poll' && message.payload != null);
    final bubbleColor = message.isMe
        ? AppColors.teal
        : (isDark
              ? const Color(0xCC2A394F)
              : Colors.white.withValues(alpha: 0.65));

    return Column(
      crossAxisAlignment: alignment,
      children: [
        if (showSenderName)
          Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 8),
            child: GestureDetector(
              onTap: onSenderTap,
              behavior: HitTestBehavior.opaque,
              child: Text(
                message.sender,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(fontSize: 11.5),
              ),
            ),
          ),
        Row(
          mainAxisAlignment: message.isMe
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (showSenderAvatar)
              GestureDetector(
                onTap: onSenderTap,
                child: Container(
                  width: 30,
                  height: 30,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [AppColors.ink, AppColors.teal],
                    ),
                    image:
                        (message.senderAvatarPath != null &&
                            message.senderAvatarPath!.isNotEmpty)
                        ? DecorationImage(
                            image: NetworkImage(message.senderAvatarPath!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child:
                      (message.senderAvatarPath == null ||
                          message.senderAvatarPath!.isEmpty)
                      ? const Icon(
                          CupertinoIcons.person_fill,
                          color: Colors.white,
                          size: 16,
                        )
                      : null,
                ),
              ),
            if (!showSenderAvatar && reserveAvatarSpace)
              const SizedBox(width: 38),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.74,
                ),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: hasOnlyImage ? 4 : 11,
                    vertical: hasOnlyImage ? 4 : 7,
                  ),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(message.isMe ? 18 : 6),
                      bottomRight: Radius.circular(message.isMe ? 6 : 18),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (message.replyTo != null) ...[
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            message.replyTo!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (message.messageType == 'poll' &&
                          message.payload != null) ...[
                        _PollMessageCard(
                          payload: message.payload!,
                          currentUserId: SupabaseService.currentUserId,
                          isMe: message.isMe,
                          isVoting: isPollVoting,
                          onVote: onPollVote,
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (message.attachment != null) ...[
                        if (_isImageAttachment(message.attachment!)) ...[
                          GestureDetector(
                            onTap: onImageTap,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: _ChatBubbleImageAttachment(
                                key: ValueKey(message.attachment!),
                                attachmentRef: message.attachment!,
                                onLayoutSettled: onImageLayoutSettled,
                                errorBuilder: (context, error, stackTrace) =>
                                    Container(
                                      height: 120,
                                      width: 220,
                                      alignment: Alignment.center,
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : Colors.black.withValues(
                                              alpha: 0.08,
                                            ),
                                      child: const Text('Görsel yüklenemedi'),
                                    ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ] else ...[
                          GestureDetector(
                            onTap: onAttachmentTap,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const TagBadge(
                                  label: 'Ek dosya',
                                  variant: TagBadgeVariant.unread,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _attachmentLabel(message.attachment!),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                      if (message.message.trim().isNotEmpty) ...[
                        SelectableText(
                          message.message,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                fontSize: 14.5,
                                height: 1.2,
                                color: message.isMe
                                    ? Colors.white
                                    : (isDark
                                          ? AppColors.textPrimary(true)
                                          : AppColors.ink),
                                fontStyle:
                                    message.message.trim() == 'Bu mesaj silindi'
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                              ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            message.time,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontSize: 10.5,
                                  color: message.isMe
                                      ? Colors.white70
                                      : (isDark
                                            ? AppColors.textSecondary(true)
                                            : AppColors.slate),
                                ),
                          ),
                          if (message.isMe) ...[
                            const SizedBox(width: 4),
                            Icon(
                              _sendStatusIcon(
                                message.sendStatus,
                                isReadByPeer: isReadByPeer,
                              ),
                              size: 12,
                              color: message.sendStatus == ChatSendStatus.failed
                                  ? AppColors.coral
                                  : (isReadByPeer
                                        ? Colors.white
                                        : Colors.white70),
                            ),
                          ],
                        ],
                      ),
                      if (message.sendStatus == ChatSendStatus.failed) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Gönderilemedi',
                          style: Theme.of(context).textTheme.bodySmall!
                              .copyWith(
                                color: AppColors.coral,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (reaction != null)
          Padding(
            padding: EdgeInsets.only(
              top: 3,
              right: message.isMe ? 0 : 44,
              left: message.isMe ? 44 : 0,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(reaction!, style: const TextStyle(fontSize: 14)),
            ),
          ),
      ],
    );
  }
}

class _CachedAttachmentImage extends StatefulWidget {
  const _CachedAttachmentImage({
    required this.attachmentRef,
    required this.width,
    required this.height,
    required this.fit,
    required this.errorBuilder,
  });

  final String attachmentRef;
  final double width;
  final double height;
  final BoxFit fit;
  final Widget Function(BuildContext, Object, StackTrace?) errorBuilder;

  @override
  State<_CachedAttachmentImage> createState() => _CachedAttachmentImageState();
}

class _CachedAttachmentImageState extends State<_CachedAttachmentImage> {
  late Future<File> _localFuture;

  @override
  void initState() {
    super.initState();
    _localFuture = MediaCacheService.ensureLocal(widget.attachmentRef);
  }

  @override
  void didUpdateWidget(covariant _CachedAttachmentImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachmentRef != widget.attachmentRef) {
      _localFuture = MediaCacheService.ensureLocal(widget.attachmentRef);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File>(
      future: _localFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Container(
            width: widget.width,
            height: widget.height,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return widget.errorBuilder(
            context,
            snapshot.error ?? 'download_failed',
            null,
          );
        }
        return Image.file(
          snapshot.data!,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          gaplessPlayback: true,
        );
      },
    );
  }
}

class _ChatBubbleImageAttachment extends StatefulWidget {
  const _ChatBubbleImageAttachment({
    super.key,
    required this.attachmentRef,
    required this.errorBuilder,
    this.onLayoutSettled,
  });

  final String attachmentRef;
  final Widget Function(BuildContext, Object, StackTrace?) errorBuilder;
  final VoidCallback? onLayoutSettled;

  @override
  State<_ChatBubbleImageAttachment> createState() =>
      _ChatBubbleImageAttachmentState();
}

class _ChatBubbleImageAttachmentState extends State<_ChatBubbleImageAttachment> {
  static final Map<String, Size> _sizeCache = <String, Size>{};

  late Future<File> _localFuture;
  Future<Size>? _sizeFuture;
  Size? _lastReportedDisplaySize;

  @override
  void initState() {
    super.initState();
    _localFuture = MediaCacheService.ensureLocal(widget.attachmentRef);
  }

  @override
  void didUpdateWidget(covariant _ChatBubbleImageAttachment oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachmentRef != widget.attachmentRef) {
      _localFuture = MediaCacheService.ensureLocal(widget.attachmentRef);
      _sizeFuture = null;
    }
  }

  Future<Size> _readImageSize(File file) {
    final cached = _sizeCache[widget.attachmentRef];
    if (cached != null) {
      return Future<Size>.value(cached);
    }
    return _sizeFuture ??= (() async {
      final bytes = await file.readAsBytes();
      final image = await decodeImageFromList(bytes);
      final size = Size(image.width.toDouble(), image.height.toDouble());
      _sizeCache[widget.attachmentRef] = size;
      return size;
    })();
  }

  Size _displaySizeFor(Size? sourceSize) {
    final sourceW = sourceSize?.width ?? 1;
    final sourceH = sourceSize?.height ?? 1;
    final safeW = sourceW <= 0 ? 1 : sourceW;
    final safeH = sourceH <= 0 ? 1 : sourceH;
    final ratio = safeW / safeH;

    const maxW = 240.0;
    const maxH = 320.0;
    var displayW = maxW;
    var displayH = displayW / ratio;
    if (displayH > maxH) {
      displayH = maxH;
      displayW = displayH * ratio;
    }
    if (displayW < 96) {
      displayW = 96;
      displayH = displayW / ratio;
    }
    return Size(displayW, displayH);
  }

  void _notifyLayoutIfNeeded(Size displaySize) {
    if (widget.onLayoutSettled == null) return;
    final last = _lastReportedDisplaySize;
    if (last != null &&
        (last.width - displaySize.width).abs() < 0.5 &&
        (last.height - displaySize.height).abs() < 0.5) {
      return;
    }
    _lastReportedDisplaySize = displaySize;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onLayoutSettled?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File>(
      future: _localFuture,
      builder: (context, fileSnap) {
        final cachedSize = _sizeCache[widget.attachmentRef];
        final cachedDisplay = _displaySizeFor(cachedSize);
        if (fileSnap.connectionState != ConnectionState.done) {
          return Container(
            width: cachedSize == null ? 210 : cachedDisplay.width,
            height: cachedSize == null ? 210 : cachedDisplay.height,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        if (fileSnap.hasError || !fileSnap.hasData) {
          return widget.errorBuilder(
            context,
            fileSnap.error ?? 'download_failed',
            null,
          );
        }

        final file = fileSnap.data!;
        return FutureBuilder<Size>(
          future: _readImageSize(file),
          builder: (context, sizeSnap) {
            final displaySize = _displaySizeFor(sizeSnap.data ?? cachedSize);
            _notifyLayoutIfNeeded(displaySize);

            return Image.file(
              file,
              width: displaySize.width,
              height: displaySize.height,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            );
          },
        );
      },
    );
  }
}

class _ChatImageViewerPage extends StatefulWidget {
  const _ChatImageViewerPage({
    required this.imageAttachments,
    required this.initialIndex,
  });

  final List<String> imageAttachments;
  final int initialIndex;

  @override
  State<_ChatImageViewerPage> createState() => _ChatImageViewerPageState();
}

class _ChatImageViewerPageState extends State<_ChatImageViewerPage> {
  late final PageController _pageController;
  late int _index;
  double _verticalDragOffset = 0;
  double _currentScale = 1;
  bool _savingToGallery = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _saveCurrentToGallery() async {
    if (_savingToGallery) return;
    setState(() => _savingToGallery = true);
    final attachmentRef = widget.imageAttachments[_index];
    try {
      final result = await MediaCacheService.exportToGallery(
        attachmentRef,
        preferredType: MediaAttachmentType.image,
      );
      if (!mounted) return;
      final message = switch (result) {
        GalleryExportResult.saved => 'Galeriye kaydedildi.',
        GalleryExportResult.alreadySaved =>
          'Bu fotoğraf daha önce galeriye kaydedildi.',
        GalleryExportResult.permissionDenied =>
          'Galeri izni kapalı. Ayarlardan izin vermen gerekiyor.',
        GalleryExportResult.unsupported =>
          'Bu dosya türü galeriye kaydedilemiyor.',
        GalleryExportResult.failed =>
          'Galeriye kaydetme başarısız oldu.',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      if (result == GalleryExportResult.permissionDenied) {
        await _showGalleryPermissionSheet();
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Galeriye kaydetme hatası: $error')));
    } finally {
      if (mounted) {
        setState(() => _savingToGallery = false);
      }
    }
  }

  Future<void> _showGalleryPermissionSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF131313),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Galeri izni kapalı',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Fotoğrafı kaydetmek için uygulama izinlerinde Fotoğraflar erişimini aç.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                        child: const Text('Kapat'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          AppSettings.openAppSettings();
                        },
                        child: const Text('Ayarları aç'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final dragRatio = (_verticalDragOffset.abs() / 320).clamp(0.0, 1.0);
    final backgroundOpacity = 1 - (dragRatio * 0.55);
    final dragScale = 1 - (dragRatio * 0.14);
    final topInset = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: backgroundOpacity),
      body: Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onVerticalDragUpdate: (details) {
              if (_currentScale > 1.01) return;
              setState(() {
                _verticalDragOffset += details.delta.dy;
              });
            },
            onVerticalDragEnd: (details) {
              if (_currentScale > 1.01) return;
              final shouldClose =
                  _verticalDragOffset.abs() > 140 ||
                  details.primaryVelocity != null &&
                      details.primaryVelocity!.abs() > 950;
              if (shouldClose) {
                Navigator.of(context).pop();
                return;
              }
              setState(() {
                _verticalDragOffset = 0;
              });
            },
            child: Transform.translate(
              offset: Offset(0, _verticalDragOffset),
              child: Transform.scale(
                scale: dragScale,
                child: PageView.builder(
                  controller: _pageController,
                  physics: _currentScale > 1.01
                      ? const NeverScrollableScrollPhysics()
                      : const BouncingScrollPhysics(),
                  itemCount: widget.imageAttachments.length,
                  onPageChanged: (value) => setState(() {
                    _index = value;
                    _currentScale = 1;
                    _verticalDragOffset = 0;
                  }),
                  itemBuilder: (context, index) {
                    final raw = widget.imageAttachments[index];
                    return Center(
                      child: _ZoomableChatImage(
                        attachmentRef: raw,
                        onScaleChanged: (scale) {
                          if (_index != index) return;
                          if (_currentScale == scale) return;
                          setState(() {
                            _currentScale = scale;
                            if (scale > 1.01 && _verticalDragOffset != 0) {
                              _verticalDragOffset = 0;
                            }
                          });
                        },
                        errorBuilder: (context, error, stackTrace) =>
                            const Padding(
                              padding: EdgeInsets.all(20),
                              child: Text(
                                'Görsel yüklenemedi',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          Positioned(
            top: topInset + 8,
            left: 8,
            right: 8,
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(CupertinoIcons.back, color: Colors.white),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => unawaited(_saveCurrentToGallery()),
                  icon: _savingToGallery
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CupertinoActivityIndicator(
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          CupertinoIcons.arrow_down_to_line,
                          color: Colors.white,
                        ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_index + 1}/${widget.imageAttachments.length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 96,
                child: Column(
                  children: [
                    Container(
                      height: 24,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.45),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.55),
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: widget.imageAttachments.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final selected = index == _index;
                            final ref = widget.imageAttachments[index];
                            return GestureDetector(
                              onTap: () {
                                _pageController.animateToPage(
                                  index,
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOut,
                                );
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                width: 58,
                                height: 58,
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: selected
                                        ? const Color(0xFF25D366)
                                        : Colors.white.withValues(alpha: 0.2),
                                    width: selected ? 2 : 1,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: _CachedAttachmentImage(
                                    attachmentRef: ref,
                                    width: 54,
                                    height: 54,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: Colors.black.withValues(alpha: 0.25),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomableChatImage extends StatefulWidget {
  const _ZoomableChatImage({
    required this.attachmentRef,
    required this.onScaleChanged,
    required this.errorBuilder,
  });

  final String attachmentRef;
  final ValueChanged<double> onScaleChanged;
  final Widget Function(BuildContext, Object, StackTrace?) errorBuilder;

  @override
  State<_ZoomableChatImage> createState() => _ZoomableChatImageState();
}

class _ZoomableChatImageState extends State<_ZoomableChatImage>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformationController =
      TransformationController();
  TapDownDetails? _doubleTapDetails;
  late Future<File> _localFuture;
  late final AnimationController _zoomAnimationController;
  Animation<Matrix4>? _zoomAnimation;

  @override
  void initState() {
    super.initState();
    _localFuture = MediaCacheService.ensureLocal(widget.attachmentRef);
    _zoomAnimationController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 220),
        )..addListener(() {
          final value = _zoomAnimation?.value;
          if (value == null) return;
          _transformationController.value = value;
          _notifyScale();
        });
  }

  @override
  void didUpdateWidget(covariant _ZoomableChatImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachmentRef != widget.attachmentRef) {
      _localFuture = MediaCacheService.ensureLocal(widget.attachmentRef);
      _transformationController.value = Matrix4.identity();
      _notifyScale();
    }
  }

  @override
  void dispose() {
    _zoomAnimationController.dispose();
    _transformationController.dispose();
    super.dispose();
  }

  void _animateToMatrix(Matrix4 target) {
    _zoomAnimation =
        Matrix4Tween(
          begin: _transformationController.value,
          end: target,
        ).animate(
          CurvedAnimation(
            parent: _zoomAnimationController,
            curve: Curves.easeOut,
          ),
        );
    _zoomAnimationController
      ..stop()
      ..forward(from: 0);
  }

  void _notifyScale() {
    widget.onScaleChanged(
      _transformationController.value.getMaxScaleOnAxis().clamp(1.0, 4.0),
    );
  }

  void _handleDoubleTap() {
    final details = _doubleTapDetails;
    if (details == null) return;

    final current = _transformationController.value.getMaxScaleOnAxis();
    if (current > 1.2) {
      _animateToMatrix(Matrix4.identity());
      return;
    }

    const targetScale = 2.6;
    final position = details.localPosition;
    final shiftX = (1 - targetScale) * position.dx;
    final shiftY = (1 - targetScale) * position.dy;

    final zoomed = Matrix4.identity();
    zoomed.setEntry(0, 0, targetScale);
    zoomed.setEntry(1, 1, targetScale);
    zoomed.setEntry(0, 3, shiftX);
    zoomed.setEntry(1, 3, shiftY);
    _animateToMatrix(zoomed);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File>(
      future: _localFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Container(
            width: double.infinity,
            height: double.infinity,
            color: Colors.black.withValues(alpha: 0.2),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return widget.errorBuilder(
            context,
            snapshot.error ?? 'download_failed',
            null,
          );
        }
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTapDown: (details) => _doubleTapDetails = details,
          onDoubleTap: _handleDoubleTap,
          child: InteractiveViewer(
            transformationController: _transformationController,
            minScale: 1,
            maxScale: 4,
            onInteractionUpdate: (_) => _notifyScale(),
            onInteractionEnd: (_) => _notifyScale(),
            child: Image.file(
              snapshot.data!,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        );
      },
    );
  }
}

class _AttachmentTray extends StatelessWidget {
  const _AttachmentTray({
    required this.onPhotosTap,
    required this.onCameraTap,
    required this.onDocumentTap,
    required this.onPollTap,
  });

  final VoidCallback onPhotosTap;
  final VoidCallback onCameraTap;
  final VoidCallback onDocumentTap;
  final VoidCallback onPollTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF152132) : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _AttachmentTrayItem(
              icon: CupertinoIcons.photo,
              label: 'Fotoğraflar',
              color: const Color(0xFF3E7BFA),
              onTap: onPhotosTap,
            ),
          ),
          Expanded(
            child: _AttachmentTrayItem(
              icon: CupertinoIcons.camera_fill,
              label: 'Kamera',
              color: const Color(0xFF31A8AD),
              onTap: onCameraTap,
            ),
          ),
          Expanded(
            child: _AttachmentTrayItem(
              icon: CupertinoIcons.doc,
              label: 'Belge',
              color: const Color(0xFF7965F1),
              onTap: onDocumentTap,
            ),
          ),
          Expanded(
            child: _AttachmentTrayItem(
              icon: CupertinoIcons.chart_bar_alt_fill,
              label: 'Anket',
              color: const Color(0xFFEF8C37),
              onTap: onPollTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentTrayItem extends StatelessWidget {
  const _AttachmentTrayItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PollDraft {
  const _PollDraft({required this.question, required this.options});

  final String question;
  final List<String> options;

  Map<String, dynamic> toPayload() {
    final idSeed = DateTime.now().millisecondsSinceEpoch;
    return {
      'question': question,
      'options': [
        for (var i = 0; i < options.length; i++)
          {'id': 'opt_${idSeed}_$i', 'text': options[i], 'voters': <String>[]},
      ],
    };
  }
}

class _PollComposerSheet extends StatefulWidget {
  const _PollComposerSheet();

  @override
  State<_PollComposerSheet> createState() => _PollComposerSheetState();
}

class _PollComposerSheetState extends State<_PollComposerSheet> {
  final TextEditingController _questionController = TextEditingController();
  final List<TextEditingController> _optionControllers = [
    TextEditingController(),
    TextEditingController(),
  ];

  @override
  void dispose() {
    _questionController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get _canSubmit {
    final question = _questionController.text.trim();
    final options = _optionControllers
        .map((controller) => controller.text.trim())
        .where((text) => text.isNotEmpty)
        .toList();
    return question.isNotEmpty && options.length >= 2;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        12,
        14,
        14 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Anket oluştur', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            TextField(
              controller: _questionController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Soru',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < _optionControllers.length; i++) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _optionControllers[i],
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Seçenek ${i + 1}',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  if (_optionControllers.length > 2)
                    IconButton(
                      onPressed: () {
                        final removed = _optionControllers.removeAt(i);
                        removed.dispose();
                        setState(() {});
                      },
                      icon: const Icon(CupertinoIcons.minus_circle_fill),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            TextButton.icon(
              onPressed: _optionControllers.length >= 6
                  ? null
                  : () {
                      _optionControllers.add(TextEditingController());
                      setState(() {});
                    },
              icon: const Icon(CupertinoIcons.add),
              label: const Text('Seçenek ekle'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Vazgeç'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: !_canSubmit
                        ? null
                        : () {
                            final draft = _PollDraft(
                              question: _questionController.text.trim(),
                              options: _optionControllers
                                  .map((controller) => controller.text.trim())
                                  .where((text) => text.isNotEmpty)
                                  .toList(),
                            );
                            Navigator.of(context).pop(draft);
                          },
                    child: const Text('Gönder'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PollMessageCard extends StatelessWidget {
  const _PollMessageCard({
    required this.payload,
    required this.currentUserId,
    required this.isMe,
    required this.isVoting,
    this.onVote,
  });

  final Map<String, dynamic> payload;
  final String? currentUserId;
  final bool isMe;
  final bool isVoting;
  final ValueChanged<String>? onVote;

  @override
  Widget build(BuildContext context) {
    final question = (payload['question'] as String?)?.trim() ?? 'Anket';
    final options = (payload['options'] as List?) ?? const <dynamic>[];
    final parsedOptions = options
        .whereType<Map>()
        .map((raw) => raw.cast<String, dynamic>())
        .toList();
    final totalVotes = parsedOptions.fold<int>(
      0,
      (sum, option) =>
          sum + (((option['voters'] as List?) ?? const <dynamic>[]).length),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          question,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: isMe ? Colors.white : null,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        for (final option in parsedOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _PollOptionTile(
              option: option,
              totalVotes: totalVotes,
              currentUserId: currentUserId,
              isMe: isMe,
              isVoting: isVoting,
              onTap: onVote,
            ),
          ),
        Text(
          '$totalVotes oy',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: isMe ? Colors.white70 : null,
              ),
        ),
      ],
    );
  }
}

class _PollOptionTile extends StatelessWidget {
  const _PollOptionTile({
    required this.option,
    required this.totalVotes,
    required this.currentUserId,
    required this.isMe,
    required this.isVoting,
    this.onTap,
  });

  final Map<String, dynamic> option;
  final int totalVotes;
  final String? currentUserId;
  final bool isMe;
  final bool isVoting;
  final ValueChanged<String>? onTap;

  @override
  Widget build(BuildContext context) {
    final id = (option['id'] as String?) ?? '';
    final text = (option['text'] as String?) ?? 'Seçenek';
    final voters = ((option['voters'] as List?) ?? const <dynamic>[])
        .whereType<String>()
        .toList();
    final votes = voters.length;
    final ratio = totalVotes > 0 ? votes / totalVotes : 0.0;
    final voted = currentUserId != null && voters.contains(currentUserId);

    return InkWell(
      onTap: (id.isEmpty || isVoting || onTap == null) ? null : () => onTap!(id),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: isMe
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.black.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: voted
              ? Border.all(color: const Color(0xFF25D366), width: 1.2)
              : null,
        ),
        child: Stack(
          children: [
            if (ratio > 0)
              Positioned.fill(
                child: FractionallySizedBox(
                  widthFactor: ratio,
                  alignment: Alignment.centerLeft,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF25D366).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: isMe ? Colors.white : null,
                        ),
                  ),
                ),
                if (isVoting)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else ...[
                  if (voted)
                    const Icon(
                      CupertinoIcons.check_mark_circled_solid,
                      size: 16,
                      color: Color(0xFF25D366),
                    ),
                  const SizedBox(width: 6),
                  Text(
                    '$votes',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: isMe ? Colors.white70 : null,
                        ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _CapturedMediaType { image, video }

class _CapturedMediaResult {
  const _CapturedMediaResult({required this.file, required this.type});

  final File file;
  final _CapturedMediaType type;
}

enum _CameraCaptureMode { photo, video }

class _ChatCameraPage extends StatefulWidget {
  const _ChatCameraPage();

  @override
  State<_ChatCameraPage> createState() => _ChatCameraPageState();
}

class _ChatCameraPageState extends State<_ChatCameraPage>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = <CameraDescription>[];
  int _cameraIndex = 0;
  FlashMode _flashMode = FlashMode.off;
  _CameraCaptureMode _mode = _CameraCaptureMode.photo;
  bool _initializing = true;
  bool _recording = false;
  bool _working = false;
  List<AssetEntity> _recentAssets = <AssetEntity>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_bootstrap());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(controller.dispose());
      _controller = null;
      return;
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(_initializeController(_cameraIndex));
    }
  }

  Future<void> _bootstrap() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isNotEmpty) {
        await _initializeController(0);
      }
      await _loadRecentAssets();
    } finally {
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<void> _initializeController(int cameraIndex) async {
    if (_cameras.isEmpty) return;
    final old = _controller;
    if (old != null) {
      await old.dispose();
    }
    final index = cameraIndex.clamp(0, _cameras.length - 1);
    final controller = CameraController(
      _cameras[index],
      ResolutionPreset.high,
      enableAudio: true,
    );
    await controller.initialize();
    await controller.setFlashMode(_flashMode);
    if (!mounted) {
      await controller.dispose();
      return;
    }
    setState(() {
      _cameraIndex = index;
      _controller = controller;
    });
  }

  Future<void> _loadRecentAssets() async {
    final permission = await PhotoManager.requestPermissionExtend();
    if (!permission.isAuth && !permission.hasAccess) return;
    final paths = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      hasAll: true,
      filterOption: FilterOptionGroup(
        imageOption: const FilterOption(sizeConstraint: SizeConstraint()),
        videoOption: const FilterOption(sizeConstraint: SizeConstraint()),
        orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
      ),
    );
    if (paths.isEmpty) return;
    final assets = await paths.first.getAssetListPaged(page: 0, size: 24);
    if (!mounted) return;
    setState(() => _recentAssets = assets);
  }

  Future<void> _captureOrToggleVideo() async {
    final controller = _controller;
    if (_working || controller == null || !controller.value.isInitialized) {
      return;
    }
    setState(() => _working = true);
    try {
      if (_mode == _CameraCaptureMode.photo) {
        final file = await controller.takePicture();
        if (!mounted) return;
        Navigator.of(context).pop(
          _CapturedMediaResult(
            file: File(file.path),
            type: _CapturedMediaType.image,
          ),
        );
        return;
      }

      if (!_recording) {
        await controller.startVideoRecording();
        if (!mounted) return;
        setState(() => _recording = true);
      } else {
        final file = await controller.stopVideoRecording();
        if (!mounted) return;
        Navigator.of(context).pop(
          _CapturedMediaResult(
            file: File(file.path),
            type: _CapturedMediaType.video,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Kamera işlemi başarısız oldu.')));
      }
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final modes = <FlashMode>[FlashMode.off, FlashMode.auto, FlashMode.always];
    final currentIndex = modes.indexOf(_flashMode);
    final nextMode = modes[(currentIndex + 1) % modes.length];
    try {
      await controller.setFlashMode(nextMode);
      if (!mounted) return;
      setState(() => _flashMode = nextMode);
    } catch (_) {
      // Ignore unsupported flash mode.
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    final next = (_cameraIndex + 1) % _cameras.length;
    await _initializeController(next);
  }

  Future<void> _pickRecentAsset(AssetEntity asset) async {
    final file = await asset.file;
    if (!mounted || file == null) return;
    final isVideo = asset.type == AssetType.video;
    Navigator.of(context).pop(
      _CapturedMediaResult(
        file: file,
        type: isVideo ? _CapturedMediaType.video : _CapturedMediaType.image,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final previewReady = controller != null && controller.value.isInitialized;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (previewReady)
            CameraPreview(controller)
          else
            const Center(child: CircularProgressIndicator()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(CupertinoIcons.xmark, color: Colors.white),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _toggleFlash,
                    icon: Icon(
                      switch (_flashMode) {
                        FlashMode.auto => CupertinoIcons.bolt_badge_a_fill,
                        FlashMode.always => CupertinoIcons.bolt_fill,
                        _ => CupertinoIcons.bolt_slash_fill,
                      },
                      color: Colors.white,
                    ),
                  ),
                  IconButton(
                    onPressed: _switchCamera,
                    icon: const Icon(
                      CupertinoIcons.camera_rotate_fill,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 62,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      scrollDirection: Axis.horizontal,
                      itemCount: _recentAssets.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, index) {
                        final asset = _recentAssets[index];
                        return GestureDetector(
                          onTap: () => unawaited(_pickRecentAsset(asset)),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: _AssetThumb(asset: asset),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(width: 60),
                      GestureDetector(
                        onTap: () => unawaited(_captureOrToggleVideo()),
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 5),
                            color: _recording
                                ? const Color(0xFFE53935)
                                : Colors.transparent,
                          ),
                          child: Center(
                            child: Container(
                              width: _recording ? 24 : 62,
                              height: _recording ? 24 : 62,
                              decoration: BoxDecoration(
                                color: _recording
                                    ? Colors.white
                                    : const Color(0xFFEDEDED),
                                borderRadius: BorderRadius.circular(
                                  _recording ? 6 : 40,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 60),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _ModePill(
                        label: 'PHOTO',
                        selected: _mode == _CameraCaptureMode.photo,
                        onTap: () => setState(() {
                          _mode = _CameraCaptureMode.photo;
                          _recording = false;
                        }),
                      ),
                      const SizedBox(width: 8),
                      _ModePill(
                        label: 'VIDEO',
                        selected: _mode == _CameraCaptureMode.video,
                        onTap: () => setState(() => _mode = _CameraCaptureMode.video),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_initializing)
            const IgnorePointer(
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF25D366) : Colors.black45,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 12,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}

class _AssetThumb extends StatelessWidget {
  const _AssetThumb({required this.asset});

  final AssetEntity asset;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: asset.thumbnailDataWithSize(const ThumbnailSize(160, 160)),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return Container(
            width: 56,
            height: 56,
            color: Colors.white10,
          );
        }
        return Image.memory(
          bytes,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        );
      },
    );
  }
}

IconData _sendStatusIcon(ChatSendStatus status, {required bool isReadByPeer}) {
  return switch (status) {
    ChatSendStatus.sending => CupertinoIcons.clock,
    ChatSendStatus.sent =>
      isReadByPeer ? Icons.done_all_rounded : Icons.done_rounded,
    ChatSendStatus.failed => CupertinoIcons.exclamationmark_circle,
  };
}

String _attachmentLabel(String raw) {
  final path = raw.contains(':') ? raw.split(':').last : raw;
  final normalized = path.replaceAll('\\', '/');
  final segments = normalized.split('/');
  return segments.isNotEmpty ? segments.last : raw;
}

String _formatBytes(int? bytes) {
  if (bytes == null || bytes <= 0) return 'Dosya';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(1)} MB';
}

bool _isImageAttachment(String raw) {
  final path = raw.contains(':') ? raw.split(':').last : raw;
  final lower = path.toLowerCase();
  return lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.png') ||
      lower.endsWith('.webp') ||
      lower.endsWith('.heic') ||
      lower.endsWith('.heif');
}

String _attachmentUrl(String raw) {
  if (!raw.contains(':')) return raw;
  final idx = raw.indexOf(':');
  final bucket = raw.substring(0, idx);
  final path = raw.substring(idx + 1);
  return SupabaseService.client.storage.from(bucket).getPublicUrl(path);
}

class _MessageSearchSheet extends StatefulWidget {
  const _MessageSearchSheet({required this.messages});

  final List<ChatMessage> messages;

  @override
  State<_MessageSearchSheet> createState() => _MessageSearchSheetState();
}

class _ForwardMessageSheet extends StatelessWidget {
  const _ForwardMessageSheet({
    required this.currentGroupName,
    required this.groups,
  });

  final String currentGroupName;
  final List<GroupItem> groups;

  @override
  Widget build(BuildContext context) {
    final targets = groups
        .where((group) => group.name != currentGroupName)
        .toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: GlassCard(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.56,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kime ileteceksin?',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (targets.isEmpty)
                Text(
                  'İletilecek başka sohbet bulunamadı.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              else
                Expanded(
                  child: ListView.separated(
                    itemBuilder: (context, index) {
                      final group = targets[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: group.color.withValues(alpha: 0.18),
                          child: Icon(
                            group.isDirect
                                ? CupertinoIcons.person_fill
                                : CupertinoIcons.person_3_fill,
                            color: AppColors.ink,
                            size: 18,
                          ),
                        ),
                        title: Text(group.name),
                        subtitle: Text(group.memberCount),
                        trailing: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                        ),
                        onTap: () => Navigator.of(context).pop(group),
                      );
                    },
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 6),
                    itemCount: targets.length,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageSearchSheetState extends State<_MessageSearchSheet> {
  final TextEditingController controller = TextEditingController();
  String query = '';

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.messages
        .where(
          (message) =>
              message.message.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: GlassCard(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.62,
          child: Column(
            children: [
              TextField(
                controller: controller,
                onChanged: (value) => setState(() => query = value),
                decoration: const InputDecoration(
                  hintText: 'Mesajlarda ara',
                  prefixIcon: Icon(CupertinoIcons.search),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  itemBuilder: (context, index) => GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          filtered[index].message,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${filtered[index].sender} • ${filtered[index].time}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemCount: filtered.length,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
