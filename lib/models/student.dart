import 'dart:convert';

enum CourseStatus { active, preserved, upcoming, completed }

class CourseEnrollment {
  final String id;
  final String courseName;
  final double tuitionFee;
  final DateTime startDate;
  final DateTime endDate;
  final int reminderDaysBefore;
  final CourseStatus status;
  final bool isPaid;
  final DateTime? pauseDate;
  final int preservedDays;
  final String? pauseReason;
  final int holidayBonusDays;

  CourseEnrollment({
    required this.id,
    required this.courseName,
    required this.tuitionFee,
    required this.startDate,
    required this.endDate,
    this.reminderDaysBefore = 5,
    this.status = CourseStatus.active,
    this.isPaid = true,
    this.pauseDate,
    this.preservedDays = 0,
    this.pauseReason,
    this.holidayBonusDays = 0,
  });

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  int remainingDays([DateTime? referenceDate]) {
    if (status == CourseStatus.preserved) return preservedDays;
    if (status == CourseStatus.completed) return 0;
    final today = dateOnly(referenceDate ?? DateTime.now());
    return dateOnly(endDate).difference(today).inDays;
  }

  bool isOverdue([DateTime? referenceDate]) {
    return status == CourseStatus.active && remainingDays(referenceDate) < 0;
  }

  bool isDueSoon([DateTime? referenceDate]) {
    if (status != CourseStatus.active) return false;
    final d = remainingDays(referenceDate);
    return d >= 0 && d <= reminderDaysBefore;
  }

  CourseEnrollment pauseCourse(DateTime onDate, {String? reason}) {
    final pDate = dateOnly(onDate);
    final diff = dateOnly(endDate).difference(pDate).inDays;
    return copyWith(
      status: CourseStatus.preserved,
      pauseDate: pDate,
      preservedDays: diff > 0 ? diff : 0,
      pauseReason: reason ?? '',
    );
  }

  CourseEnrollment resumeCourse(DateTime resumeDate) {
    final rDate = dateOnly(resumeDate);
    return copyWith(
      status: CourseStatus.active,
      startDate: rDate,
      endDate: rDate.add(Duration(days: preservedDays)),
      clearPause: true,
      preservedDays: 0,
    );
  }

  CourseEnrollment addHolidayBonus(int days) {
    return copyWith(
      endDate: dateOnly(endDate).add(Duration(days: days)),
      holidayBonusDays: holidayBonusDays + days,
    );
  }

  CourseEnrollment copyWith({
    String? id,
    String? courseName,
    double? tuitionFee,
    DateTime? startDate,
    DateTime? endDate,
    int? reminderDaysBefore,
    CourseStatus? status,
    bool? isPaid,
    DateTime? pauseDate,
    int? preservedDays,
    String? pauseReason,
    int? holidayBonusDays,
    bool clearPause = false,
  }) {
    return CourseEnrollment(
      id: id ?? this.id,
      courseName: courseName ?? this.courseName,
      tuitionFee: tuitionFee ?? this.tuitionFee,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      status: status ?? this.status,
      isPaid: isPaid ?? this.isPaid,
      pauseDate: clearPause ? null : (pauseDate ?? this.pauseDate),
      preservedDays: preservedDays ?? this.preservedDays,
      pauseReason: clearPause ? null : (pauseReason ?? this.pauseReason),
      holidayBonusDays: holidayBonusDays ?? this.holidayBonusDays,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'courseName': courseName,
        'tuitionFee': tuitionFee,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'reminderDaysBefore': reminderDaysBefore,
        'status': status.name,
        'isPaid': isPaid,
        'pauseDate': pauseDate?.toIso8601String(),
        'preservedDays': preservedDays,
        'pauseReason': pauseReason,
        'holidayBonusDays': holidayBonusDays,
      };

  factory CourseEnrollment.fromMap(Map<String, dynamic> map) {
    final statusName = (map['status'] as String?) ?? 'active';
    final status = CourseStatus.values.firstWhere(
      (e) => e.name == statusName,
      orElse: () => CourseStatus.active,
    );
    return CourseEnrollment(
      id: map['id'] as String,
      courseName: map['courseName'] as String,
      tuitionFee: (map['tuitionFee'] as num).toDouble(),
      startDate: DateTime.parse(map['startDate'] as String),
      endDate: DateTime.parse(map['endDate'] as String),
      reminderDaysBefore: (map['reminderDaysBefore'] as int?) ?? 5,
      status: status,
      isPaid: (map['isPaid'] as bool?) ?? true,
      pauseDate: map['pauseDate'] != null
          ? DateTime.parse(map['pauseDate'] as String)
          : null,
      preservedDays: (map['preservedDays'] as int?) ?? 0,
      pauseReason: map['pauseReason'] as String?,
      holidayBonusDays: (map['holidayBonusDays'] as int?) ?? 0,
    );
  }
}

class HolidayLog {
  final String id;
  final String name;
  final int days;
  final int affectedCount;
  final DateTime appliedDate;

  HolidayLog({
    required this.id,
    required this.name,
    required this.days,
    required this.affectedCount,
    required this.appliedDate,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'days': days,
        'affectedCount': affectedCount,
        'appliedDate': appliedDate.toIso8601String(),
      };

  factory HolidayLog.fromMap(Map<String, dynamic> map) => HolidayLog(
        id: map['id'] as String,
        name: map['name'] as String,
        days: map['days'] as int,
        affectedCount: map['affectedCount'] as int,
        appliedDate: DateTime.parse(map['appliedDate'] as String),
      );
}

class Student {
  final String id;
  final String fullName;
  final bool isGroup;
  final String groupName;
  final List<String> members;
  final String phone;
  final String notes;
  final List<CourseEnrollment> courses;

  Student({
    required this.id,
    required this.fullName,
    this.isGroup = false,
    this.groupName = '',
    List<String>? members,
    this.phone = '',
    this.notes = '',
    required this.courses,
  }) : members = members ?? [fullName];

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  Student copyWith({
    String? id,
    String? fullName,
    bool? isGroup,
    String? groupName,
    List<String>? members,
    String? phone,
    String? notes,
    List<CourseEnrollment>? courses,
  }) {
    return Student(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      isGroup: isGroup ?? this.isGroup,
      groupName: groupName ?? this.groupName,
      members: members ?? this.members,
      phone: phone ?? this.phone,
      notes: notes ?? this.notes,
      courses: courses ?? this.courses,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'fullName': fullName,
        'isGroup': isGroup,
        'groupName': groupName,
        'members': members,
        'phone': phone,
        'notes': notes,
        'courses': courses.map((c) => c.toMap()).toList(),
      };

  factory Student.fromMap(Map<String, dynamic> map) => Student(
        id: map['id'] as String,
        fullName: map['fullName'] as String,
        isGroup: (map['isGroup'] as bool?) ?? false,
        groupName: (map['groupName'] as String?) ?? '',
        members: map['members'] != null
            ? List<String>.from(map['members'] as List<dynamic>)
            : [map['fullName'] as String],
        phone: (map['phone'] as String?) ?? '',
        notes: (map['notes'] as String?) ?? '',
        courses: (map['courses'] as List<dynamic>)
            .map((e) => CourseEnrollment.fromMap(e as Map<String, dynamic>))
            .toList(),
      );

  String toJson() => json.encode(toMap());
  factory Student.fromJson(String source) => Student.fromMap(json.decode(source));
}
