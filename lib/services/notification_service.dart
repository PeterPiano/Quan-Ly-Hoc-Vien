import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/student.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    try {
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const settings = InitializationSettings(android: androidInit);
      await _plugin.initialize(settings);

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      _initialized = true;
    } catch (_) {
      // Bỏ qua lỗi quyền thông báo trên thiết bị không hỗ trợ
    }
  }

  int _notifId(String courseId) => courseId.hashCode & 0x7FFFFFFF;

  Future<void> scheduleCourseReminder({
    required Student student,
    required CourseEnrollment course,
    required String centerName,
  }) async {
    if (!_initialized) return;
    try {
      final id = _notifId(course.id);
      await _plugin.cancel(id);

      if (course.status != CourseStatus.active) return;

      final reminderDay = CourseEnrollment.dateOnly(course.endDate)
          .subtract(Duration(days: course.reminderDaysBefore));
      final scheduledAt = tz.TZDateTime(
        tz.local,
        reminderDay.year,
        reminderDay.month,
        reminderDay.day,
        9,
        0,
      );

      if (scheduledAt.isBefore(tz.TZDateTime.now(tz.local))) return;

      final df = DateFormat('dd/MM/yyyy');
      final period =
          '${df.format(course.startDate)} - ${df.format(course.endDate)}';

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'tuition_reminders',
          'Lịch nhắc học phí & khóa tiếp theo',
          channelDescription:
              'Nhắc lịch đóng học phí và chuẩn bị khóa mới cho học viên',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

      await _plugin.zonedSchedule(
        id,
        '$centerName • Nhắc khóa học: ${student.fullName}',
        'Khóa ${course.courseName} ($period) sắp kết thúc. Chuẩn bị khóa tiếp theo!',
        scheduledAt,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // Không làm treo ứng dụng nếu Android chặn lịch thông báo
    }
  }

  Future<void> scheduleBirthdayReminders({
    required Student student,
    required String centerName,
  }) async {
    if (!_initialized || student.isDropped) return;
    try {
      final nowLocal = tz.TZDateTime.now(tz.local);
      final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
      final df = DateFormat('dd/MM/yyyy');

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'birthday_reminders',
          'Lịch nhắc sinh nhật học viên',
          channelDescription:
              'Nhắc trước 3 ngày và đúng ngày sinh nhật học viên để chuẩn bị quà bất ngờ',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

      final entries = <(int idx, String name, String birthDate)>[];
      if (student.isGroup && student.memberProfiles.isNotEmpty) {
        for (int i = 0; i < student.memberProfiles.length; i++) {
          final mp = student.memberProfiles[i];
          if (mp.birthDate.isNotEmpty) {
            entries.add((i, mp.name.isNotEmpty ? mp.name : student.fullName, mp.birthDate));
          }
        }
      } else if (student.birthDate.isNotEmpty) {
        entries.add((-1, student.fullName, student.birthDate));
      }

      for (final item in entries) {
        final parts = UpcomingBirthday.parseBirthParts(item.$3);
        final nextBday = UpcomingBirthday.computeNextBirthday(item.$3, today);
        if (parts == null || nextBday == null) continue;
        final turningAge = (parts.y > 1900 && nextBday.year > parts.y)
            ? (nextBday.year - parts.y)
            : 0;
        final ageLabel = turningAge > 0 ? ' (tròn $turningAge tuổi)' : '';

        // 1. Nhắc trước 3 ngày lúc 08:00 sáng để kịp chuẩn bị quà
        final preDay = nextBday.subtract(const Duration(days: 3));
        final preTime = tz.TZDateTime(
          tz.local,
          preDay.year,
          preDay.month,
          preDay.day,
          8,
          0,
        );
        if (preTime.isAfter(nowLocal)) {
          final preId = _notifId('bday_3d_${student.id}_${item.$1}');
          await _plugin.zonedSchedule(
            preId,
            '🎂 Sắp sinh nhật: ${item.$2} (còn 3 ngày)',
            '$centerName • Sinh nhật vào ${df.format(nextBday)}$ageLabel. Chuẩn bị quà bất ngờ cho em nhé!',
            preTime,
            details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        }

        // 2. Nhắc đúng ngày sinh nhật lúc 08:00 sáng
        final bdayTime = tz.TZDateTime(
          tz.local,
          nextBday.year,
          nextBday.month,
          nextBday.day,
          8,
          0,
        );
        if (bdayTime.isAfter(nowLocal)) {
          final dayId = _notifId('bday_0d_${student.id}_${item.$1}');
          await _plugin.zonedSchedule(
            dayId,
            '🎉 Hôm nay sinh nhật ${item.$2}!',
            '$centerName • Chúc mừng sinh nhật$ageLabel! Đừng quên tặng quà & gửi lời chúc Zalo nhé.',
            bdayTime,
            details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
      }
    } catch (_) {
      // Không làm treo ứng dụng nếu Android chặn lịch thông báo
    }
  }

  Future<void> syncAll(List<Student> students, String centerName) async {
    try {
      if (!_initialized) await init();
      if (!_initialized) return;
      await _plugin.cancelAll();
      for (final s in students) {
        await scheduleBirthdayReminders(
          student: s,
          centerName: centerName,
        );
        for (final c in s.courses) {
          await scheduleCourseReminder(
            student: s,
            course: c,
            centerName: centerName,
          );
        }
      }
    } catch (_) {}
  }
}
