import 'package:flutter/material.dart';

enum ScopeType { universite, fakulte, bolum, ders }

enum ChatSendStatus { sending, sent, failed }

ChatSendStatus chatSendStatusFromString(String? value) {
  return ChatSendStatus.values.firstWhere(
    (item) => item.name == value,
    orElse: () => ChatSendStatus.sent,
  );
}

ScopeType scopeTypeFromString(String value) {
  return ScopeType.values.firstWhere(
    (item) => item.name == value,
    orElse: () => ScopeType.universite,
  );
}

Color colorFromJson(dynamic value) {
  if (value is int) return Color(value);
  if (value is String) {
    var hex = value.trim().toUpperCase();
    if (hex.startsWith('#')) hex = hex.substring(1);
    if (hex.length == 6) hex = 'FF$hex';
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed != null) return Color(parsed);
  }
  return const Color(0xFF000000);
}

int colorToJson(Color color) => color.toARGB32();

class StudentProfile {
  const StudentProfile({
    required this.name,
    required this.number,
    required this.department,
    required this.grade,
    required this.gpa,
    required this.bio,
    required this.role,
    required this.courseCount,
    required this.notificationsEnabled,
    this.avatarPath,
  });

  final String name;
  final String number;
  final String department;
  final String grade;
  final String gpa;
  final String bio;
  final String role;
  final int courseCount;
  final bool notificationsEnabled;
  final String? avatarPath;

  StudentProfile copyWith({String? bio, String? avatarPath}) {
    return StudentProfile(
      name: name,
      number: number,
      department: department,
      grade: grade,
      gpa: gpa,
      bio: bio ?? this.bio,
      role: role,
      courseCount: courseCount,
      notificationsEnabled: notificationsEnabled,
      avatarPath: avatarPath ?? this.avatarPath,
    );
  }

  factory StudentProfile.fromJson(Map<String, dynamic> json) {
    String asString(List<String> keys, {String fallback = '-'}) {
      for (final key in keys) {
        final value = json[key];
        if (value is String && value.trim().isNotEmpty) return value;
      }
      return fallback;
    }

    int asInt(List<String> keys, {int fallback = 0}) {
      for (final key in keys) {
        final value = json[key];
        if (value is int) return value;
        if (value is String) {
          final parsed = int.tryParse(value);
          if (parsed != null) return parsed;
        }
      }
      return fallback;
    }

    bool asBool(List<String> keys, {bool fallback = true}) {
      for (final key in keys) {
        final value = json[key];
        if (value is bool) return value;
      }
      return fallback;
    }

    return StudentProfile(
      name: asString(['name', 'full_name'], fallback: 'Öğrenci'),
      number: asString(['number', 'student_number'], fallback: '-'),
      department: asString(['department'], fallback: '-'),
      grade: asString(['grade'], fallback: '-'),
      gpa: asString(['gpa'], fallback: '-'),
      bio: asString(['bio'], fallback: ''),
      role: asString(['role'], fallback: 'Öğrenci'),
      courseCount: asInt(['courseCount', 'course_count'], fallback: 0),
      notificationsEnabled: asBool([
        'notificationsEnabled',
        'notifications_enabled',
      ], fallback: true),
      avatarPath: asString(['avatar_path', 'avatarPath'], fallback: ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'number': number,
      'department': department,
      'grade': grade,
      'gpa': gpa,
      'bio': bio,
      'role': role,
      'courseCount': courseCount,
      'notificationsEnabled': notificationsEnabled,
      'avatarPath': avatarPath,
    };
  }
}

class ScheduleItem {
  const ScheduleItem({
    required this.course,
    required this.time,
    required this.location,
    required this.instructor,
    required this.color,
    required this.badge,
    required this.credit,
    required this.ects,
    required this.examSummary,
    required this.letter,
    this.startsAt,
  });

  final String course;
  final String time;
  final String location;
  final String instructor;
  final Color color;
  final String badge;
  final String credit;
  final String ects;
  final String examSummary;
  final String letter;
  final DateTime? startsAt;

  factory ScheduleItem.fromJson(Map<String, dynamic> json) {
    return ScheduleItem(
      course: json['course'] as String,
      time: json['time'] as String,
      location: json['location'] as String,
      instructor: json['instructor'] as String,
      color: colorFromJson(json['color']),
      badge: json['badge'] as String,
      credit: json['credit'] as String,
      ects: json['ects'] as String,
      examSummary: json['examSummary'] as String,
      letter: json['letter'] as String,
      startsAt: DateTime.tryParse((json['startsAt'] as String?) ?? ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'course': course,
      'time': time,
      'location': location,
      'instructor': instructor,
      'color': colorToJson(color),
      'badge': badge,
      'credit': credit,
      'ects': ects,
      'examSummary': examSummary,
      'letter': letter,
      'startsAt': startsAt?.toIso8601String(),
    };
  }
}

class AssignmentItem {
  const AssignmentItem({
    required this.title,
    required this.course,
    required this.description,
    required this.deadline,
    required this.timeLeft,
    required this.status,
    required this.documentInfo,
    required this.submissionNote,
    required this.isCompleted,
    required this.isOverdue,
    this.deadlineAt,
  });

  final String title;
  final String course;
  final String description;
  final String deadline;
  final String timeLeft;
  final String status;
  final String? documentInfo;
  final String? submissionNote;
  final bool isCompleted;
  final bool isOverdue;
  final DateTime? deadlineAt;

  AssignmentItem copyWith({
    String? timeLeft,
    String? status,
    String? documentInfo,
    String? submissionNote,
    bool? isCompleted,
    bool? isOverdue,
    DateTime? deadlineAt,
  }) {
    return AssignmentItem(
      title: title,
      course: course,
      description: description,
      deadline: deadline,
      timeLeft: timeLeft ?? this.timeLeft,
      status: status ?? this.status,
      documentInfo: documentInfo ?? this.documentInfo,
      submissionNote: submissionNote ?? this.submissionNote,
      isCompleted: isCompleted ?? this.isCompleted,
      isOverdue: isOverdue ?? this.isOverdue,
      deadlineAt: deadlineAt ?? this.deadlineAt,
    );
  }

  factory AssignmentItem.fromJson(Map<String, dynamic> json) {
    return AssignmentItem(
      title: json['title'] as String,
      course: json['course'] as String,
      description: json['description'] as String,
      deadline: json['deadline'] as String,
      timeLeft: json['timeLeft'] as String,
      status: json['status'] as String,
      documentInfo: json['documentInfo'] as String?,
      submissionNote: json['submissionNote'] as String?,
      isCompleted: json['isCompleted'] as bool,
      isOverdue: json['isOverdue'] as bool,
      deadlineAt: DateTime.tryParse((json['deadlineAt'] as String?) ?? ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'course': course,
      'description': description,
      'deadline': deadline,
      'timeLeft': timeLeft,
      'status': status,
      'documentInfo': documentInfo,
      'submissionNote': submissionNote,
      'isCompleted': isCompleted,
      'isOverdue': isOverdue,
      'deadlineAt': deadlineAt?.toIso8601String(),
    };
  }
}

class AnnouncementItem {
  const AnnouncementItem({
    required this.title,
    required this.description,
    required this.scope,
    required this.date,
    required this.isNew,
    this.publishedAt,
  });

  final String title;
  final String description;
  final ScopeType scope;
  final String date;
  final bool isNew;
  final DateTime? publishedAt;

  factory AnnouncementItem.fromJson(Map<String, dynamic> json) {
    return AnnouncementItem(
      title: json['title'] as String,
      description: json['description'] as String,
      scope: scopeTypeFromString(json['scope'] as String),
      date: json['date'] as String,
      isNew: json['isNew'] as bool,
      publishedAt: DateTime.tryParse((json['publishedAt'] as String?) ?? ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'scope': scope.name,
      'date': date,
      'isNew': isNew,
      'publishedAt': publishedAt?.toIso8601String(),
    };
  }
}

class CalendarEvent {
  const CalendarEvent({
    required this.title,
    required this.range,
    required this.color,
    this.startsAt,
    this.endsAt,
    this.eventType,
  });

  final String title;
  final String range;
  final Color color;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String? eventType;

  factory CalendarEvent.fromJson(Map<String, dynamic> json) {
    return CalendarEvent(
      title: json['title'] as String,
      range: json['range'] as String,
      color: colorFromJson(json['color']),
      startsAt: DateTime.tryParse((json['startsAt'] as String?) ?? ''),
      endsAt: DateTime.tryParse((json['endsAt'] as String?) ?? ''),
      eventType: json['eventType'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'range': range,
      'color': colorToJson(color),
      'startsAt': startsAt?.toIso8601String(),
      'endsAt': endsAt?.toIso8601String(),
      'eventType': eventType,
    };
  }
}

class GroupItem {
  const GroupItem({
    this.id,
    required this.name,
    required this.memberCount,
    required this.muted,
    required this.color,
    this.avatarIndex = 0,
    this.isDirect = false,
    this.mutedUntil,
    this.avatarPath,
    this.isReadOnly = false,
    this.readOnlyReason,
  });

  final String name;
  final String? id;
  final String memberCount;
  final bool muted;
  final Color color;
  final int avatarIndex;
  final bool isDirect;
  final String? mutedUntil;
  final String? avatarPath;
  final bool isReadOnly;
  final String? readOnlyReason;

  GroupItem copyWith({
    String? name,
    String? id,
    String? memberCount,
    bool? muted,
    int? avatarIndex,
    bool? isDirect,
    String? mutedUntil,
    String? avatarPath,
    bool? isReadOnly,
    String? readOnlyReason,
  }) {
    return GroupItem(
      name: name ?? this.name,
      id: id ?? this.id,
      memberCount: memberCount ?? this.memberCount,
      muted: muted ?? this.muted,
      color: color,
      avatarIndex: avatarIndex ?? this.avatarIndex,
      isDirect: isDirect ?? this.isDirect,
      mutedUntil: mutedUntil ?? this.mutedUntil,
      avatarPath: avatarPath ?? this.avatarPath,
      isReadOnly: isReadOnly ?? this.isReadOnly,
      readOnlyReason: readOnlyReason ?? this.readOnlyReason,
    );
  }

  factory GroupItem.fromJson(Map<String, dynamic> json) {
    return GroupItem(
      name: json['name'] as String,
      id: json['id'] as String?,
      memberCount: json['memberCount'] as String,
      muted: json['muted'] as bool,
      color: colorFromJson(json['color']),
      avatarIndex: json['avatarIndex'] as int? ?? 0,
      isDirect: json['isDirect'] as bool? ?? false,
      mutedUntil: json['mutedUntil'] as String?,
      avatarPath: json['avatarPath'] as String?,
      isReadOnly: json['isReadOnly'] as bool? ?? false,
      readOnlyReason: json['readOnlyReason'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'id': id,
      'memberCount': memberCount,
      'muted': muted,
      'color': colorToJson(color),
      'avatarIndex': avatarIndex,
      'isDirect': isDirect,
      'mutedUntil': mutedUntil,
      'avatarPath': avatarPath,
      'isReadOnly': isReadOnly,
      'readOnlyReason': readOnlyReason,
    };
  }
}

class ChatMessage {
  const ChatMessage({
    this.id,
    this.localTempId,
    this.senderProfileId,
    this.senderAvatarPath,
    required this.sender,
    required this.message,
    required this.time,
    required this.isMe,
    this.replyTo,
    this.attachment,
    this.messageType = 'text',
    this.payload,
    this.isSystem = false,
    this.createdAt,
    this.sendStatus = ChatSendStatus.sent,
  });

  final String? id;
  final String? localTempId;
  final String? senderProfileId;
  final String? senderAvatarPath;
  final String sender;
  final String message;
  final String time;
  final bool isMe;
  final String? replyTo;
  final String? attachment;
  final String messageType;
  final Map<String, dynamic>? payload;
  final bool isSystem;
  final DateTime? createdAt;
  final ChatSendStatus sendStatus;

  ChatMessage copyWith({
    String? id,
    String? localTempId,
    String? senderProfileId,
    String? senderAvatarPath,
    String? sender,
    String? message,
    String? time,
    bool? isMe,
    String? replyTo,
    String? attachment,
    String? messageType,
    Map<String, dynamic>? payload,
    bool? isSystem,
    DateTime? createdAt,
    ChatSendStatus? sendStatus,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      localTempId: localTempId ?? this.localTempId,
      senderProfileId: senderProfileId ?? this.senderProfileId,
      senderAvatarPath: senderAvatarPath ?? this.senderAvatarPath,
      sender: sender ?? this.sender,
      message: message ?? this.message,
      time: time ?? this.time,
      isMe: isMe ?? this.isMe,
      replyTo: replyTo ?? this.replyTo,
      attachment: attachment ?? this.attachment,
      messageType: messageType ?? this.messageType,
      payload: payload ?? this.payload,
      isSystem: isSystem ?? this.isSystem,
      createdAt: createdAt ?? this.createdAt,
      sendStatus: sendStatus ?? this.sendStatus,
    );
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String?,
      localTempId: json['localTempId'] as String?,
      senderProfileId: json['senderProfileId'] as String?,
      senderAvatarPath: json['senderAvatarPath'] as String?,
      sender: json['sender'] as String,
      message: json['message'] as String,
      time: json['time'] as String,
      isMe: json['isMe'] as bool,
      replyTo: json['replyTo'] as String?,
      attachment: json['attachment'] as String?,
      messageType: (json['messageType'] as String?) ?? 'text',
      payload: (json['payload'] as Map?)?.cast<String, dynamic>(),
      isSystem: json['isSystem'] as bool? ?? false,
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? ''),
      sendStatus: chatSendStatusFromString(json['sendStatus'] as String?),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'localTempId': localTempId,
      'senderProfileId': senderProfileId,
      'senderAvatarPath': senderAvatarPath,
      'sender': sender,
      'message': message,
      'time': time,
      'isMe': isMe,
      'replyTo': replyTo,
      'attachment': attachment,
      'messageType': messageType,
      'payload': payload,
      'isSystem': isSystem,
      'createdAt': createdAt?.toIso8601String(),
      'sendStatus': sendStatus.name,
    };
  }
}

class StudentOption {
  const StudentOption({
    this.profileId,
    required this.name,
    required this.number,
    required this.role,
    this.avatarPath,
    this.membershipRole,
  });

  final String? profileId;
  final String name;
  final String number;
  final String role;
  final String? avatarPath;
  final String? membershipRole;

  factory StudentOption.fromJson(Map<String, dynamic> json) {
    return StudentOption(
      profileId: json['profileId'] as String?,
      name: json['name'] as String,
      number: json['number'] as String,
      role: json['role'] as String,
      avatarPath: json['avatarPath'] as String?,
      membershipRole: json['membershipRole'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'profileId': profileId,
      'name': name,
      'number': number,
      'role': role,
      'avatarPath': avatarPath,
      'membershipRole': membershipRole,
    };
  }
}
