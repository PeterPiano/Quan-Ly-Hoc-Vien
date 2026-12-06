import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/student.dart';
import 'storage_service.dart';

class GoogleSyncResult {
  final bool ok;
  final String message;
  final AppSettings? settings;
  final List<Student>? students;
  final List<HolidayLog>? holidayLogs;

  GoogleSyncResult({
    required this.ok,
    required this.message,
    this.settings,
    this.students,
    this.holidayLogs,
  });
}

class GoogleSyncService {
  /// Đẩy toàn bộ dữ liệu lên Google Sheets (Apps Script Web App)
  static Future<GoogleSyncResult> pushToGoogle({
    required AppSettings settings,
    required List<Student> students,
    required List<HolidayLog> holidayLogs,
  }) async {
    if (!settings.hasGoogleSync) {
      return GoogleSyncResult(ok: false, message: 'Chưa cấu hình URL đồng bộ Google.');
    }
    try {
      final uri = Uri.parse(settings.googleSyncUrl.trim());
      final payload = {
        'key': settings.googleSyncKey.trim(),
        'state': {
          'updatedAt': DateTime.now().toIso8601String(),
          'settings': settings.toMap(),
          'holidayLogs': holidayLogs.map((e) => e.toMap()).toList(),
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

      // Google Apps Script thường trả 302 redirect sau khi ghi thành công
      if (res.statusCode == 200 || res.statusCode == 302) {
        if (res.statusCode == 200) {
          final data = json.decode(res.body) as Map<String, dynamic>;
          if (data['ok'] == false) {
            return GoogleSyncResult(
              ok: false,
              message: (data['error'] as String?) ?? 'Lỗi đồng bộ Google.',
            );
          }
        }
        return GoogleSyncResult(
          ok: true,
          message: 'Đã đồng bộ lên Google Sheets thành công!',
        );
      }
      return GoogleSyncResult(
        ok: false,
        message: 'Lỗi kết nối Google (HTTP ${res.statusCode}).',
      );
    } catch (e) {
      return GoogleSyncResult(ok: false, message: 'Không thể kết nối Google: $e');
    }
  }

  /// Tải dữ liệu mới nhất từ Google Sheets về điện thoại
  static Future<GoogleSyncResult> pullFromGoogle({
    required AppSettings settings,
  }) async {
    if (!settings.hasGoogleSync) {
      return GoogleSyncResult(ok: false, message: 'Chưa cấu hình URL đồng bộ Google.');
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
          message: (decoded['error'] as String?) ?? 'Sai mã bảo mật hoặc lỗi script.',
        );
      }
      final state = decoded['state'] as Map<String, dynamic>?;
      if (state == null) {
        return GoogleSyncResult(
          ok: true,
          message: 'Google Sheets chưa có dữ liệu. Hãy bấm "Đẩy lên Google" trước.',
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

      return GoogleSyncResult(
        ok: true,
        message: 'Đã đồng bộ dữ liệu mới nhất từ Google!',
        settings: remoteSettings,
        students: remoteStudents,
        holidayLogs: remoteLogs,
      );
    } catch (e) {
      return GoogleSyncResult(ok: false, message: 'Lỗi tải từ Google: $e');
    }
  }
}
