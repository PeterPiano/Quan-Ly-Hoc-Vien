import 'dart:convert';
import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/student.dart';
import 'storage_service.dart';

class ReportBackupService {
  static Future<void> shareBackupToGoogleDrive({
    required AppSettings settings,
    required List<Student> students,
    required List<HolidayLog> holidayLogs,
  }) async {
    final payload = {
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': settings.toMap(),
      'holidayLogs': holidayLogs.map((e) => e.toMap()).toList(),
      'students': students.map((e) => e.toMap()).toList(),
    };
    final dir = await getTemporaryDirectory();
    final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final file = File('${dir.path}/backup_hung_music_$dateStr.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Sao lưu dữ liệu ${settings.centerName} ($dateStr)',
      text: 'Chọn "Lưu vào Google Drive" để sao lưu an toàn dữ liệu lớp nhạc.',
    );
  }

  static Future<(AppSettings?, List<Student>?, List<HolidayLog>?)>
      restoreBackupFromDriveOrDevice() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (res == null || res.files.isEmpty) return (null, null, null);
    final f = res.files.first;
    final raw = f.bytes != null
        ? utf8.decode(f.bytes!, allowMalformed: true)
        : (f.path != null ? await File(f.path!).readAsString() : '');
    if (raw.isEmpty) return (null, null, null);

    final decoded = json.decode(raw) as Map<String, dynamic>;
    final settings = decoded['settings'] != null
        ? AppSettings.fromMap(decoded['settings'] as Map<String, dynamic>)
        : null;
    final students = decoded['students'] != null
        ? (decoded['students'] as List<dynamic>)
            .map((e) => Student.fromMap(e as Map<String, dynamic>))
            .toList()
        : null;
    final logs = decoded['holidayLogs'] != null
        ? (decoded['holidayLogs'] as List<dynamic>)
            .map((e) => HolidayLog.fromMap(e as Map<String, dynamic>))
            .toList()
        : <HolidayLog>[];
    return (settings, students, logs);
  }

  static Future<void> exportRevenueExcel({
    required AppSettings settings,
    required List<Student> students,
  }) async {
    final excel = Excel.createExcel();
    final sheet = excel['BaoCaoHocPhi'];
    excel.delete('Sheet1');

    sheet.appendRow([
      TextCellValue('Họ và tên'),
      TextCellValue('Nhóm gia đình'),
      TextCellValue('Số HV'),
      TextCellValue('Khóa học'),
      TextCellValue('Thời gian'),
      TextCellValue('Học phí (VNĐ)'),
      TextCellValue('Tình trạng'),
      TextCellValue('Nợ buổi bù'),
      TextCellValue('Tiến độ học'),
    ]);

    final df = DateFormat('dd/MM/yyyy');
    for (final s in students) {
      for (final c in s.courses) {
        sheet.appendRow([
          TextCellValue(s.fullName),
          TextCellValue(s.isGroup ? s.groupName : 'Cá nhân'),
          IntCellValue(s.headcount),
          TextCellValue(c.courseName),
          TextCellValue('${df.format(c.startDate)} - ${df.format(c.endDate)}'),
          DoubleCellValue(c.finalFee),
          TextCellValue(c.isExempt ? 'Miễn học phí' : (c.isPaid ? 'Đã nộp' : 'Chưa nộp')),
          IntCellValue(s.owedMakeupCount),
          TextCellValue(s.progressNote),
        ]);
      }
    }

    final bytes = excel.encode();
    if (bytes == null) return;
    final dir = await getTemporaryDirectory();
    final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final file = File('${dir.path}/BaoCao_HocPhi_$dateStr.xlsx');
    await file.writeAsBytes(bytes, flush: true);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Báo cáo doanh thu ${settings.centerName} ($dateStr)',
    );
  }
}
