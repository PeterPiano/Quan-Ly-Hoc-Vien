import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/student.dart';
import 'storage_service.dart';

class GoogleSyncResult {
  final bool ok;
  final bool conflict;
  final String message;
  final int syncVersion;
  final AppSettings? settings;
  final List<Student>? students;
  final List<HolidayLog>? holidayLogs;
  final List<PaymentTransaction>? paymentHistory;
  final Map<String, dynamic>? parentLoginStats;
  final List<Map<String, dynamic>>? parentLoginLogs;

  GoogleSyncResult({
    required this.ok,
    this.conflict = false,
    required this.message,
    this.syncVersion = 0,
    this.settings,
    this.students,
    this.holidayLogs,
    this.paymentHistory,
    this.parentLoginStats,
    this.parentLoginLogs,
  });
}

class GoogleSyncService {
  /// Kiểm tra kết nối thực tế tới Google Apps Script
  static Future<GoogleSyncResult> pingGoogle(AppSettings settings) async {
    if (!settings.hasGoogleSync) {
      return GoogleSyncResult(ok: false, message: 'Chưa cấu hình URL đồng bộ.');
    }
    try {
      final baseUrl = settings.googleSyncUrl.trim();
      final sep = baseUrl.contains('?') ? '&' : '?';
      final uri = Uri.parse(
        '$baseUrl${sep}action=ping&key=${Uri.encodeComponent(settings.googleSyncKey.trim())}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        return GoogleSyncResult(ok: false, message: 'Lỗi HTTP ${res.statusCode}');
      }
      final data = json.decode(res.body) as Map<String, dynamic>;
      if (data['ok'] == true) {
        return GoogleSyncResult(
          ok: true,
          syncVersion: (data['syncVersion'] as int?) ?? 0,
          message: 'Kết nối Google Sheets thành công!',
        );
      }
      return GoogleSyncResult(
        ok: false,
        message: (data['error'] as String?) ?? 'Sai mã bảo mật.',
      );
    } catch (e) {
      return GoogleSyncResult(ok: false, message: 'Mất kết nối Google.');
    }
  }

  /// Đẩy dữ liệu lên Google có kiểm tra chống ghi đè (baseVersion)
  static Future<GoogleSyncResult> pushToGoogle({
    required AppSettings settings,
    required List<Student> students,
    required List<HolidayLog> holidayLogs,
    required List<PaymentTransaction> paymentHistory,
    required int baseVersion,
    bool force = false,
  }) async {
    if (!settings.hasGoogleSync) {
      return GoogleSyncResult(ok: false, message: 'Chưa cấu hình URL đồng bộ.');
    }
    try {
      final uri = Uri.parse(settings.googleSyncUrl.trim());
      final payload = {
        'key': settings.googleSyncKey.trim(),
        'baseVersion': baseVersion,
        'force': force,
        'state': {
          'updatedAt': DateTime.now().toIso8601String(),
          'settings': settings.toMap(includeSecret: false),
          'holidayLogs': holidayLogs.map((e) => e.toMap()).toList(),
          'paymentHistory': paymentHistory.map((e) => e.toMap()).toList(),
          'students': students.map((e) => e.toMap()).toList(),
        },
      };
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'text/plain; charset=utf-8'},
            body: json.encode(payload),
          )
          .timeout(const Duration(seconds: 20));

      if (res.statusCode == 200) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        if (data['conflict'] == true) {
          return GoogleSyncResult(
            ok: false,
            conflict: true,
            syncVersion: (data['remoteVersion'] as int?) ?? baseVersion,
            message: (data['error'] as String?) ??
                'Phát hiện dữ liệu mới hơn trên Google!',
          );
        }
        if (data['ok'] == false) {
          return GoogleSyncResult(
            ok: false,
            message: (data['error'] as String?) ?? 'Lỗi đồng bộ Google.',
          );
        }
        return GoogleSyncResult(
          ok: true,
          syncVersion: (data['syncVersion'] as int?) ?? (baseVersion + 1),
          message: 'Đã đồng bộ lên Google Sheets!',
        );
      }
      if (res.statusCode == 302) {
        return GoogleSyncResult(
          ok: true,
          syncVersion: baseVersion + 1,
          message: 'Đã gửi dữ liệu lên Google Sheets!',
        );
      }
      return GoogleSyncResult(
        ok: false,
        message: 'Lỗi kết nối Google (HTTP ${res.statusCode}).',
      );
    } catch (e) {
      return GoogleSyncResult(ok: false, message: 'Không thể kết nối Google.');
    }
  }

  /// Tải dữ liệu mới nhất từ Google Sheets
  static Future<GoogleSyncResult> pullFromGoogle({
    required AppSettings settings,
  }) async {
    if (!settings.hasGoogleSync) {
      return GoogleSyncResult(ok: false, message: 'Chưa cấu hình URL đồng bộ.');
    }
    try {
      final baseUrl = settings.googleSyncUrl.trim();
      final sep = baseUrl.contains('?') ? '&' : '?';
      final uri = Uri.parse(
        '$baseUrl${sep}key=${Uri.encodeComponent(settings.googleSyncKey.trim())}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        return GoogleSyncResult(
          ok: false,
          message: 'Lỗi tải từ Google (HTTP ${res.statusCode}).',
        );
      }
      final decoded = json.decode(res.body) as Map<String, dynamic>;
      if (decoded['ok'] != true) {
        return GoogleSyncResult(
          ok: false,
          message: (decoded['error'] as String?) ?? 'Sai mã bảo mật.',
        );
      }
      final state = decoded['state'] as Map<String, dynamic>?;
      final remoteVersion = (decoded['syncVersion'] as int?) ?? 0;
      if (state == null) {
        return GoogleSyncResult(
          ok: true,
          syncVersion: remoteVersion,
          message: 'Google Sheets chưa có dữ liệu.',
        );
      }
      final remoteSettings = state['settings'] != null
          ? AppSettings.fromMap(state['settings'] as Map<String, dynamic>).copyWith(
              googleSyncUrl: settings.googleSyncUrl,
              googleSyncKey: settings.googleSyncKey,
            )
          : settings;
      final remoteStudents = state['students'] != null
          ? (state['students'] as List<dynamic>)
              .map((e) => Student.fromMap(e as Map<String, dynamic>))
              .toList()
          : <Student>[];
      final remoteLogs = state['holidayLogs'] != null
          ? (state['holidayLogs'] as List<dynamic>)
              .map((e) => HolidayLog.fromMap(e as Map<String, dynamic>))
              .toList()
          : <HolidayLog>[];
      final remoteHistory = state['paymentHistory'] != null
          ? (state['paymentHistory'] as List<dynamic>)
              .map((e) => PaymentTransaction.fromMap(e as Map<String, dynamic>))
              .toList()
          : <PaymentTransaction>[];

      return GoogleSyncResult(
        ok: true,
        syncVersion: remoteVersion,
        message: 'Đã đồng bộ dữ liệu mới nhất từ Google (v$remoteVersion)!',
        settings: remoteSettings,
        students: remoteStudents,
        holidayLogs: remoteLogs,
        paymentHistory: remoteHistory,
        parentLoginStats: decoded['parentLoginStats'] is Map
            ? Map<String, dynamic>.from(decoded['parentLoginStats'] as Map)
            : null,
        parentLoginLogs: decoded['parentLoginLogs'] is List
            ? (decoded['parentLoginLogs'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
            : null,
      );
    } catch (e) {
      return GoogleSyncResult(ok: false, message: 'Lỗi tải từ Google.');
    }
  }
}
