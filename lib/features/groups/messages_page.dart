import 'dart:async';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/mock_data.dart';
import '../../core/data/repository_provider.dart';
import '../../core/models/mock_models.dart';
import '../../core/supabase/supabase_service.dart';
import '../../theme/colors.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/tag_badge.dart';
import 'chat_page.dart';
import 'create_group_page.dart';
import 'direct_message_page.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key, this.onDataChanged});

  final VoidCallback? onDataChanged;

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  bool expanded = false;
  bool _loadingPreviews = false;
  bool _refreshQueued = false;
  String _query = '';
  Timer? _realtimeDebounce;
  _ConversationSnapshot? _pendingSnapshot;
  StreamSubscription<String>? _conversationSubscription;
  StreamSubscription<RealtimeTableEvent>? _tableEventsSubscription;
  RealtimeChannel? _messagesRealtimeChannel;
  Timer? _messagesRealtimeReconnectTimer;
  bool _messagesRealtimeConnecting = false;
  bool _messagesRealtimeSubscribed = false;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _ensurePreviewsLoaded(force: true);
    unawaited(_bindRealtime());
    _startPolling();
  }

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    _messagesRealtimeReconnectTimer?.cancel();
    _pollingTimer?.cancel();
    _conversationSubscription?.cancel();
    _tableEventsSubscription?.cancel();
    final channel = _messagesRealtimeChannel;
    if (channel != null) {
      unawaited(SupabaseService.client.removeChannel(channel));
      _messagesRealtimeChannel = null;
    }
    super.dispose();
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) {
        _schedulePreviewRefresh();
      }
    });
  }

  Future<void> _bindRealtime() async {
    await SupabaseService.ensureConversationRealtime();
    _conversationSubscription = SupabaseService.conversationEvents.listen((_) {
      _schedulePreviewRefresh();
    });
    _tableEventsSubscription = SupabaseService.realtimeTableEvents.listen((
      event,
    ) {
      final table = event.table;
      if (table == SupabaseService.messagesTableName ||
          table == SupabaseService.unreadCountsTableName) {
        _schedulePreviewRefresh();
      }
    });
    await _ensureMessagesRealtimeChannel();
  }

  Future<void> _ensureMessagesRealtimeChannel() async {
    if (!mounted) return;
    if (_messagesRealtimeConnecting) return;

    final existing = _messagesRealtimeChannel;
    if (existing != null) {
      final channels = SupabaseService.client.getChannels();
      if (channels.contains(existing) && _messagesRealtimeSubscribed) {
        return;
      }
      try {
        await SupabaseService.client.removeChannel(existing);
      } catch (_) {
        // Ignore cleanup errors.
      }
      _messagesRealtimeChannel = null;
      _messagesRealtimeSubscribed = false;
    }

    _messagesRealtimeConnecting = true;
    try {
      final uid = SupabaseService.currentUserId ?? 'anon';
      final channel = SupabaseService.client.channel(
        'messages-page-$uid-${DateTime.now().millisecondsSinceEpoch}',
      );
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: SupabaseService.messagesTableName,
            callback: (_) => _schedulePreviewRefresh(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: SupabaseService.unreadCountsTableName,
            callback: (_) => _schedulePreviewRefresh(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: SupabaseService.groupsTableName,
            callback: (_) => _schedulePreviewRefresh(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: SupabaseService.groupMembersTableName,
            callback: (_) => _schedulePreviewRefresh(),
          )
          .subscribe((status, [error]) {
            _onMessagesRealtimeStatus(status: status, error: error);
          });
      _messagesRealtimeChannel = channel;
    } finally {
      _messagesRealtimeConnecting = false;
    }
  }

  void _onMessagesRealtimeStatus({
    required RealtimeSubscribeStatus status,
    Object? error,
  }) {
    final statusName = status.toString().split('.').last;
    if (statusName == 'subscribed') {
      _messagesRealtimeSubscribed = true;
      _messagesRealtimeReconnectTimer?.cancel();
      _messagesRealtimeReconnectTimer = null;
      _schedulePreviewRefresh();
      return;
    }
    if (statusName == 'closed' ||
        statusName == 'timedOut' ||
        statusName == 'channelError') {
      _messagesRealtimeSubscribed = false;
      _scheduleMessagesRealtimeReconnect();
      if (statusName == 'channelError' && error != null && kDebugMode) {
        debugPrint(
          '[MessagesPageRealtime] channelError: $error. '
          'chat_realtime_unread_setup.sql canlı DBde eksik olabilir.',
        );
      }
    }
  }

  void _scheduleMessagesRealtimeReconnect() {
    if (!mounted) return;
    if (_messagesRealtimeReconnectTimer != null) return;
    _messagesRealtimeReconnectTimer = Timer(
      const Duration(milliseconds: 900),
      () async {
        _messagesRealtimeReconnectTimer = null;
        await _ensureMessagesRealtimeChannel();
        _schedulePreviewRefresh();
      },
    );
  }

  void _schedulePreviewRefresh() {
    if (!mounted) return;
    _realtimeDebounce?.cancel();
    _realtimeDebounce = Timer(const Duration(milliseconds: 40), () async {
      await _ensurePreviewsLoaded(force: true);
    });
  }

  Future<void> _ensurePreviewsLoaded({bool force = false}) async {
    if (_loadingPreviews) {
      _refreshQueued = true;
      return;
    }
    _loadingPreviews = true;
    try {
      await SupabaseService.loadAllConversationPreviews(force: force);
    } finally {
      _loadingPreviews = false;
    }
    if (_refreshQueued) {
      _refreshQueued = false;
      await _ensurePreviewsLoaded(force: true);
      return;
    }
    if (!mounted) return;
    setState(() {});
    widget.onDataChanged?.call();
  }

  List<GroupItem> _sortedGroups() {
    final loweredQuery = _query.trim().toLowerCase();
    final list = List<GroupItem>.from(
      appRepository.groups.where((group) {
        if (loweredQuery.isEmpty) return true;
        final preview = _conversationPreviewText(group).toLowerCase();
        return group.name.toLowerCase().contains(loweredQuery) ||
            preview.contains(loweredQuery);
      }),
    );
    list.sort((a, b) {
      final aPinned = MockData.conversationPinned[a.name] ?? false;
      final bPinned = MockData.conversationPinned[b.name] ?? false;
      if (aPinned != bPinned) return bPinned ? 1 : -1;

      final aLast = MockData.conversationLastActivity[a.name] ?? 0;
      final bLast = MockData.conversationLastActivity[b.name] ?? 0;
      if (aLast != bLast) return bLast.compareTo(aLast);

      return b.name.compareTo(a.name);
    });
    return list;
  }

  Future<void> _openChat(GroupItem group) async {
    setState(() {
      appRepository.unreadConversationCounts[group.name] = 0;
    });
    widget.onDataChanged?.call();
    await Future.wait([
      Future<void>(() async {
        try {
          await SupabaseService.markConversationRead(group.name);
        } catch (_) {
          // Ignore read-mark errors.
        }
      }),
      Future<void>(() async {
        try {
          await SupabaseService.loadConversationForGroup(
            group.name,
            force: true,
          );
        } catch (_) {
          // Ignore preload errors.
        }
      }),
    ]);

    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ChatPage(group: group)));

    await SupabaseService.loadAllConversationPreviews(force: true);
    if (!mounted) return;
    setState(() {});
    widget.onDataChanged?.call();
  }

  Future<void> _showConversationActions(
    GroupItem group,
    LongPressStartDetails details,
  ) async {
    await HapticFeedback.mediumImpact();
    final selected = await _showConversationFocusOverlay(group, details);

    if (!mounted || selected == null) return;

    if (selected == 'pin') {
      setState(() {
        SupabaseService.toggleConversationPinned(group.name);
      });
      return;
    }

    if (selected == 'mute') {
      final willMute = !group.muted;
      await SupabaseService.setConversationMuted(
        groupName: group.name,
        muted: willMute,
        mutedUntil: willMute ? 'Süresiz' : null,
      );
      await SupabaseService.refreshMessagesData();
      if (!mounted) return;
      setState(() {});
      return;
    }

    if (selected == 'delete') {
      await _deleteConversationWithUndo(group);
    }
  }

  Future<String?> _showConversationFocusOverlay(
    GroupItem group,
    LongPressStartDetails details,
  ) {
    final pinned = MockData.conversationPinned[group.name] ?? false;
    return showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Sohbet işlemleri',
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
        const bubbleHeight = 84.0;
        const topBarHeight = 52.0;
        const verticalGap = 6.0;
        const actionHeight = 54.0 * 3;
        final safeTop = media.padding.top + 6;
        final safeBottom = media.size.height - media.padding.bottom - 6;
        final minBubbleTop = safeTop + topBarHeight + verticalGap;
        final maxBubbleTop =
            safeBottom - actionHeight - verticalGap - bubbleHeight;
        final preferredBubbleTop =
            details.globalPosition.dy - (bubbleHeight * 0.6);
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
                left: 16,
                top: bubbleTop - topBarHeight - verticalGap,
                child: _ConversationTopBar(
                  pinned: pinned,
                  muted: group.muted,
                  onPinTap: () => Navigator.of(context).pop('pin'),
                  onMuteTap: () => Navigator.of(context).pop('mute'),
                  onDeleteTap: () => Navigator.of(context).pop('delete'),
                ),
              ),
              Positioned(
                left: 16,
                top: bubbleTop,
                child: _ConversationFocusCard(
                  group: group,
                  previewText: _conversationPreviewText(group),
                  width: bubbleWidth,
                ),
              ),
              Positioned(
                left: 16,
                top: actionTop,
                child: _ConversationActionSheet(
                  width: bubbleWidth,
                  items: [
                    _ConversationActionItem(
                      label: pinned ? 'Sabitlemeyi Kaldır' : 'Sabitle',
                      icon: CupertinoIcons.pin,
                      value: 'pin',
                    ),
                    _ConversationActionItem(
                      label: group.muted ? 'Sessizi Kaldır' : 'Sessize Al',
                      icon: CupertinoIcons.bell_slash,
                      value: 'mute',
                    ),
                    const _ConversationActionItem(
                      label: 'Sohbeti Sil',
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

  Future<void> _deleteConversationWithUndo(GroupItem group) async {
    _pendingSnapshot = _ConversationSnapshot.fromGroup(group);

    setState(() {
      SupabaseService.hideConversationLocally(group.name);
    });
    widget.onDataChanged?.call();

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    late final Timer autoHideTimer;
    final snackWidth = (MediaQuery.sizeOf(context).width * 0.52)
        .clamp(220.0, 340.0)
        .toDouble();
    final controller = messenger.showSnackBar(
      SnackBar(
        width: snackWidth,
        content: const Text('Sohbet silindi.'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Geri Al',
          onPressed: () {
            autoHideTimer.cancel();
            final snapshot = _pendingSnapshot;
            _pendingSnapshot = null;
            if (snapshot != null && mounted) {
              setState(() => snapshot.restore());
              widget.onDataChanged?.call();
            }
          },
        ),
      ),
    );

    autoHideTimer = Timer(const Duration(seconds: 5), () {
      messenger.hideCurrentSnackBar();
    });

    unawaited(
      controller.closed.then((reason) async {
        autoHideTimer.cancel();
        if (reason == SnackBarClosedReason.action) return;
        final snapshot = _pendingSnapshot;
        _pendingSnapshot = null;
        if (snapshot == null) return;
        await SupabaseService.deleteConversationForCurrentUser(snapshot.group);
        if (!mounted) return;
        setState(() {});
        widget.onDataChanged?.call();
      }),
    );
  }

  Future<void> _openDirectMessage() async {
    print('📩 Mesaj Gönder butonuna tıklandı');
    await SupabaseService.ensureStudentsDataLoaded();
    if (!mounted) return;
    print('📩 DirectMessagePage açılıyor...');
    final created = await Navigator.of(context).push<GroupItem>(
      MaterialPageRoute(builder: (_) => const DirectMessagePage()),
    );
    if (created != null && mounted) {
      print('📩 Direkt mesaj oluşturuldu: ${created.name}');
      await SupabaseService.loadAllConversationPreviews(force: true);
      setState(() {});
      widget.onDataChanged?.call();
    }
  }

  Future<void> _openCreateGroup() async {
    print('👥 Grup Oluştur butonuna tıklandı');
    final created = await Navigator.of(context).push<GroupItem>(
      MaterialPageRoute(builder: (_) => const CreateGroupPage()),
    );
    if (created != null && mounted) {
      print('👥 Grup oluşturuldu: ${created.name}');
      await SupabaseService.loadAllConversationPreviews(force: true);
      setState(() {});
      widget.onDataChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasGroups = appRepository.groups.isNotEmpty;
    final hasPreview = appRepository.groups.any(
      (group) =>
          MockData.conversationLastMessage[group.name]?.isNotEmpty ?? false,
    );
    if (hasGroups && !hasPreview && !_loadingPreviews) {
      Future<void>(() => _ensurePreviewsLoaded());
    }
    final groups = _sortedGroups();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surface = isDark
        ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.88)
        : theme.colorScheme.surface.withValues(alpha: 0.74);
    final mutedText = theme.textTheme.bodySmall?.color?.withValues(alpha: 0.86);
    final borderColor = isDark
        ? theme.colorScheme.outline.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.4);
    final listBorderColor = isDark
        ? theme.colorScheme.outline.withValues(alpha: 0.64)
        : Colors.white.withValues(alpha: 0.34);

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(0, 18, 0, 120),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Sohbetler',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? theme.colorScheme.onSurface.withValues(alpha: 0.9)
                          : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DecoratedBox(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor),
              ),
              child: TextField(
                onChanged: (value) => setState(() => _query = value),
                style: theme.textTheme.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Sohbet ara',
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: mutedText,
                  ),
                  prefixIcon: const Icon(CupertinoIcons.search, size: 19),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 38,
                    minHeight: 38,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (groups.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  _query.trim().isNotEmpty
                      ? 'Filtreye uyan sohbet bulunamadı.'
                      : 'Henüz sohbet yok.',
                  style: theme.textTheme.bodyMedium,
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: listBorderColor),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < groups.length; i++)
                      _GroupCard(
                        group: groups[i],
                        previewText: _conversationPreviewText(groups[i]),
                        onTap: () => _openChat(groups[i]),
                        onLongPressStart: (details) =>
                            _showConversationActions(groups[i], details),
                        showDivider: i != groups.length - 1,
                      ),
                  ],
                ),
              ),
          ],
        ),
        Positioned(
          right: 0,
          bottom: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (expanded) ...[
                _ActionBubble(label: 'Mesaj Gönder', onTap: _openDirectMessage),
                const SizedBox(height: 10),
                _ActionBubble(label: 'Grup Olustur', onTap: _openCreateGroup),
                const SizedBox(height: 10),
              ],
              FloatingActionButton(
                onPressed: () {
                  print('➕ FAB butonuna tıklandı, expanded: $expanded');
                  setState(() => expanded = !expanded);
                  print('➕ Yeni expanded değeri: $expanded');
                },
                child: Icon(
                  expanded ? CupertinoIcons.xmark : CupertinoIcons.add,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _conversationPreviewText(GroupItem group) {
    final lastMessage =
        (appRepository.conversationMessages[group.name] ?? <ChatMessage>[])
            .lastOrNull;
    if (lastMessage == null) {
      return MockData.conversationLastMessage[group.name] ?? 'Henüz mesaj yok';
    }
    final basePreview = _messagePreviewLabel(lastMessage);
    if (!group.isDirect && !lastMessage.isMe) {
      final sender = lastMessage.sender.trim().isEmpty
          ? 'Kullanıcı'
          : lastMessage.sender;
      return '$sender: $basePreview';
    }
    return basePreview;
  }

  String _messagePreviewLabel(ChatMessage lastMessage) {
    if ((lastMessage.message).trim().isNotEmpty) {
      return lastMessage.message;
    }
    final attachment = lastMessage.attachment ?? '';
    if (attachment.isEmpty) return 'Mesaj';
    final lower = attachment.toLowerCase();
    if (lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv')) {
      return 'Video';
    }
    if (lower.endsWith('.mp3') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.aac')) {
      return 'Ses';
    }
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png')) {
      return 'Görsel';
    }
    return 'Dosya';
  }
}

class _ConversationSnapshot {
  _ConversationSnapshot({
    required this.group,
    required this.members,
    required this.messages,
    required this.unread,
    required this.pinned,
    required this.lastActivity,
    required this.lastMessage,
  });

  final GroupItem group;
  final List<StudentOption> members;
  final List<ChatMessage> messages;
  final int? unread;
  final bool? pinned;
  final int? lastActivity;
  final String? lastMessage;

  factory _ConversationSnapshot.fromGroup(GroupItem group) {
    return _ConversationSnapshot(
      group: group,
      members: List<StudentOption>.from(
        appRepository.groupMembers[group.name] ?? const <StudentOption>[],
      ),
      messages: List<ChatMessage>.from(
        appRepository.conversationMessages[group.name] ?? const <ChatMessage>[],
      ),
      unread: appRepository.unreadConversationCounts[group.name],
      pinned: MockData.conversationPinned[group.name],
      lastActivity: MockData.conversationLastActivity[group.name],
      lastMessage: MockData.conversationLastMessage[group.name],
    );
  }

  void restore() {
    MockData.deletedConversationAt.remove(group.name);
    if (group.isReadOnly) {
      MockData.leftConversationGroups[group.name] = group;
      MockData.leftConversationMessages[group.name] = messages;
    }
    appRepository.groups.insert(0, group);
    appRepository.groupMembers[group.name] = members;
    appRepository.conversationMessages[group.name] = messages;
    if (unread != null) {
      appRepository.unreadConversationCounts[group.name] = unread!;
    }
    if (pinned != null) {
      MockData.conversationPinned[group.name] = pinned!;
    }
    if (lastActivity != null) {
      MockData.conversationLastActivity[group.name] = lastActivity!;
    }
    if (lastMessage != null) {
      MockData.conversationLastMessage[group.name] = lastMessage!;
    }
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.group,
    required this.previewText,
    required this.onTap,
    required this.onLongPressStart,
    required this.showDivider,
  });

  final GroupItem group;
  final String previewText;
  final VoidCallback onTap;
  final ValueChanged<LongPressStartDetails> onLongPressStart;
  final bool showDivider;

  List<Color> _avatarColors() {
    return switch (group.avatarIndex) {
      1 => const [AppColors.sunrise, AppColors.coral],
      2 => const [AppColors.coral, AppColors.ink],
      3 => const [AppColors.teal, AppColors.sunrise],
      _ => const [AppColors.ink, AppColors.teal],
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dividerColor = theme.brightness == Brightness.light
        ? AppColors.ink.withValues(alpha: 0.16)
        : theme.colorScheme.outline.withValues(alpha: 0.52);
    final unreadCount = appRepository.unreadConversationCounts[group.name] ?? 0;
    final pinned = MockData.conversationPinned[group.name] ?? false;
    final activity = MockData.conversationLastActivity[group.name];
    final activityLabel = activity == null
        ? ''
        : TimeOfDay.fromDateTime(
            DateTime.fromMillisecondsSinceEpoch(activity).toLocal(),
          ).format(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPressStart: onLongPressStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: _avatarColors()),
                      shape: BoxShape.circle,
                      image:
                          (group.avatarPath != null &&
                              group.avatarPath!.isNotEmpty)
                          ? DecorationImage(
                              image: NetworkImage(group.avatarPath!),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child:
                        (group.avatarPath == null || group.avatarPath!.isEmpty)
                        ? Icon(
                            group.isDirect
                                ? CupertinoIcons.person_fill
                                : CupertinoIcons.person_3_fill,
                            color: Colors.white,
                            size: 22,
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                group.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  height: 1.1,
                                ),
                              ),
                            ),
                            if (activityLabel.isNotEmpty)
                              Text(
                                activityLabel,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                group.isReadOnly
                                    ? (group.readOnlyReason ??
                                          'Bu gruptan ayrıldın')
                                    : previewText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontSize: 13,
                                  height: 1.18,
                                ),
                              ),
                            ),
                            if (unreadCount > 0) ...[
                              const SizedBox(width: 8),
                              TagBadge(
                                label: '$unreadCount',
                                variant: TagBadgeVariant.warning,
                              ),
                            ],
                            if (pinned) ...[
                              const SizedBox(width: 6),
                              const Icon(CupertinoIcons.pin_fill, size: 15),
                            ],
                            if (group.muted) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                CupertinoIcons.bell_slash_fill,
                                size: 15,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (showDivider)
              Divider(
                height: 1,
                thickness: 0.55,
                color: dividerColor,
                indent: 66,
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionBubble extends StatelessWidget {
  const _ActionBubble({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConversationFocusCard extends StatelessWidget {
  const _ConversationFocusCard({
    required this.group,
    required this.previewText,
    required this.width,
  });

  final GroupItem group;
  final String previewText;
  final double width;

  List<Color> _avatarColors() {
    return switch (group.avatarIndex) {
      1 => const [AppColors.sunrise, AppColors.coral],
      2 => const [AppColors.coral, AppColors.ink],
      3 => const [AppColors.teal, AppColors.sunrise],
      _ => const [AppColors.ink, AppColors.teal],
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unreadCount = appRepository.unreadConversationCounts[group.name] ?? 0;
    final pinned = MockData.conversationPinned[group.name] ?? false;

    return SizedBox(
      width: width,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: _avatarColors()),
                shape: BoxShape.circle,
                image:
                    (group.avatarPath != null && group.avatarPath!.isNotEmpty)
                    ? DecorationImage(
                        image: NetworkImage(group.avatarPath!),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: (group.avatarPath == null || group.avatarPath!.isEmpty)
                  ? Icon(
                      group.isDirect
                          ? CupertinoIcons.person_fill
                          : CupertinoIcons.person_3_fill,
                      color: Colors.white,
                      size: 22,
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    group.isReadOnly
                        ? (group.readOnlyReason ?? 'Bu gruptan ayrıldın')
                        : previewText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            if (unreadCount > 0) ...[
              const SizedBox(width: 8),
              TagBadge(label: '$unreadCount', variant: TagBadgeVariant.warning),
            ],
            if (pinned) ...[
              const SizedBox(width: 6),
              const Icon(CupertinoIcons.pin_fill, size: 15),
            ],
          ],
        ),
      ),
    );
  }
}

class _ConversationTopBar extends StatelessWidget {
  const _ConversationTopBar({
    required this.pinned,
    required this.muted,
    required this.onPinTap,
    required this.onMuteTap,
    required this.onDeleteTap,
  });

  final bool pinned;
  final bool muted;
  final VoidCallback onPinTap;
  final VoidCallback onMuteTap;
  final VoidCallback onDeleteTap;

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
          _ConversationIconButton(
            icon: pinned ? CupertinoIcons.pin_slash : CupertinoIcons.pin,
            onTap: onPinTap,
          ),
          _ConversationIconButton(
            icon: muted ? CupertinoIcons.bell : CupertinoIcons.bell_slash,
            onTap: onMuteTap,
          ),
          _ConversationIconButton(
            icon: CupertinoIcons.delete,
            onTap: onDeleteTap,
            destructive: true,
          ),
        ],
      ),
    );
  }
}

class _ConversationIconButton extends StatefulWidget {
  const _ConversationIconButton({
    required this.icon,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool destructive;

  @override
  State<_ConversationIconButton> createState() =>
      _ConversationIconButtonState();
}

class _ConversationIconButtonState extends State<_ConversationIconButton> {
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
            child: Icon(
              widget.icon,
              size: 20,
              color: widget.destructive ? AppColors.coral : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _ConversationActionItem {
  const _ConversationActionItem({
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

class _ConversationActionSheet extends StatelessWidget {
  const _ConversationActionSheet({
    required this.width,
    required this.items,
    required this.onSelected,
  });

  final double width;
  final List<_ConversationActionItem> items;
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
            _ConversationActionRow(
              item: items[i],
              showDivider: i != items.length - 1,
              onTap: () => onSelected(items[i].value),
            ),
        ],
      ),
    );
  }
}

class _ConversationActionRow extends StatefulWidget {
  const _ConversationActionRow({
    required this.item,
    required this.showDivider,
    required this.onTap,
  });

  final _ConversationActionItem item;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  State<_ConversationActionRow> createState() => _ConversationActionRowState();
}

class _ConversationActionRowState extends State<_ConversationActionRow> {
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

extension<T> on List<T> {
  T? get lastOrNull => isEmpty ? null : last;
}
