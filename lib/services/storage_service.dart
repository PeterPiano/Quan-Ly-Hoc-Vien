import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/student.dart';

class AppSettings {
  final String centerName;
  final String centerSubtitle;
  final int defaultReminderDays;

  const AppSettings({
    this.centerName = 'Hùng Music Academy',
    this.centerSubtitle = 'Trung tâm Âm nhạc & Đào tạo Nhạc cụ',
    this.defaultReminderDays = 5,
  });

  AppSettings copyWith({
    String? centerName,
    String? centerSubtitle,
    int? defaultReminderDays,
  }) {
    return AppSettings(
      centerName: centerName ?? this.centerName,
      centerSubtitle: centerSubtitle ?? this.centerSubtitle,
      defaultReminderDays: defaultReminderDays ?? this.defaultReminderDays,
    );
  }
}

class StorageService {
  static const _studentsKey = 'hm_students_v3_nov2026';
  static const _holidayLogsKey = 'hm_holiday_logs_v2';
  static const _centerNameKey = 'hm_center_name';
  static const _centerSubtitleKey = 'hm_center_subtitle';
  static const _defaultReminderKey = 'hm_default_reminder_days';

  Future<AppSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return AppSettings(
        centerName: prefs.getString(_centerNameKey) ?? 'Hùng Music Academy',
        centerSubtitle: prefs.getString(_centerSubtitleKey) ??
            'Trung tâm Âm nhạc & Đào tạo Nhạc cụ',
        defaultReminderDays: prefs.getInt(_defaultReminderKey) ?? 5,
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_centerNameKey, settings.centerName);
      await prefs.setString(_centerSubtitleKey, settings.centerSubtitle);
      await prefs.setInt(_defaultReminderKey, settings.defaultReminderDays);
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
