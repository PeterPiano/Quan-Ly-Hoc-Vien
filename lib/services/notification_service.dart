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

  Future<void> syncAll(List<Student> students, String centerName) async {
    try {
      if (!_initialized) await init();
      if (!_initialized) return;
      await _plugin.cancelAll();
      for (final s in students) {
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
