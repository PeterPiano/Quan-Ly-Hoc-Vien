import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/student.dart';

class AppSettings {
  final String centerName;
  final String centerSubtitle;
  final int defaultReminderDays;
  final String bankCode;
  final String bankAccount;
  final String bankOwner;
  final String googleSyncUrl;
  final String googleSyncKey;
  final String paymentPin;
  final String parentPortalUrl;
  final bool eventEnabled;
  final String eventTitle;
  final String eventDate;
  final String eventLocation;
  final String eventImage;
  final String timetableImage;
  final String timetableShift1Label;
  final String timetableShift1Time;
  final String timetableShift2Label;
  final String timetableShift2Time;
  final String timetableShift3Label;
  final String timetableShift3Time;
  final String timetableNote;
  final String eventDetails;
  final String eventSponsorNote;
  final bool eventSponsorNoteEnabled;
  final bool eventSponsorsEnabled;
  final String eventGalleryTitle;
  final String eventGalleryDriveUrl;
  final String portalTheme;
  final List<Map<String, dynamic>> eventSponsors;

  const AppSettings({
    this.centerName = 'Hùng Music Academy',
    this.centerSubtitle = 'Học Hôm Nay Tỏa Sáng Ngày Mai',
    this.defaultReminderDays = 5,
    this.bankCode = 'VCB',
    this.bankAccount = '',
    this.bankOwner = 'HUNG MUSIC ACADEMY',
    this.googleSyncUrl = '',
    this.googleSyncKey = '',
    this.paymentPin = '1234',
    this.parentPortalUrl = '',
    this.eventEnabled = false,
    this.eventTitle = '',
    this.eventDate = '',
    this.eventLocation = '',
    this.eventImage = '',
    this.timetableImage = '',
    this.timetableShift1Label = 'CA 1 • Thứ 2 – Thứ 7',
    this.timetableShift1Time = '15:00 – 16:30',
    this.timetableShift2Label = 'CA 2 • Thứ 2 – Thứ 7',
    this.timetableShift2Time = '17:00 – 18:30',
    this.timetableShift3Label = '',
    this.timetableShift3Time = '',
    this.timetableNote = 'Tuần học 2 buổi (học viên đăng ký theo ca phù hợp). Liên hệ đổi ca: 0964 927 464 (Thầy Hùng).',
    this.eventDetails = '',
    this.eventSponsorNote = '',
    this.eventSponsorNoteEnabled = true,
    this.eventSponsorsEnabled = true,
    this.eventGalleryTitle = 'Kho Ảnh & Video Sự Kiện',
    this.eventGalleryDriveUrl = '',
    this.portalTheme = 'none',
    this.eventSponsors = const [],
  });

  bool get hasBankConfig => bankAccount.trim().isNotEmpty;
  bool get hasGoogleSync => googleSyncUrl.trim().startsWith('https://');

  AppSettings copyWith({
    String? centerName,
    String? centerSubtitle,
    int? defaultReminderDays,
    String? bankCode,
    String? bankAccount,
    String? bankOwner,
    String? googleSyncUrl,
    String? googleSyncKey,
    String? paymentPin,
    String? parentPortalUrl,
    bool? eventEnabled,
    String? eventTitle,
    String? eventDate,
    String? eventLocation,
    String? eventImage,
    String? timetableImage,
    String? timetableShift1Label,
    String? timetableShift1Time,
    String? timetableShift2Label,
    String? timetableShift2Time,
    String? timetableShift3Label,
    String? timetableShift3Time,
    String? timetableNote,
    String? eventDetails,
    String? eventSponsorNote,
    bool? eventSponsorNoteEnabled,
    bool? eventSponsorsEnabled,
    String? eventGalleryTitle,
    String? eventGalleryDriveUrl,
    String? portalTheme,
    List<Map<String, dynamic>>? eventSponsors,
  }) {
    return AppSettings(
      centerName: centerName ?? this.centerName,
      centerSubtitle: centerSubtitle ?? this.centerSubtitle,
      defaultReminderDays: defaultReminderDays ?? this.defaultReminderDays,
      bankCode: bankCode ?? this.bankCode,
      bankAccount: bankAccount ?? this.bankAccount,
      bankOwner: bankOwner ?? this.bankOwner,
      googleSyncUrl: googleSyncUrl ?? this.googleSyncUrl,
      googleSyncKey: googleSyncKey ?? this.googleSyncKey,
      paymentPin: paymentPin ?? this.paymentPin,
      parentPortalUrl: parentPortalUrl ?? this.parentPortalUrl,
      eventEnabled: eventEnabled ?? this.eventEnabled,
      eventTitle: eventTitle ?? this.eventTitle,
      eventDate: eventDate ?? this.eventDate,
      eventLocation: eventLocation ?? this.eventLocation,
      eventImage: eventImage ?? this.eventImage,
      timetableImage: timetableImage ?? this.timetableImage,
      timetableShift1Label: timetableShift1Label ?? this.timetableShift1Label,
      timetableShift1Time: timetableShift1Time ?? this.timetableShift1Time,
      timetableShift2Label: timetableShift2Label ?? this.timetableShift2Label,
      timetableShift2Time: timetableShift2Time ?? this.timetableShift2Time,
      timetableShift3Label: timetableShift3Label ?? this.timetableShift3Label,
      timetableShift3Time: timetableShift3Time ?? this.timetableShift3Time,
      timetableNote: timetableNote ?? this.timetableNote,
      eventDetails: eventDetails ?? this.eventDetails,
      eventSponsorNote: eventSponsorNote ?? this.eventSponsorNote,
      eventSponsorNoteEnabled: eventSponsorNoteEnabled ?? this.eventSponsorNoteEnabled,
      eventSponsorsEnabled: eventSponsorsEnabled ?? this.eventSponsorsEnabled,
      eventGalleryTitle: eventGalleryTitle ?? this.eventGalleryTitle,
      eventGalleryDriveUrl: eventGalleryDriveUrl ?? this.eventGalleryDriveUrl,
      portalTheme: portalTheme ?? this.portalTheme,
      eventSponsors: eventSponsors ?? this.eventSponsors,
    );
  }

  Map<String, dynamic> toMap({bool includeSecret = true}) {
    final m = <String, dynamic>{
      'centerName': centerName,
      'centerSubtitle': centerSubtitle,
      'defaultReminderDays': defaultReminderDays,
      'bankCode': bankCode,
      'bankAccount': bankAccount,
      'bankOwner': bankOwner,
      'paymentPin': paymentPin,
      'parentPortalUrl': parentPortalUrl,
      'eventEnabled': eventEnabled,
      'eventTitle': eventTitle,
      'eventDate': eventDate,
      'eventLocation': eventLocation,
      'eventImage': eventImage,
      'timetableImage': timetableImage,
      'timetableShift1Label': timetableShift1Label,
      'timetableShift1Time': timetableShift1Time,
      'timetableShift2Label': timetableShift2Label,
      'timetableShift2Time': timetableShift2Time,
      'timetableShift3Label': timetableShift3Label,
      'timetableShift3Time': timetableShift3Time,
      'timetableNote': timetableNote,
      'eventDetails': eventDetails,
      'eventSponsorNote': eventSponsorNote,
      'eventSponsorNoteEnabled': eventSponsorNoteEnabled,
      'eventSponsorsEnabled': eventSponsorsEnabled,
      'eventGalleryTitle': eventGalleryTitle,
      'eventGalleryDriveUrl': eventGalleryDriveUrl,
      'portalTheme': portalTheme,
      'eventSponsors': eventSponsors,
    };
    if (includeSecret) {
      m['googleSyncUrl'] = googleSyncUrl;
      m['googleSyncKey'] = googleSyncKey;
    }
    return m;
  }

  factory AppSettings.fromMap(Map<String, dynamic> map) => AppSettings(
        centerName: (map['centerName'] as String?) ?? 'Hùng Music Academy',
        centerSubtitle: (map['centerSubtitle'] as String?) ??
            'Học Hôm Nay Tỏa Sáng Ngày Mai',
        defaultReminderDays: (map['defaultReminderDays'] as int?) ?? 5,
        bankCode: (map['bankCode'] as String?) ?? 'VCB',
        bankAccount: (map['bankAccount'] as String?) ?? '',
        bankOwner: (map['bankOwner'] as String?) ?? 'HUNG MUSIC ACADEMY',
        googleSyncUrl: (map['googleSyncUrl'] as String?) ?? '',
        googleSyncKey: (map['googleSyncKey'] as String?) ?? '',
        paymentPin: (map['paymentPin'] as String?) ?? '1234',
        parentPortalUrl: (map['parentPortalUrl'] as String?) ?? '',
        eventEnabled: (map['eventEnabled'] as bool?) ?? false,
        eventTitle: (map['eventTitle'] as String?) ?? '',
        eventDate: (map['eventDate'] as String?) ?? '',
        eventLocation: (map['eventLocation'] as String?) ?? '',
        eventImage: (map['eventImage'] as String?) ?? '',
        timetableImage: (map['timetableImage'] as String?) ?? '',
        timetableShift1Label: map.containsKey('timetableShift1Label') ? ((map['timetableShift1Label'] as String?) ?? '') : 'CA 1 • Thứ 2 – Thứ 7',
        timetableShift1Time: map.containsKey('timetableShift1Time') ? ((map['timetableShift1Time'] as String?) ?? '') : '15:00 – 16:30',
        timetableShift2Label: map.containsKey('timetableShift2Label') ? ((map['timetableShift2Label'] as String?) ?? '') : 'CA 2 • Thứ 2 – Thứ 7',
        timetableShift2Time: map.containsKey('timetableShift2Time') ? ((map['timetableShift2Time'] as String?) ?? '') : '17:00 – 18:30',
        timetableShift3Label: (map['timetableShift3Label'] as String?) ?? '',
        timetableShift3Time: (map['timetableShift3Time'] as String?) ?? '',
        timetableNote: map.containsKey('timetableNote') ? ((map['timetableNote'] as String?) ?? '') : 'Tuần học 2 buổi (học viên đăng ký theo ca phù hợp). Liên hệ đổi ca: 0964 927 464 (Thầy Hùng).',
        eventDetails: (map['eventDetails'] as String?) ?? '',
        eventSponsorNote: (map['eventSponsorNote'] as String?) ?? '',
        eventSponsorNoteEnabled: map['eventSponsorNoteEnabled'] != false,
        eventSponsorsEnabled: map['eventSponsorsEnabled'] != false,
        eventGalleryTitle: (map['eventGalleryTitle'] as String?) ?? 'Kho Ảnh & Video Sự Kiện',
        eventGalleryDriveUrl: (map['eventGalleryDriveUrl'] as String?) ?? '',
        portalTheme: (map['portalTheme'] as String?) ?? 'none',
        eventSponsors: map['eventSponsors'] is List
            ? (map['eventSponsors'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
            : const [],
      );
}

class StorageService {
  static const _studentsKey = 'hm_students_v4_secure';
  static const _studentsSafeBackupKey = 'hm_students_v4_safe_backup';
  static const _holidayLogsKey = 'hm_holiday_logs_v2';
  static const _paymentHistoryKey = 'hm_payment_history_v1';
  static const _syncVersionKey = 'hm_sync_version_v1';
  static const _settingsKey = 'hm_settings_v3';
  static const _settingsSafeBackupKey = 'hm_settings_v3_safe_backup';
  static const _pendingSyncKey = 'hm_pending_sync_v1';
  static const _parentRequestsKey = 'hm_parent_requests_v1';
  static const _recitalItemsKey = 'hm_recital_items_v1';
  static const _concertScoresKey = 'hung_music_concert_scores_v1';

  Future<AppSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_settingsKey);
      if (raw != null && raw.isNotEmpty) {
        return AppSettings.fromMap(json.decode(raw) as Map<String, dynamic>);
      }
      final bak = prefs.getString(_settingsSafeBackupKey);
      if (bak != null && bak.isNotEmpty) {
        return AppSettings.fromMap(json.decode(bak) as Map<String, dynamic>);
      }
      return const AppSettings();
    } catch (_) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final bak = prefs.getString(_settingsSafeBackupKey);
        if (bak != null && bak.isNotEmpty) {
          return AppSettings.fromMap(json.decode(bak) as Map<String, dynamic>);
        }
      } catch (_) {}
      return const AppSettings();
    }
  }

  Future<bool> saveSettings(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = json.encode(settings.toMap());
      final ok = await prefs.setString(_settingsKey, encoded);
      if (ok) {
        await prefs.setString(_settingsSafeBackupKey, encoded);
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<int> loadSyncVersion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_syncVersionKey) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> saveSyncVersion(int version) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_syncVersionKey, version);
    } catch (_) {}
  }

  Future<bool> loadPendingSync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_pendingSyncKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> savePendingSync(bool pending) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pendingSyncKey, pending);
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> loadParentRequests() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_parentRequestsKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = json.decode(raw) as List<dynamic>;
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveParentRequests(List<Map<String, dynamic>> reqs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_parentRequestsKey, json.encode(reqs));
    } catch (_) {}
  }

  Future<List<Student>> loadStudents() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in [_studentsKey, _studentsSafeBackupKey, 'hm_students_v3_nov2026']) {
      try {
        final raw = prefs.getString(key);
        if (raw != null && raw.isNotEmpty) {
          final List<dynamic> decoded = json.decode(raw);
          return decoded
              .map((e) => Student.fromMap(e as Map<String, dynamic>))
              .toList();
        }
      } catch (_) {}
    }
    return [];
  }

  Future<bool> saveStudents(List<Student> students) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = json.encode(students.map((s) => s.toMap()).toList());
      final ok = await prefs.setString(_studentsKey, encoded);
      if (ok) {
        await prefs.setString(_studentsSafeBackupKey, encoded);
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<List<HolidayLog>> loadHolidayLogs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_holidayLogsKey);
      if (raw == null || raw.isEmpty) return [];
      final List<dynamic> decoded = json.decode(raw);
      return decoded
          .map((e) => HolidayLog.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveHolidayLogs(List<HolidayLog> logs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(
        _holidayLogsKey,
        json.encode(logs.map((e) => e.toMap()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<List<PaymentTransaction>> loadPaymentHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_paymentHistoryKey);
      if (raw == null || raw.isEmpty) return [];
      final List<dynamic> decoded = json.decode(raw);
      return decoded
          .map((e) => PaymentTransaction.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> savePaymentHistory(List<PaymentTransaction> history) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(
        _paymentHistoryKey,
        json.encode(history.map((e) => e.toMap()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<List<RecitalItem>> loadRecitalItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_recitalItemsKey);
      if (raw == null || raw.isEmpty) return [];
      final List<dynamic> decoded = json.decode(raw);
      return decoded
          .map((e) => RecitalItem.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveRecitalItems(List<RecitalItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(
        _recitalItemsKey,
        json.encode(items.map((e) => e.toMap()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> loadConcertScores() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_concertScoresKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = json.decode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> saveConcertScores(Map<String, dynamic>? scores) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (scores == null) return await prefs.remove(_concertScoresKey);
      return await prefs.setString(_concertScoresKey, json.encode(scores));
    } catch (_) {
      return false;
    }
  }
}
