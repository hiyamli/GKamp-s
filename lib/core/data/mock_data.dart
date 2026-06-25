import '../../theme/colors.dart';
import '../models/mock_models.dart';

class MockData {
  const MockData._();

  static const defaultStudent = StudentProfile(
    name: 'Zeynep Kaya',
    number: '220401092',
    department: 'Yazilim Muhendisligi',
    grade: '3. Sınıf',
    gpa: '3.42 / 4.00',
    bio:
        'Mobil urunler, kampus topluluklari ve deneyim tasarimi ile ilgileniyorum. Bu donem proje ve study group odakli bir rutinim var.',
    role: 'Öğrenci',
    courseCount: 4,
    notificationsEnabled: true,
  );

  static StudentProfile student = defaultStudent;

  static void setStudent(StudentProfile profile) {
    student = profile;
  }

  static void resetStudent() {
    student = defaultStudent;
  }

  static final courses = <String>[];

  static final schedules = <ScheduleItem>[];

  static final assignments = <AssignmentItem>[];

  static final announcements = <AnnouncementItem>[];

  static final calendarEvents = <CalendarEvent>[];

  static final groups = [
    GroupItem(
      name: 'Mobile Dev Study Group',
      memberCount: '4 uye',
      muted: false,
      color: AppColors.teal,
      avatarIndex: 0,
      isDirect: false,
    ),
    GroupItem(
      name: 'Yazilim 3. Sınıf',
      memberCount: '3 uye',
      muted: true,
      color: AppColors.sunrise,
      avatarIndex: 1,
      isDirect: false,
      mutedUntil: '3 gun',
    ),
    GroupItem(
      name: 'Campus Runners',
      memberCount: '2 uye',
      muted: false,
      color: AppColors.coral,
      avatarIndex: 2,
      isDirect: false,
    ),
  ];

  static final unreadConversationCounts = <String, int>{
    'Mobile Dev Study Group': 2,
    'Yazilim 3. Sınıf': 1,
    'Campus Runners': 0,
  };

  static final conversationPinned = <String, bool>{};
  static final conversationLastActivity = <String, int>{};
  static final conversationLastMessage = <String, String>{};
  static final deletedConversationAt = <String, int>{};
  static final hiddenMessageIdsByConversation = <String, Set<String>>{};
  static final leftConversationGroups = <String, GroupItem>{};
  static final leftConversationMessages = <String, List<ChatMessage>>{};

  static final chatMessages = [
    ChatMessage(
      sender: 'Ece',
      message: 'Sunum akışıni tamamladim, son ekranlara bir bakabilir misiniz?',
      time: '09:18',
      isMe: false,
      attachment: 'wireframes.pdf',
    ),
    ChatMessage(
      sender: 'Zeynep',
      message: 'Bakiyorum, tasarim dilini tum tablarda ayni tutmak istiyorum.',
      time: '09:21',
      isMe: true,
      replyTo: 'Sunum akışıni tamamladim, son ekranlara bir bakabilir misiniz?',
    ),
    ChatMessage(
      sender: 'Mert',
      message: 'Akşam test grubunda son buildi deneyelim.',
      time: '09:24',
      isMe: false,
    ),
  ];

  static final conversationMessages = <String, List<ChatMessage>>{
    'Mobile Dev Study Group': List<ChatMessage>.from(chatMessages),
    'Yazilim 3. Sınıf': [
      const ChatMessage(
        sender: 'Deniz',
        message: 'Yarin algoritma quizinden sonra sınıf toplantisi var.',
        time: '11:05',
        isMe: false,
      ),
      const ChatMessage(
        sender: 'Zeynep',
        message: 'Notlari ben de yanima aliyorum.',
        time: '11:09',
        isMe: true,
      ),
    ],
    'Campus Runners': [
      const ChatMessage(
        sender: 'Selin',
        message: 'Akşam 19:00 pistte buluşalım mi?',
        time: '17:42',
        isMe: false,
      ),
      const ChatMessage(
        sender: 'Zeynep',
        message: 'Tamam, yarim saat once oradayim.',
        time: '17:48',
        isMe: true,
      ),
    ],
  };

  static final groupMembers = <String, List<StudentOption>>{
    'Mobile Dev Study Group': students,
    'Yazilim 3. Sınıf': [students[0], students[2], students[3]],
    'Campus Runners': [students[0], students[3]],
  };

  static final students = <StudentOption>[
    StudentOption(
      name: 'Deniz Karaca',
      number: '220401044',
      role: 'Sınıf Temsilcisi',
    ),
    StudentOption(name: 'Ece Tunc', number: '220401051', role: 'Tasarim Ekibi'),
    StudentOption(
      name: 'Mert Polat',
      number: '220401066',
      role: 'Mobil Gelistirici',
    ),
    StudentOption(name: 'Selin Aras', number: '220401073', role: 'Kulup Üyesi'),
  ];

  static final menuItems = <String>[
    'Izgara kofte',
    'Sebzeli bulgur pilavi',
    'Mercimek corbasi',
    'Mevsim salata',
    'Ayran',
  ];

  static void setCourses(Iterable<String> items) {
    courses
      ..clear()
      ..addAll(items);
  }

  static void setSchedules(Iterable<ScheduleItem> items) {
    schedules
      ..clear()
      ..addAll(items);
  }

  static void setAssignments(Iterable<AssignmentItem> items) {
    assignments
      ..clear()
      ..addAll(items);
  }

  static void setAnnouncements(Iterable<AnnouncementItem> items) {
    announcements
      ..clear()
      ..addAll(items);
  }

  static void setCalendarEvents(Iterable<CalendarEvent> items) {
    calendarEvents
      ..clear()
      ..addAll(items);
  }

  static void setGroups(Iterable<GroupItem> items) {
    groups
      ..clear()
      ..addAll(items);
  }

  static void setUnreadConversationCounts(Map<String, int> items) {
    unreadConversationCounts
      ..clear()
      ..addAll(items);
  }

  static void setConversationPinned(Map<String, bool> items) {
    conversationPinned
      ..clear()
      ..addAll(items);
  }

  static void setConversationLastActivity(Map<String, int> items) {
    conversationLastActivity
      ..clear()
      ..addAll(items);
  }

  static void setConversationLastMessage(Map<String, String> items) {
    conversationLastMessage
      ..clear()
      ..addAll(items);
  }

  static void setChatMessages(Iterable<ChatMessage> items) {
    chatMessages
      ..clear()
      ..addAll(items);
  }

  static void setConversationMessages(Map<String, List<ChatMessage>> items) {
    conversationMessages
      ..clear()
      ..addAll(items);
  }

  static void setGroupMembers(Map<String, List<StudentOption>> items) {
    groupMembers
      ..clear()
      ..addAll(items);
  }

  static void setStudents(Iterable<StudentOption> items) {
    students
      ..clear()
      ..addAll(items);
  }

  static void setMenuItems(Iterable<String> items) {
    menuItems
      ..clear()
      ..addAll(items);
  }
}
