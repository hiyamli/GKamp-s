import 'package:flutter/material.dart';
import 'core/notifications/app_notification_service.dart';
import 'core/notifications/push_notification_service.dart';
import 'core/supabase/supabase_service.dart';
import 'features/shell/app_entry.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SupabaseService.initialize();
  await AppNotificationService.initialize();
  await PushNotificationService.initialize();

  runApp(const KampusApp());
}
