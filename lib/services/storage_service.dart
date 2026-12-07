import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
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

  const AppSettings({
    this.centerName = 'Hùng Music Academy',
    this.centerSubtitle = 'Trung tâm Âm nhạc & Đào tạo Nhạc cụ',
    this.defaultReminderDays = 5,
    this.bankCode = 'VCB',
    this.bankAccount = '0501000016482',
    this.bankOwner = 'HUNG MUSIC ACADEMY',
    this.googleSyncUrl = 'https://script.google.com/macros/s/AKfycbytMFU6PTbRZNzVjyFJCf39U4yNReZaYuv7UNL-bsZ_NCaWWgT7F4-hyPOoF1FQc_XP/exec',
    this.googleSyncKey = 'hungmusic2026',
    this.paymentPin = '1234',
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
    );
  }

  Map<String, dynamic> toMap() => {
        'centerName': centerName,
        'centerSubtitle': centerSubtitle,
        'defaultReminderDays': defaultReminderDays,
        'bankCode': bankCode,
        'bankAccount': bankAccount,
        'bankOwner': bankOwner,
        'googleSyncUrl': googleSyncUrl,
        'googleSyncKey': googleSyncKey,
        'paymentPin': paymentPin,
      };

  factory AppSettings.fromMap(Map<String, dynamic> map) => AppSettings(
        centerName: (map['centerName'] as String?) ?? 'Hùng Music Academy',
        centerSubtitle: (map['centerSubtitle'] as String?) ??
            'Trung tâm Âm nhạc & Đào tạo Nhạc cụ',
        defaultReminderDays: (map['defaultReminderDays'] as int?) ?? 5,
        bankCode: (map['bankCode'] as String?) ?? 'VCB',
        bankAccount: (map['bankAccount'] as String?) ?? '0501000016482',
        bankOwner: (map['bankOwner'] as String?) ?? 'HUNG MUSIC ACADEMY',
        googleSyncUrl: (map['googleSyncUrl'] as String?) ?? 'https://script.google.com/macros/s/AKfycbytMFU6PTbRZNzVjyFJCf39U4yNReZaYuv7UNL-bsZ_NCaWWgT7F4-hyPOoF1FQc_XP/exec',
        googleSyncKey: (map['googleSyncKey'] as String?) ?? 'hungmusic2026',
        paymentPin: (map['paymentPin'] as String?) ?? '1234',
      );
}

class StorageService {
  static const _studentsKey = 'hm_students_v3_nov2026';
  static const _holidayLogsKey = 'hm_holiday_logs_v2';
  static const _settingsKey = 'hm_settings_v2';

  Future<AppSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_settingsKey);
      if (raw != null && raw.isNotEmpty) {
        return AppSettings.fromMap(json.decode(raw) as Map<String, dynamic>);
      }
      return AppSettings(
        centerName: prefs.getString('hm_center_name') ?? 'Hùng Music Academy',
        centerSubtitle: prefs.getString('hm_center_subtitle') ??
            'Trung tâm Âm nhạc & Đào tạo Nhạc cụ',
        defaultReminderDays: prefs.getInt('hm_default_reminder_days') ?? 5,
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_settingsKey, json.encode(settings.toMap()));
    } catch (_) {}
  }

  Future<List<Student>> loadStudents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_studentsKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> decoded = json.decode(raw);
        return decoded
            .map((e) => Student.fromMap(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    try {
      final assetRaw =
          await rootBundle.loadString('assets/initial_students.json');
      final List<dynamic> decoded = json.decode(assetRaw);
      return decoded
          .map((e) => Student.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveStudents(List<Student> students) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _studentsKey,
        json.encode(students.map((s) => s.toMap()).toList()),
      );
    } catch (_) {}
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

  Future<void> saveHolidayLogs(List<HolidayLog> logs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _holidayLogsKey,
        json.encode(logs.map((e) => e.toMap()).toList()),
      );
    } catch (_) {}
  }
}
