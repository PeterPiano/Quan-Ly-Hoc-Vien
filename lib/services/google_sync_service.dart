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
  final List<RecitalItem>? recitalItems;
  final Map<String, dynamic>? concertScores;
  final Map<String, dynamic>? parentLoginStats;
  final List<Map<String, dynamic>>? parentLoginLogs;
  final List<Map<String, dynamic>>? parentRequests;
  final bool locked;

  GoogleSyncResult({
    required this.ok,
    this.conflict = false,
    required this.message,
    this.syncVersion = 0,
    this.settings,
    this.students,
    this.holidayLogs,
    this.paymentHistory,
    this.recitalItems,
    this.concertScores,
    this.parentLoginStats,
    this.parentLoginLogs,
    this.parentRequests,
    this.locked = false,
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

  /// Gửi POST lên Google Apps Script và tự động theo dõi chuyển hướng 302 để đọc JSON phản hồi thực tế
  static Future<http.Response> _postFollowRedirect(
    Uri uri,
    String body, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final res = await http
        .post(
          uri,
          headers: {'Content-Type': 'text/plain; charset=utf-8'},
          body: body,
        )
        .timeout(timeout);
    if (res.statusCode == 302 || res.statusCode == 301 || res.statusCode == 303) {
      final loc = res.headers['location'];
      if (loc != null && loc.isNotEmpty) {
        return await http.get(Uri.parse(loc)).timeout(timeout);
      }
    }
    return res;
  }

  /// Đẩy dữ liệu lên Google có kiểm tra chống ghi đè (baseVersion)
  static Future<GoogleSyncResult> pushToGoogle({
    required AppSettings settings,
    required List<Student> students,
    required List<HolidayLog> holidayLogs,
    required List<PaymentTransaction> paymentHistory,
    List<RecitalItem> recitalItems = const [],
    Map<String, dynamic>? concertScores,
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
          'recitalItems': recitalItems.map((e) => e.toMap()).toList(),
          if (concertScores != null) 'concertScores': concertScores,
          'students': students.map((e) => e.toMap()).toList(),
        },
      };
      final res = await _postFollowRedirect(
        uri,
        json.encode(payload),
        timeout: const Duration(seconds: 20),
      );

      if (res.statusCode == 200) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        if (data['locked'] == true) {
          await Future.delayed(const Duration(milliseconds: 2200));
          final retryRes = await _postFollowRedirect(
            uri,
            json.encode(payload),
            timeout: const Duration(seconds: 20),
          );
          if (retryRes.statusCode == 200) {
            final rd = json.decode(retryRes.body) as Map<String, dynamic>;
            if (rd['ok'] == true) {
              return GoogleSyncResult(
                ok: true,
                syncVersion: (rd['syncVersion'] as int?) ?? (baseVersion + 1),
                message: 'Đã đồng bộ lên Google Sheets!',
                parentRequests: rd['parentRequests'] is List
                    ? (rd['parentRequests'] as List)
                        .map((e) => Map<String, dynamic>.from(e as Map))
                        .toList()
                    : null,
              );
            }
          }
          return GoogleSyncResult(
            ok: false,
            locked: true,
            message: (data['error'] as String?) ?? 'Thiết bị khác đang đồng bộ, hãy thử lại sau.',
          );
        }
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
          parentRequests: data['parentRequests'] is List
              ? (data['parentRequests'] as List)
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .toList()
              : null,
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
      final remoteRecital = state['recitalItems'] != null
          ? (state['recitalItems'] as List<dynamic>)
              .map((e) => RecitalItem.fromMap(e as Map<String, dynamic>))
              .toList()
          : <RecitalItem>[];

      return GoogleSyncResult(
        ok: true,
        syncVersion: remoteVersion,
        message: 'Đã đồng bộ dữ liệu mới nhất từ Google (v$remoteVersion)!',
        settings: remoteSettings,
        students: remoteStudents,
        holidayLogs: remoteLogs,
        paymentHistory: remoteHistory,
        recitalItems: remoteRecital,
        concertScores: state['concertScores'] is Map ? Map<String, dynamic>.from(state['concertScores'] as Map) : null,
        parentLoginStats: decoded['parentLoginStats'] is Map
            ? Map<String, dynamic>.from(decoded['parentLoginStats'] as Map)
            : null,
        parentLoginLogs: decoded['parentLoginLogs'] is List
            ? (decoded['parentLoginLogs'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
            : null,
        parentRequests: decoded['parentRequests'] is List
            ? (decoded['parentRequests'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
            : null,
      );
    } catch (e) {
      return GoogleSyncResult(ok: false, message: 'Lỗi tải từ Google.');
    }
  }

  /// Tạo bản sao lưu đầy đủ lên Google Drive (giữ 30 ngày)
  static Future<GoogleSyncResult> triggerDriveBackup(AppSettings settings) async {
    if (!settings.hasGoogleSync) {
      return GoogleSyncResult(ok: false, message: 'Chưa cấu hình URL đồng bộ.');
    }
    try {
      final baseUrl = settings.googleSyncUrl.trim();
      final sep = baseUrl.contains('?') ? '&' : '?';
      final uri = Uri.parse(
        '$baseUrl${sep}action=backup_drive&key=${Uri.encodeComponent(settings.googleSyncKey.trim())}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) {
        return GoogleSyncResult(ok: false, message: 'Lỗi HTTP ${res.statusCode}');
      }
      final data = json.decode(res.body) as Map<String, dynamic>;
      if (data['ok'] == true) {
        return GoogleSyncResult(
          ok: true,
          message: '☁️ Đã sao lưu đầy đủ lên Drive/${data['folder']}/${data['fileName']}',
        );
      }
      return GoogleSyncResult(
        ok: false,
        message: (data['error'] as String?) ?? 'Hãy cập nhật Apps Script v6.0 & cấp quyền Drive.',
      );
    } catch (_) {
      return GoogleSyncResult(ok: false, message: 'Không thể kết nối Google Drive.');
    }
  }

  /// Giáo viên xác nhận yêu cầu xin nghỉ / đổi lịch / phản hồi của phụ huynh
  static Future<GoogleSyncResult> updateParentRequestStatus({
    required AppSettings settings,
    required String requestId,
    String status = 'approved',
  }) async {
    if (!settings.hasGoogleSync) {
      return GoogleSyncResult(ok: false, message: 'Chưa cấu hình URL đồng bộ.');
    }
    try {
      final uri = Uri.parse(settings.googleSyncUrl.trim());
      final res = await _postFollowRedirect(
        uri,
        json.encode({
          'action': 'update_request_status',
          'key': settings.googleSyncKey.trim(),
          'requestId': requestId,
          'status': status,
        }),
        timeout: const Duration(seconds: 15),
      );
      if (res.statusCode == 200) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        if (data['ok'] == true) {
          return GoogleSyncResult(
            ok: true,
            message: '✅ Đã xác nhận yêu cầu của phụ huynh!',
            parentRequests: data['parentRequests'] is List
                ? (data['parentRequests'] as List)
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList()
                : null,
          );
        }
        return GoogleSyncResult(
          ok: false,
          message: (data['error'] as String?) ?? 'Không thể cập nhật yêu cầu.',
        );
      }
      return GoogleSyncResult(ok: false, message: 'Lỗi HTTP ${res.statusCode}');
    } catch (_) {
      return GoogleSyncResult(ok: false, message: 'Lỗi mạng khi xác nhận yêu cầu.');
    }
  }

  static Future<Map<String, dynamic>?> fetchConcertVotesAdmin(AppSettings settings) async {
    if (!settings.hasGoogleSync) return null;
    try {
      final baseUrl = settings.googleSyncUrl.trim();
      final sep = baseUrl.contains('?') ? '&' : '?';
      final uri = Uri.parse(
        '$baseUrl${sep}action=concert_votes_admin&key=${Uri.encodeComponent(settings.googleSyncKey.trim())}&_t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final decoded = json.decode(res.body) as Map<String, dynamic>;
        if (decoded['ok'] == true && decoded['votes'] is Map) {
          final v = Map<String, dynamic>.from(decoded['votes'] as Map);
          if (decoded['ratings'] is Map) {
            v['_ratings'] = Map<String, dynamic>.from(decoded['ratings'] as Map);
          }
          return v;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> resetConcertVotesAdmin(AppSettings settings) async {
    if (!settings.hasGoogleSync) return null;
    try {
      final uri = Uri.parse(settings.googleSyncUrl.trim());
      final res = await _postFollowRedirect(
        uri,
        json.encode({
          'action': 'reset_concert_votes',
          'key': settings.googleSyncKey.trim(),
        }),
        timeout: const Duration(seconds: 15),
      );
      if (res.statusCode == 200) {
        final decoded = json.decode(res.body) as Map<String, dynamic>;
        if (decoded['ok'] == true && decoded['votes'] is Map) {
          return Map<String, dynamic>.from(decoded['votes'] as Map);
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> resetConcertRatingsAdmin(AppSettings settings) async {
    if (!settings.hasGoogleSync) return null;
    try {
      final uri = Uri.parse(settings.googleSyncUrl.trim());
      final res = await _postFollowRedirect(
        uri,
        json.encode({
          'action': 'reset_concert_ratings',
          'key': settings.googleSyncKey.trim(),
        }),
        timeout: const Duration(seconds: 15),
      );
      if (res.statusCode == 200) {
        final decoded = json.decode(res.body) as Map<String, dynamic>;
        if (decoded['ok'] == true && decoded['ratings'] is Map) {
          return Map<String, dynamic>.from(decoded['ratings'] as Map);
        }
      }
    } catch (_) {}
    return null;
  }
}
