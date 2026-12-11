import 'dart:convert';

enum CourseStatus { active, preserved, upcoming, completed }

class LessonLog {
  final String id;
  final String date; // YYYY-MM-DD
  final String title;
  final String note;

  LessonLog({
    required this.id,
    required this.date,
    required this.title,
    this.note = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'title': title,
        'note': note,
      };

  factory LessonLog.fromMap(Map<String, dynamic> map) => LessonLog(
        id: (map['id'] as String?) ?? '',
        date: (map['date'] as String?) ?? '',
        title: (map['title'] as String?) ?? '',
        note: (map['note'] as String?) ?? '',
      );
}

class AttendanceRecord {
  final String date; // YYYY-MM-DD
  final String status; // 'present' | 'absent' | 'makeup'
  final String note;

  AttendanceRecord({
    required this.date,
    required this.status,
    this.note = '',
  });

  Map<String, dynamic> toMap() => {
        'date': date,
        'status': status,
        'note': note,
      };

  factory AttendanceRecord.fromMap(Map<String, dynamic> map) => AttendanceRecord(
        date: (map['date'] as String?) ?? '',
        status: (map['status'] as String?) ?? 'present',
        note: (map['note'] as String?) ?? '',
      );
}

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
  final int personalMakeupDays;
  final int discountPercent;
  final bool isExempt;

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
    this.personalMakeupDays = 0,
    this.discountPercent = 0,
    this.isExempt = false,
  });

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Học phí thực đóng sau khi áp dụng miễn giảm (10%-50%) hoặc miễn học phí (100%)
  double get finalFee {
    if (isExempt) return 0;
    final pct = discountPercent.clamp(0, 50);
    return (tuitionFee * (100 - pct) / 100).roundToDouble();
  }

  /// Ngày hạn đóng thực tế:
  /// - Nếu chưa nộp HP và đang trong khóa mới: tính từ ngày bắt đầu khóa mới (startDate)
  /// - Nếu khóa đã kết thúc (today > endDate): tính từ ngày bắt đầu khóa kế tiếp (= endDate)
  /// - Nếu đã nộp HP: tính theo ngày kết thúc khóa (endDate)
  DateTime get effectiveDueDate {
    final today = dateOnly(DateTime.now());
    if (!isPaid) {
      if (today.isAfter(dateOnly(endDate))) return endDate;
      return startDate;
    }
    return endDate;
  }

  int remainingDays([DateTime? referenceDate]) {
    if (status == CourseStatus.preserved) return preservedDays;
    if (status == CourseStatus.completed) return 0;
    final today = dateOnly(referenceDate ?? DateTime.now());
    final due = !isPaid
        ? (today.isAfter(dateOnly(endDate)) ? endDate : startDate)
        : endDate;
    return dateOnly(due).difference(today).inDays;
  }

  bool isOverdue([DateTime? referenceDate]) {
    if (isExempt || isPaid || status == CourseStatus.completed || status == CourseStatus.preserved) {
      return false;
    }
    return remainingDays(referenceDate) < 0;
  }

  bool isDueSoon([DateTime? referenceDate]) {
    if (status == CourseStatus.completed || status == CourseStatus.preserved) {
      return false;
    }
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
    int? personalMakeupDays,
    int? discountPercent,
    bool? isExempt,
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
      personalMakeupDays: personalMakeupDays ?? this.personalMakeupDays,
      discountPercent: discountPercent ?? this.discountPercent,
      isExempt: isExempt ?? this.isExempt,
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
        'personalMakeupDays': personalMakeupDays,
        'discountPercent': discountPercent,
        'isExempt': isExempt,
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
      personalMakeupDays: (map['personalMakeupDays'] as num?)?.toInt() ?? 0,
      discountPercent: (map['discountPercent'] as int?) ?? 0,
      isExempt: (map['isExempt'] as bool?) ?? false,
    );
  }
}

class MemberProfile {
  final String name;
  final String gender;
  final String birthDate;
  final String avatarData;
  final String level;
  final String recitalPiece;
  final String teacherComment;
  final List<LessonLog> lessonHistory;
  final String progressNote;
  final String practiceVideoUrl;
  final String sheetMusicUrl;
  final String studentVideoUrl;
  final int birthdayGiftedYear;

  MemberProfile({
    required this.name,
    this.gender = 'female',
    this.birthDate = '',
    this.avatarData = '',
    this.level = '',
    this.recitalPiece = '',
    this.teacherComment = '',
    List<LessonLog>? lessonHistory,
    this.progressNote = '',
    this.practiceVideoUrl = '',
    this.sheetMusicUrl = '',
    this.studentVideoUrl = '',
    this.birthdayGiftedYear = 0,
  }) : lessonHistory = lessonHistory ?? const [];

  MemberProfile copyWith({
    String? name,
    String? gender,
    String? birthDate,
    String? avatarData,
    String? level,
    String? recitalPiece,
    String? teacherComment,
    List<LessonLog>? lessonHistory,
    String? progressNote,
    String? practiceVideoUrl,
    String? sheetMusicUrl,
    String? studentVideoUrl,
    int? birthdayGiftedYear,
  }) =>
      MemberProfile(
        name: name ?? this.name,
        gender: gender ?? this.gender,
        birthDate: birthDate ?? this.birthDate,
        avatarData: avatarData ?? this.avatarData,
        level: level ?? this.level,
        recitalPiece: recitalPiece ?? this.recitalPiece,
        teacherComment: teacherComment ?? this.teacherComment,
        lessonHistory: lessonHistory ?? this.lessonHistory,
        progressNote: progressNote ?? this.progressNote,
        practiceVideoUrl: practiceVideoUrl ?? this.practiceVideoUrl,
        sheetMusicUrl: sheetMusicUrl ?? this.sheetMusicUrl,
        studentVideoUrl: studentVideoUrl ?? this.studentVideoUrl,
        birthdayGiftedYear: birthdayGiftedYear ?? this.birthdayGiftedYear,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'gender': gender,
        'birthDate': birthDate,
        'avatarData': avatarData,
        'level': level,
        'recitalPiece': recitalPiece,
        'teacherComment': teacherComment,
        'lessonHistory': lessonHistory.map((e) => e.toMap()).toList(),
        'progressNote': progressNote,
        'practiceVideoUrl': practiceVideoUrl,
        'sheetMusicUrl': sheetMusicUrl,
        'studentVideoUrl': studentVideoUrl,
        'birthdayGiftedYear': birthdayGiftedYear,
      };

  factory MemberProfile.fromMap(Map<String, dynamic> map) => MemberProfile(
        name: (map['name'] as String?) ?? '',
        gender: (map['gender'] as String?) ?? 'female',
        birthDate: (map['birthDate'] as String?) ?? '',
        avatarData: (map['avatarData'] as String?) ?? '',
        level: (map['level'] as String?) ?? '',
        recitalPiece: (map['recitalPiece'] as String?) ?? '',
        teacherComment: (map['teacherComment'] as String?) ?? '',
        lessonHistory: map['lessonHistory'] != null
            ? (map['lessonHistory'] as List<dynamic>)
                .map((e) => LessonLog.fromMap(e as Map<String, dynamic>))
                .toList()
            : const [],
        progressNote: (map['progressNote'] as String?) ?? '',
        practiceVideoUrl: (map['practiceVideoUrl'] as String?) ?? '',
        sheetMusicUrl: (map['sheetMusicUrl'] as String?) ?? '',
        studentVideoUrl: (map['studentVideoUrl'] as String?) ?? '',
        birthdayGiftedYear: (map['birthdayGiftedYear'] as num?)?.toInt() ?? 0,
      );
}

class PaymentTransaction {
  final String id;
  final String date;
  final String studentName;
  final String courseName;
  final double amount;
  final String type; // 'paid' | 'refund'
  final String note;

  PaymentTransaction({
    required this.id,
    required this.date,
    required this.studentName,
    required this.courseName,
    required this.amount,
    this.type = 'paid',
    this.note = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'studentName': studentName,
        'courseName': courseName,
        'amount': amount,
        'type': type,
        'note': note,
      };

  factory PaymentTransaction.fromMap(Map<String, dynamic> map) =>
      PaymentTransaction(
        id: (map['id'] as String?) ?? '',
        date: (map['date'] as String?) ?? '',
        studentName: (map['studentName'] as String?) ?? '',
        courseName: (map['courseName'] as String?) ?? '',
        amount: ((map['amount'] as num?) ?? 0).toDouble(),
        type: (map['type'] as String?) ?? 'paid',
        note: (map['note'] as String?) ?? '',
      );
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
  final String parentName;
  final String parentPin;
  final String parentTitle;
  final String gender; // 'male' | 'female'
  final String birthDate; // YYYY-MM-DD
  final int birthdayGiftedYear;
  final String avatarData; // base64 or data URI
  final bool isDropped;
  final List<MemberProfile> memberProfiles;
  final String notes;
  final List<String> scheduleDays; // e.g. ['T3', 'T5']
  final String scheduleSlot; // e.g. '18:00'
  final String level;
  final String recitalPiece;
  final String teacherComment;
  final List<LessonLog> lessonHistory;
  final String progressNote; // e.g. 'Methode Rose bài 18'
  final String practiceVideoUrl;
  final String sheetMusicUrl;
  final String studentVideoUrl;
  final List<AttendanceRecord> attendance;
  final List<CourseEnrollment> courses;

  Student({
    required this.id,
    required this.fullName,
    this.isGroup = false,
    this.groupName = '',
    List<String>? members,
    this.phone = '',
    this.parentName = '',
    this.parentPin = '',
    this.parentTitle = 'chị',
    this.gender = 'female',
    this.birthDate = '',
    this.birthdayGiftedYear = 0,
    this.avatarData = '',
    this.isDropped = false,
    List<MemberProfile>? memberProfiles,
    this.notes = '',
    List<String>? scheduleDays,
    this.scheduleSlot = '',
    this.level = '',
    this.recitalPiece = '',
    this.teacherComment = '',
    List<LessonLog>? lessonHistory,
    this.progressNote = '',
    this.practiceVideoUrl = '',
    this.sheetMusicUrl = '',
    this.studentVideoUrl = '',
    List<AttendanceRecord>? attendance,
    required this.courses,
  })  : members = members ?? [fullName],
        scheduleDays = scheduleDays ?? const [],
        lessonHistory = lessonHistory ?? const [],
        attendance = attendance ?? const [],
        memberProfiles = memberProfiles ?? (members ?? [fullName]).map((n) => MemberProfile(name: n, gender: gender)).toList();

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  int get headcount => members.isNotEmpty ? members.length : 1;

  /// Đánh giá 1-5 sao vàng dựa trên lịch sử đóng học phí đúng hạn
  int get starRating {
    if (courses.isEmpty) return 5;
    int maxOverdueDays = 0;
    bool hasUnpaidActive = false;
    bool hasUnpaidUpcoming = false;

    for (final c in courses) {
      if (c.isExempt || c.isPaid || c.status == CourseStatus.completed || c.status == CourseStatus.preserved) {
        continue;
      }
      final days = c.remainingDays();
      if (days < 0) {
        final over = days.abs();
        if (over > maxOverdueDays) maxOverdueDays = over;
      }
      if (!c.isPaid) {
        if (c.status == CourseStatus.upcoming) {
          hasUnpaidUpcoming = true;
        } else {
          hasUnpaidActive = true;
        }
      }
    }

    if (maxOverdueDays > 30) return 1;
    if (maxOverdueDays >= 8) return 2;
    if (maxOverdueDays >= 1) return 3;
    if (hasUnpaidActive || hasUnpaidUpcoming) return 4;
    return 5;
  }

  int get owedMakeupCount {
    final absent = attendance.where((a) => a.status == 'absent').length;
    final makeup = attendance.where((a) => a.status == 'makeup').length;
    final diff = absent - makeup;
    return diff > 0 ? diff : 0;
  }

  Student copyWith({
    String? id,
    String? fullName,
    bool? isGroup,
    String? groupName,
    List<String>? members,
    String? phone,
    String? parentName,
    String? parentPin,
    String? parentTitle,
    String? gender,
    String? birthDate,
    int? birthdayGiftedYear,
    String? avatarData,
    bool? isDropped,
    List<MemberProfile>? memberProfiles,
    String? notes,
    List<String>? scheduleDays,
    String? scheduleSlot,
    String? level,
    String? recitalPiece,
    String? teacherComment,
    List<LessonLog>? lessonHistory,
    String? progressNote,
    String? practiceVideoUrl,
    String? sheetMusicUrl,
    String? studentVideoUrl,
    List<AttendanceRecord>? attendance,
    List<CourseEnrollment>? courses,
  }) {
    return Student(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      isGroup: isGroup ?? this.isGroup,
      groupName: groupName ?? this.groupName,
      members: members ?? this.members,
      phone: phone ?? this.phone,
      parentName: parentName ?? this.parentName,
      parentPin: parentPin ?? this.parentPin,
      parentTitle: parentTitle ?? this.parentTitle,
      gender: gender ?? this.gender,
      birthDate: birthDate ?? this.birthDate,
      birthdayGiftedYear: birthdayGiftedYear ?? this.birthdayGiftedYear,
      avatarData: avatarData ?? this.avatarData,
      isDropped: isDropped ?? this.isDropped,
      memberProfiles: memberProfiles ?? this.memberProfiles,
      notes: notes ?? this.notes,
      scheduleDays: scheduleDays ?? this.scheduleDays,
      scheduleSlot: scheduleSlot ?? this.scheduleSlot,
      level: level ?? this.level,
      recitalPiece: recitalPiece ?? this.recitalPiece,
      teacherComment: teacherComment ?? this.teacherComment,
      lessonHistory: lessonHistory ?? this.lessonHistory,
      progressNote: progressNote ?? this.progressNote,
      practiceVideoUrl: practiceVideoUrl ?? this.practiceVideoUrl,
      sheetMusicUrl: sheetMusicUrl ?? this.sheetMusicUrl,
      studentVideoUrl: studentVideoUrl ?? this.studentVideoUrl,
      attendance: attendance ?? this.attendance,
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
        'parentName': parentName,
        'parentPin': parentPin,
        'parentTitle': parentTitle,
        'gender': gender,
        'birthDate': birthDate,
        'birthdayGiftedYear': birthdayGiftedYear,
        'avatarData': avatarData,
        'isDropped': isDropped,
        'memberProfiles': memberProfiles.map((m) => m.toMap()).toList(),
        'notes': notes,
        'scheduleDays': scheduleDays,
        'scheduleSlot': scheduleSlot,
        'level': level,
        'recitalPiece': recitalPiece,
        'teacherComment': teacherComment,
        'lessonHistory': lessonHistory.map((e) => e.toMap()).toList(),
        'progressNote': progressNote,
        'practiceVideoUrl': practiceVideoUrl,
        'sheetMusicUrl': sheetMusicUrl,
        'studentVideoUrl': studentVideoUrl,
        'attendance': attendance.map((a) => a.toMap()).toList(),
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
        parentName: (map['parentName'] as String?) ?? '',
        parentPin: (map['parentPin'] as String?) ?? '',
        parentTitle: (map['parentTitle'] as String?) ?? 'chị',
        gender: (map['gender'] as String?) ?? 'female',
        birthDate: (map['birthDate'] as String?) ?? '',
        birthdayGiftedYear: (map['birthdayGiftedYear'] as num?)?.toInt() ?? 0,
        avatarData: (map['avatarData'] as String?) ?? '',
        isDropped: (map['isDropped'] as bool?) ?? false,
        memberProfiles: map['memberProfiles'] != null ? (map['memberProfiles'] as List<dynamic>).map((e) => MemberProfile.fromMap(e as Map<String, dynamic>)).toList() : null,
        notes: (map['notes'] as String?) ?? '',
        scheduleDays: map['scheduleDays'] != null
            ? List<String>.from(map['scheduleDays'] as List<dynamic>)
            : const [],
        scheduleSlot: (map['scheduleSlot'] as String?) ?? '',
        level: (map['level'] as String?) ?? '',
        recitalPiece: (map['recitalPiece'] as String?) ?? '',
        teacherComment: (map['teacherComment'] as String?) ?? '',
        lessonHistory: map['lessonHistory'] != null
            ? (map['lessonHistory'] as List<dynamic>)
                .map((e) => LessonLog.fromMap(e as Map<String, dynamic>))
                .toList()
            : const [],
        progressNote: (map['progressNote'] as String?) ?? '',
        practiceVideoUrl: (map['practiceVideoUrl'] as String?) ?? '',
        sheetMusicUrl: (map['sheetMusicUrl'] as String?) ?? '',
        studentVideoUrl: (map['studentVideoUrl'] as String?) ?? '',
        attendance: map['attendance'] != null
            ? (map['attendance'] as List<dynamic>)
                .map((e) => AttendanceRecord.fromMap(e as Map<String, dynamic>))
                .toList()
            : const [],
        courses: (map['courses'] as List<dynamic>)
            .map((e) => CourseEnrollment.fromMap(e as Map<String, dynamic>))
            .toList(),
      );

  String toJson() => json.encode(toMap());
  factory Student.fromJson(String source) => Student.fromMap(json.decode(source));
}


class UpcomingBirthday {
  final Student student;
  final int memberIndex; // -1 for individual student, >=0 for family group member
  final String personName;
  final String groupLabel;
  final DateTime nextDate;
  final int daysUntil;
  final int turningAge;
  final int targetYear;
  final bool isGifted;

  const UpcomingBirthday({
    required this.student,
    required this.memberIndex,
    required this.personName,
    required this.groupLabel,
    required this.nextDate,
    required this.daysUntil,
    required this.turningAge,
    required this.targetYear,
    required this.isGifted,
  });

  static ({int y, int m, int d})? parseBirthParts(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s);
    if (iso != null) {
      final y = int.tryParse(iso.group(1)!) ?? 0;
      final m = int.tryParse(iso.group(2)!) ?? 0;
      final d = int.tryParse(iso.group(3)!) ?? 0;
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) return (y: y, m: m, d: d);
    }
    final vn = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(s);
    if (vn != null) {
      final d = int.tryParse(vn.group(1)!) ?? 0;
      final m = int.tryParse(vn.group(2)!) ?? 0;
      final y = int.tryParse(vn.group(3)!) ?? 0;
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) return (y: y, m: m, d: d);
    }
    return null;
  }

  static DateTime _birthdayInYear(int year, int month, int day) {
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, day > lastDay ? lastDay : day);
  }

  static DateTime? computeNextBirthday(String rawBirthDate, DateTime today) {
    final p = parseBirthParts(rawBirthDate);
    if (p == null) return null;
    var candidate = _birthdayInYear(today.year, p.m, p.d);
    if (candidate.isBefore(today)) {
      candidate = _birthdayInYear(today.year + 1, p.m, p.d);
    }
    return candidate;
  }

  static List<UpcomingBirthday> collectUpcoming(
    List<Student> students, {
    int windowDays = 14,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final results = <UpcomingBirthday>[];

    void checkPerson(
      Student s,
      int mIdx,
      String name,
      String birthDate,
      int giftedYear,
    ) {
      final parts = parseBirthParts(birthDate);
      if (parts == null) return;
      final nextDate = computeNextBirthday(birthDate, today);
      if (nextDate == null) return;
      final diff = nextDate.difference(today).inDays;
      if (diff < 0 || diff > windowDays) return;
      final targetYear = nextDate.year;
      final turningAge =
          (parts.y > 1900 && targetYear > parts.y) ? (targetYear - parts.y) : 0;
      results.add(
        UpcomingBirthday(
          student: s,
          memberIndex: mIdx,
          personName: name.isNotEmpty ? name : s.fullName,
          groupLabel: s.isGroup
              ? (s.groupName.isNotEmpty ? s.groupName : s.fullName)
              : '',
          nextDate: nextDate,
          daysUntil: diff,
          turningAge: turningAge,
          targetYear: targetYear,
          isGifted: giftedYear == targetYear,
        ),
      );
    }

    for (final s in students) {
      if (s.isDropped) continue;
      if (s.isGroup && s.memberProfiles.isNotEmpty) {
        for (int i = 0; i < s.memberProfiles.length; i++) {
          final mp = s.memberProfiles[i];
          if (mp.birthDate.isNotEmpty) {
            checkPerson(s, i, mp.name, mp.birthDate, mp.birthdayGiftedYear);
          }
        }
      } else if (s.birthDate.isNotEmpty) {
        checkPerson(s, -1, s.fullName, s.birthDate, s.birthdayGiftedYear);
      }
    }

    results.sort((a, b) {
      final c = a.daysUntil.compareTo(b.daysUntil);
      if (c != 0) return c;
      return a.personName.toLowerCase().compareTo(b.personName.toLowerCase());
    });
    return results;
  }
}


class RecitalItem {
  final String id;
  final int order;
  final String studentId;
  final String performerName;
  final String pieceName;
  final String instrument;
  final String backingTrack;
  final String readiness; // 'preparing' | 'almost' | 'ready'
  final int durationMin;
  final String note;

  RecitalItem({
    required this.id,
    this.order = 1,
    this.studentId = '',
    required this.performerName,
    required this.pieceName,
    this.instrument = 'Piano',
    this.backingTrack = 'Không cần',
    this.readiness = 'preparing',
    this.durationMin = 3,
    this.note = '',
  });

  RecitalItem copyWith({
    String? id,
    int? order,
    String? studentId,
    String? performerName,
    String? pieceName,
    String? instrument,
    String? backingTrack,
    String? readiness,
    int? durationMin,
    String? note,
  }) =>
      RecitalItem(
        id: id ?? this.id,
        order: order ?? this.order,
        studentId: studentId ?? this.studentId,
        performerName: performerName ?? this.performerName,
        pieceName: pieceName ?? this.pieceName,
        instrument: instrument ?? this.instrument,
        backingTrack: backingTrack ?? this.backingTrack,
        readiness: readiness ?? this.readiness,
        durationMin: durationMin ?? this.durationMin,
        note: note ?? this.note,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'order': order,
        'studentId': studentId,
        'performerName': performerName,
        'pieceName': pieceName,
        'instrument': instrument,
        'backingTrack': backingTrack,
        'readiness': readiness,
        'durationMin': durationMin,
        'note': note,
      };

  factory RecitalItem.fromMap(Map<String, dynamic> map) => RecitalItem(
        id: (map['id'] as String?) ?? 'rec_${DateTime.now().millisecondsSinceEpoch}',
        order: (map['order'] as num?)?.toInt() ?? 1,
        studentId: (map['studentId'] as String?) ?? '',
        performerName: (map['performerName'] as String?) ?? '',
        pieceName: (map['pieceName'] as String?) ?? '',
        instrument: (map['instrument'] as String?) ?? 'Piano',
        backingTrack: (map['backingTrack'] as String?) ?? 'Không cần',
        readiness: (map['readiness'] as String?) ?? 'preparing',
        durationMin: (map['durationMin'] as num?)?.toInt() ?? 3,
        note: (map['note'] as String?) ?? '',
      );
}
