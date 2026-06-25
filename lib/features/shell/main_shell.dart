import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/data/repository_provider.dart';
import '../../core/data/mock_data.dart';
import '../../core/supabase/supabase_service.dart';
import '../../widgets/campus_scaffold.dart';
import '../../widgets/custom_bottom_nav.dart';
import '../announcements/announcements_page.dart';
import '../assignments/assignments_page.dart';
import '../groups/messages_page.dart';
import '../home/home_page.dart';
import '../profile/profile_page.dart';
import '../schedule/schedule_page.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
    required this.onLogout,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final VoidCallback onLogout;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  final Set<int> _visitedTabs = <int>{0};
  final Map<int, Future<void>> _tabLoads = <int, Future<void>>{};
  StreamSubscription<String>? _conversationEventsSubscription;
  StreamSubscription<RealtimeTableEvent>? _tableEventsSubscription;
  Timer? _conversationEventsDebounce;
  Timer? _pollingTimer;
  int index = 0;
  int dmBadge = 0;
  int assignmentBadge = 0;
  int announcementBadge = 0;
  int avatarIndex = 0;
  int _seenActiveAssignments = 0;
  int _seenNewAnnouncements = 0;
  bool _badgeRefreshInFlight = false;
  bool _badgeRefreshQueued = false;

  static const String _kSeenAssignmentsPrefix = 'main_shell_seen_assignments';
  static const String _kSeenAnnouncementsPrefix =
      'main_shell_seen_announcements';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadSeenBadgeState());
    _refreshAllBadges();
    unawaited(_ensureDataForTab(0));
    unawaited(_bindConversationEvents());
    unawaited(_bindTableRealtime());
    _startPolling();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_prewarmSecondaryTabs());
    });
  }

  Future<void> _loadSeenBadgeState() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = SupabaseService.currentUserId ?? 'anon';
    final seenAssignments =
        prefs.getInt('$_kSeenAssignmentsPrefix:$userId') ?? 0;
    final seenAnnouncements =
        prefs.getInt('$_kSeenAnnouncementsPrefix:$userId') ?? 0;
    if (!mounted) return;
    setState(() {
      _seenActiveAssignments = seenAssignments;
      _seenNewAnnouncements = seenAnnouncements;
      _refreshAllBadges();
    });
  }

  Future<void> _persistSeenBadgeState() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = SupabaseService.currentUserId ?? 'anon';
    await prefs.setInt(
      '$_kSeenAssignmentsPrefix:$userId',
      _seenActiveAssignments,
    );
    await prefs.setInt(
      '$_kSeenAnnouncementsPrefix:$userId',
      _seenNewAnnouncements,
    );
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) {
        setState(() { _refreshAllBadges(); });
        unawaited(SupabaseService.loadAllConversationPreviews(force: true));
      }
    });
  }

  Future<void> _bindConversationEvents() async {
    await SupabaseService.ensureConversationRealtime();
    _conversationEventsSubscription?.cancel();
    _conversationEventsSubscription = SupabaseService.conversationEvents.listen(
      (_) {
        _conversationEventsDebounce?.cancel();
        _conversationEventsDebounce = Timer(
          const Duration(milliseconds: 320),
          () async {
            await SupabaseService.loadAllConversationPreviews(force: true);
            if (!mounted) return;
            setState(() {
              _refreshDmBadge();
            });
          },
        );
      },
    );
  }

  Future<void> _bindTableRealtime() async {
    await SupabaseService.ensureConversationRealtime();
    _tableEventsSubscription?.cancel();
    _tableEventsSubscription = SupabaseService.realtimeTableEvents.listen((
      event,
    ) {
      final table = event.table;
      if (table == SupabaseService.announcementsTableName ||
          table == SupabaseService.assignmentsTableName) {
        unawaited(_refreshBadgeDataRealtime());
      }
      if (table == SupabaseService.unreadCountsTableName ||
          table == SupabaseService.messagesTableName) {
        unawaited(_refreshDmBadgeRealtime());
      }
    });
  }

  Future<void> _refreshBadgeDataRealtime() async {
    if (_badgeRefreshInFlight) {
      _badgeRefreshQueued = true;
      return;
    }
    _badgeRefreshInFlight = true;
    try {
      await Future.wait([
        SupabaseService.ensureAssignmentsDataLoaded(force: true),
        SupabaseService.ensureAnnouncementsDataLoaded(force: true),
      ]);
    } finally {
      _badgeRefreshInFlight = false;
    }
    if (_badgeRefreshQueued) {
      _badgeRefreshQueued = false;
      await _refreshBadgeDataRealtime();
      return;
    }
    if (!mounted) return;
    setState(() {
      _refreshAllBadges();
    });
  }

  Future<void> _refreshDmBadgeRealtime() async {
    await SupabaseService.loadAllConversationPreviews(force: true);
    if (!mounted) return;
    setState(() {
      _refreshDmBadge();
    });
  }

  Future<void> _resyncChatRealtimeState() async {
    await SupabaseService.ensureConversationRealtime();
    await SupabaseService.loadAllConversationPreviews(force: true);
    if (!mounted) return;
    setState(() {
      _refreshDmBadge();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_resyncChatRealtimeState());
    }
  }

  Future<void> _ensureDataForTab(int tabIndex, {bool force = false}) async {
    final inflight = _tabLoads[tabIndex];
    if (inflight != null) {
      await inflight;
      return;
    }

    _visitedTabs.add(tabIndex);
    final future = SupabaseService.ensureTabDataLoaded(tabIndex, force: force);
    _tabLoads[tabIndex] = future;
    try {
      await future;
    } finally {
      _tabLoads.remove(tabIndex);
    }

    if (!mounted) return;
    setState(() {
      _refreshAllBadges();
    });
  }

  Future<void> _prewarmSecondaryTabs() async {
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;
    if (!_visitedTabs.contains(1)) {
      await _ensureDataForTab(1);
    }
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    if (!_visitedTabs.contains(2)) {
      await _ensureDataForTab(2);
    }
  }

  void _refreshDmBadge() {
    dmBadge = appRepository.unreadConversationCounts.values.fold(
      0,
      (sum, count) => sum + count,
    );
  }

  int _activeAssignmentCount() {
    return appRepository.assignments
        .where((item) => !item.isCompleted && !item.isOverdue)
        .length;
  }

  int _newAnnouncementCount() {
    return appRepository.announcements.where((item) => item.isNew).length;
  }

  void _refreshAllBadges() {
    _refreshDmBadge();
    final activeAssignments = _activeAssignmentCount();
    final newAnnouncements = _newAnnouncementCount();
    assignmentBadge = (activeAssignments - _seenActiveAssignments).clamp(
      0,
      999,
    );
    announcementBadge = (newAnnouncements - _seenNewAnnouncements).clamp(
      0,
      999,
    );
  }

  void _applyBadgeRules(int value) {
    if (value == 3) {
      _seenActiveAssignments = _activeAssignmentCount();
      assignmentBadge = 0;
      unawaited(_persistSeenBadgeState());
    }
    if (value == 4) {
      _seenNewAnnouncements = _newAnnouncementCount();
      announcementBadge = 0;
      unawaited(_persistSeenBadgeState());
    }
  }

  void _onSelected(int value) {
    setState(() {
      index = value;
      _applyBadgeRules(value);
    });
    unawaited(_ensureDataForTab(value));
    _pageController.animateToPage(
      value,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  void _onPageChanged(int value) {
    setState(() {
      index = value;
      _applyBadgeRules(value);
    });
    unawaited(_ensureDataForTab(value));
  }

  List<Color> _avatarColors(int selectedIndex) {
    return switch (selectedIndex) {
      1 => const [Color(0xFFFABB59), Color(0xFFED7568)],
      2 => const [Color(0xFFED7568), Color(0xFF1A2942)],
      3 => const [Color(0xFF31A8AD), Color(0xFFFABB59)],
      _ => const [Color(0xFF1A2942), Color(0xFF31A8AD)],
    };
  }

  Future<void> _openMorePage() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CampusScaffold(
          body: ProfilePage(
            themeMode: widget.themeMode,
            onThemeChanged: widget.onThemeChanged,
            onLogout: () {
              Navigator.of(context).popUntil((route) => route.isFirst);
              setState(() => index = 0);
              widget.onLogout();
            },
            profile: appRepository.student,
            avatarIndex: avatarIndex,
            onProfileChanged: (updatedProfile, updatedAvatar) {
              setState(() {
                MockData.setStudent(updatedProfile);
                avatarIndex = updatedAvatar;
              });
              unawaited(
                SupabaseService.updateCurrentProfileFields({
                  'bio': updatedProfile.bio,
                  if (updatedProfile.avatarPath != null)
                    'avatar_path': updatedProfile.avatarPath,
                }),
              );
            },
          ),
          showBackButton: true,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _conversationEventsDebounce?.cancel();
    _conversationEventsSubscription?.cancel();
    _tableEventsSubscription?.cancel();
    _pollingTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomePage(),
      MessagesPage(
        onDataChanged: () => setState(() {
          _refreshAllBadges();
        }),
      ),
      const SchedulePage(),
      const AssignmentsPage(),
      const AnnouncementsPage(),
    ];

    return CampusScaffold(
      body: Stack(
        children: [
          PageView.builder(
            key: const ValueKey('main-shell-page-view'),
            controller: _pageController,
            onPageChanged: _onPageChanged,
            itemCount: pages.length,
            itemBuilder: (context, pageIndex) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: pages[pageIndex],
              );
            },
          ),
          Positioned(
            top: 8,
            right: 0,
            child: GestureDetector(
              onTap: _openMorePage,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: _avatarColors(avatarIndex)),
                  image:
                      (appRepository.student.avatarPath != null &&
                          appRepository.student.avatarPath!.isNotEmpty)
                      ? DecorationImage(
                          image: NetworkImage(
                            appRepository.student.avatarPath!,
                          ),
                          fit: BoxFit.cover,
                        )
                      : null,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                child:
                    (appRepository.student.avatarPath == null ||
                        appRepository.student.avatarPath!.isEmpty)
                    ? const Icon(Icons.person, size: 20, color: Colors.white)
                    : null,
              ),
            ),
          ),
        ],
      ),
      showBackButton: false,
      bottomNavigationBar: CustomBottomNav(
        index: index,
        onSelected: _onSelected,
        dmBadge: dmBadge,
        assignmentBadge: assignmentBadge,
        announcementBadge: announcementBadge,
        pageController: _pageController,
      ),
    );
  }
}
