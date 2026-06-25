import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/notifications/app_notification_service.dart';
import '../../core/notifications/notification_runtime_service.dart';
import '../../core/notifications/notification_scheduler_service.dart';
import '../../core/notifications/push_notification_service.dart';
import '../../core/services/ubys_announcement_scraper_service.dart';
import '../../core/supabase/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../auth/login_page.dart';
import 'main_shell.dart';

class KampusApp extends StatefulWidget {
  const KampusApp({super.key});

  @override
  State<KampusApp> createState() => _KampusAppState();
}

class _KampusAppState extends State<KampusApp> {
  ThemeMode themeMode = ThemeMode.system;
  StreamSubscription? _authSubscription;
  bool _initialized = false;
  bool _authenticated = false;
  bool _announcementsSynced = false;

  @override
  void initState() {
    super.initState();
    unawaited(_checkAuth());
    _listenAuth();
  }

  Future<void> _checkAuth() async {
    final activeClient = SupabaseService.maybeClient;
    final session = activeClient?.auth.currentSession;
    if (session != null) {
      SupabaseService.resetAppSessionData();
      await SupabaseService.loadInitialUserDataToAppState();
      await SupabaseService.ensureConversationRealtime();
      await AppNotificationService.requestPermissions();
      await PushNotificationService.requestPermissions();
      await NotificationRuntimeService.start();
      await NotificationSchedulerService.rebuildSchedules();
      unawaited(
        SupabaseService.warmDeferredUserDataInBackground().then((_) {
          unawaited(NotificationSchedulerService.rebuildSchedules());
          if (!mounted) return;
          setState(() {});
        }),
      );
      // Bölüm duyurularını arka planda getir
      unawaited(_syncAnnouncements());
    }
    if (!mounted) return;
    setState(() {
      _authenticated = session != null;
      _initialized = true;
    });
  }

  void _listenAuth() {
    final activeClient = SupabaseService.maybeClient;
    if (activeClient == null) return;

    _authSubscription = activeClient.auth.onAuthStateChange.listen((
      data,
    ) async {
      final session = data.session;
      if (session != null) {
        SupabaseService.resetAppSessionData();
        await SupabaseService.loadInitialUserDataToAppState();
        await SupabaseService.ensureConversationRealtime();
        await AppNotificationService.requestPermissions();
        await PushNotificationService.requestPermissions();
        await NotificationRuntimeService.start();
        await NotificationSchedulerService.rebuildSchedules();
          unawaited(
            SupabaseService.warmDeferredUserDataInBackground().then((_) {
              unawaited(NotificationSchedulerService.rebuildSchedules());
              if (!mounted) return;
              setState(() {});
            }),
          );
          unawaited(_syncAnnouncements());
        } else {
        _announcementsSynced = false;
        await PushNotificationService.disableForCurrentUser();
        await NotificationSchedulerService.clearScheduledReminders();
        await NotificationRuntimeService.stop();
        SupabaseService.resetAppSessionData();
      }
      if (!mounted) return;
      setState(() {
        _authenticated = session != null;
      });
    });
  }

  Future<void> _syncAnnouncements() async {
    if (_announcementsSynced) return;
    _announcementsSynced = true;
    try {
      await UbysAnnouncementScraperService.syncAnnouncements();
      await SupabaseService.ensureAnnouncementsDataLoaded(force: true);

      // Sınav takvimi PDF'i varsa parse et
      unawaited(_parseExamPdfs());
    } catch (_) {}
  }

  Future<void> _parseExamPdfs() async {
    // Mevcut sınav verilerini yükle
    try {
      await SupabaseService.ensureCalendarDataLoaded(force: true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    return MaterialApp(
      key: ValueKey(_authenticated),
      debugShowCheckedModeBanner: false,
      title: 'G Kampüs',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: _authenticated
          ? MainShell(
              themeMode: themeMode,
              onThemeChanged: (mode) => setState(() => themeMode = mode),
              onLogout: () async {
                await PushNotificationService.disableForCurrentUser();
                await SupabaseService.maybeClient?.auth.signOut();
              },
            )
          : const LoginPage(),
    );
  }
}
