import 'package:shared_preferences/shared_preferences.dart';

class NotificationPreferences {
  const NotificationPreferences({
    required this.newAnnouncements,
    required this.upcomingLessons,
    required this.upcomingAssignments,
    required this.groupMessages,
    required this.cafeteriaMenu,
    required this.eventReminders,
    required this.classStart,
    required this.assignmentDeadline,
    required this.examDays,
    required this.reminderLeadMinutes,
  });

  final bool newAnnouncements;
  final bool upcomingLessons;
  final bool upcomingAssignments;
  final bool groupMessages;
  final bool cafeteriaMenu;
  final bool eventReminders;
  final bool classStart;
  final bool assignmentDeadline;
  final bool examDays;
  final int reminderLeadMinutes;

  NotificationPreferences copyWith({
    bool? newAnnouncements,
    bool? upcomingLessons,
    bool? upcomingAssignments,
    bool? groupMessages,
    bool? cafeteriaMenu,
    bool? eventReminders,
    bool? classStart,
    bool? assignmentDeadline,
    bool? examDays,
    int? reminderLeadMinutes,
  }) {
    return NotificationPreferences(
      newAnnouncements: newAnnouncements ?? this.newAnnouncements,
      upcomingLessons: upcomingLessons ?? this.upcomingLessons,
      upcomingAssignments: upcomingAssignments ?? this.upcomingAssignments,
      groupMessages: groupMessages ?? this.groupMessages,
      cafeteriaMenu: cafeteriaMenu ?? this.cafeteriaMenu,
      eventReminders: eventReminders ?? this.eventReminders,
      classStart: classStart ?? this.classStart,
      assignmentDeadline: assignmentDeadline ?? this.assignmentDeadline,
      examDays: examDays ?? this.examDays,
      reminderLeadMinutes: reminderLeadMinutes ?? this.reminderLeadMinutes,
    );
  }
}

class NotificationPreferencesService {
  static const String _kNewAnnouncements = 'notif.new_announcements';
  static const String _kUpcomingLessons = 'notif.upcoming_lessons';
  static const String _kUpcomingAssignments = 'notif.upcoming_assignments';
  static const String _kGroupMessages = 'notif.group_messages';
  static const String _kCafeteriaMenu = 'notif.cafeteria_menu';
  static const String _kEventReminders = 'notif.event_reminders';
  static const String _kClassStart = 'notif.class_start';
  static const String _kAssignmentDeadline = 'notif.assignment_deadline';
  static const String _kExamDays = 'notif.exam_days';
  static const String _kReminderLeadMinutes = 'notif.reminder_lead_minutes';

  static const List<int> leadMinuteOptions = <int>[10, 30, 60];

  static Future<NotificationPreferences> load() async {
    final prefs = await SharedPreferences.getInstance();
    final lead = prefs.getInt(_kReminderLeadMinutes) ?? 30;
    return NotificationPreferences(
      newAnnouncements: prefs.getBool(_kNewAnnouncements) ?? true,
      upcomingLessons: prefs.getBool(_kUpcomingLessons) ?? true,
      upcomingAssignments: prefs.getBool(_kUpcomingAssignments) ?? true,
      groupMessages: prefs.getBool(_kGroupMessages) ?? true,
      cafeteriaMenu: prefs.getBool(_kCafeteriaMenu) ?? false,
      eventReminders: prefs.getBool(_kEventReminders) ?? true,
      classStart: prefs.getBool(_kClassStart) ?? true,
      assignmentDeadline: prefs.getBool(_kAssignmentDeadline) ?? true,
      examDays: prefs.getBool(_kExamDays) ?? true,
      reminderLeadMinutes: leadMinuteOptions.contains(lead) ? lead : 30,
    );
  }

  static Future<void> setNewAnnouncements(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNewAnnouncements, value);
  }

  static Future<void> setUpcomingLessons(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kUpcomingLessons, value);
  }

  static Future<void> setUpcomingAssignments(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kUpcomingAssignments, value);
  }

  static Future<void> setGroupMessages(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kGroupMessages, value);
  }

  static Future<void> setCafeteriaMenu(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kCafeteriaMenu, value);
  }

  static Future<void> setEventReminders(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kEventReminders, value);
  }

  static Future<void> setClassStart(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kClassStart, value);
  }

  static Future<void> setAssignmentDeadline(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAssignmentDeadline, value);
  }

  static Future<void> setExamDays(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kExamDays, value);
  }

  static Future<void> setReminderLeadMinutes(int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _kReminderLeadMinutes,
      leadMinuteOptions.contains(value) ? value : 30,
    );
  }
}
