import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:xml/xml.dart';
import '../models/student.dart';

class ImportService {
  static Future<List<Student>> pickAndImportFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'csv', 'xlsx', 'docx'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return [];

    final file = result.files.first;
    final ext = (file.extension ?? '').toLowerCase();
    Uint8List? bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes == null) return [];

    if (ext == 'docx') return _parseDocx(bytes);
    if (ext == 'xlsx') return _parseExcel(bytes);
    return _parseText(utf8.decode(bytes, allowMalformed: true));
  }

  static double _parseFee(String raw) {
    final s = raw
        .trim()
        .toLowerCase()
        .replaceAll('vnđ', '')
        .replaceAll('vnd', '')
        .replaceAll('₫', '')
        .trim();
    if (s.isEmpty) return 900000;
    if (s.endsWith('k')) {
      final numStr = s.substring(0, s.length - 1).replaceAll(RegExp(r'[^0-9]'), '');
      final val = double.tryParse(numStr) ?? 0;
      return val >= 100000 ? val : val * 1000;
    }
    final numStr = s.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(numStr) ?? 900000;
  }

  static (DateTime, DateTime, bool) _parseDateRange(String raw) {
    final today = Student.dateOnly(DateTime.now());
    final trimmed = raw.trim();
    final isPaid = RegExp(r'[xX]$').hasMatch(trimmed);
    final clean = trimmed.replaceAll(RegExp(r'\s*[xX]$'), '').trim();
    final parts = clean.split(RegExp(r'\s*[–-]\s*'));
    if (parts.length == 2) {
      try {
        final left = parts[0].replaceAll(RegExp(r'/$'), '').split('/').where((e) => e.isNotEmpty).map(int.parse).toList();
        final right = parts[1].replaceAll(RegExp(r'/$'), '').split('/').where((e) => e.isNotEmpty).map(int.parse).toList();
        if (right.length >= 3 && left.length >= 2) {
          final end = DateTime(right[2], right[1], right[0]);
          final startY = left.length >= 3 ? left[2] : (left[1] > right[1] ? right[2] - 1 : right[2]);
          final start = DateTime(startY, left[1], left[0]);
          return (start, end, isPaid);
        }
      } catch (_) {}
    }
    return (today, today.add(const Duration(days: 90)), isPaid);
  }

  static Student _buildStudentFromRow({
    required List<String> memberNames,
    required String courseTitle,
    required List<String> dateLines,
    required String feeRaw,
    required String notes,
  }) {
    final nowMs = DateTime.now().microsecondsSinceEpoch;
    final members = memberNames
        .expand((n) => n.split(RegExp(r'[–•,]+')))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final isGroup = members.length > 1;
    final fee = _parseFee(feeRaw);
    final today = Student.dateOnly(DateTime.now());

    final lines = dateLines.where((e) => e.trim().isNotEmpty).toList();
    final courses = <CourseEnrollment>[];
    if (lines.isEmpty) {
      courses.add(
        CourseEnrollment(
          id: 'c_${nowMs}_1',
          courseName: courseTitle.isEmpty ? 'Piano' : courseTitle,
          tuitionFee: fee,
          startDate: today,
          endDate: today.add(const Duration(days: 90)),
          isPaid: false,
        ),
      );
    } else {
      for (var i = 0; i < lines.length; i++) {
        final (sDate, eDate, paid) = _parseDateRange(lines[i]);
        final hasNext = i < lines.length - 1;
        CourseStatus status = CourseStatus.active;
        if (hasNext && eDate.isBefore(today)) {
          status = CourseStatus.completed;
        } else if (sDate.isAfter(today)) {
          status = CourseStatus.upcoming;
        }
        courses.add(
          CourseEnrollment(
            id: 'c_${nowMs}_${i + 1}',
            courseName: lines.length > 1
                ? '${courseTitle.isEmpty ? "Khóa học" : courseTitle} – Khóa ${i + 1}'
                : (courseTitle.isEmpty ? 'Khóa học' : courseTitle),
            tuitionFee: fee,
            startDate: sDate,
            endDate: eDate,
            status: status,
            isPaid: paid,
          ),
        );
      }
    }

    return Student(
      id: 'hv_$nowMs',
      fullName: members.join(' • '),
      isGroup: isGroup,
      groupName: isGroup ? 'Nhóm gia đình (${members.length} HV)' : '',
      members: members,
      notes: notes,
      courses: courses.reversed.toList(),
    );
  }

  static List<Student> _parseDocx(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final docFile = archive.files.firstWhere(
      (f) => f.name == 'word/document.xml',
      orElse: () => ArchiveFile('', 0, []),
    );
    if (docFile.size == 0) return [];
    final xmlStr = utf8.decode(docFile.content as List<int>, allowMalformed: true);
    final doc = XmlDocument.parse(xmlStr);
    final rows = doc.findAllElements('tr').toList();
    if (rows.length <= 1) return [];

    final students = <Student>[];
    for (var i = 1; i < rows.length; i++) {
      final cells = rows[i].findElements('tc').toList();
      if (cells.length < 3) continue;
      List<String> cellLines(XmlElement tc) {
        return tc
            .findAllElements('p')
            .map((p) => p.findAllElements('t').map((t) => t.innerText).join().trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }

      final names = cellLines(cells[1]);
      if (names.isEmpty) continue;
      final courseTitle = cellLines(cells[2]).join(' ');
      final dateLines = cells.length > 3 ? cellLines(cells[3]) : <String>[];
      final feeRaw = cells.length > 4 ? cellLines(cells[4]).join(' ') : '900000';
      final notes = cells.length > 5 ? cellLines(cells[5]).join(' ') : '';

      students.add(_buildStudentFromRow(
        memberNames: names,
        courseTitle: courseTitle,
        dateLines: dateLines,
        feeRaw: feeRaw,
        notes: notes,
      ));
    }
    return students;
  }

  static List<Student> _parseExcel(Uint8List bytes) {
    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) return [];
    final sheet = excel.tables.values.first;
    final students = <Student>[];

    for (var i = 1; i < sheet.rows.length; i++) {
      final row = sheet.rows[i];
      String cellVal(int idx) =>
          (idx < row.length && row[idx]?.value != null)
              ? row[idx]!.value.toString().trim()
              : '';
      // Support both [STT, Name, Course, Date, Fee, Note] and [Name, Course, Fee, Date]
      final col0 = cellVal(0);
      final hasStt = RegExp(r'^[0-9\-\s]+$').hasMatch(col0);
      final nameStr = hasStt ? cellVal(1) : col0;
      if (nameStr.isEmpty) continue;
      final courseTitle = hasStt ? cellVal(2) : cellVal(1);
      final dateRaw = hasStt ? cellVal(3) : cellVal(3);
      final feeRaw = hasStt ? cellVal(4) : cellVal(2);
      final notes = hasStt ? cellVal(5) : cellVal(4);

      students.add(_buildStudentFromRow(
        memberNames: nameStr.split('\n'),
        courseTitle: courseTitle,
        dateLines: dateRaw.split('\n'),
        feeRaw: feeRaw,
        notes: notes,
      ));
    }
    return students;
  }

  static List<Student> _parseText(String content) {
    final lines = content.split(RegExp(r'\r?\n'));
    final students = <Student>[];
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.toLowerCase().startsWith('stt')) continue;
      final parts = trimmed.contains('|')
          ? trimmed.split('|')
          : trimmed.contains('\t')
              ? trimmed.split('\t')
              : trimmed.split(',');
      final nameStr = parts[0].trim();
      if (nameStr.isEmpty) continue;
      final courseTitle = parts.length > 1 ? parts[1].trim() : 'Piano';
      final feeRaw = parts.length > 2 ? parts[2].trim() : '900000';
      final dateRaw = parts.length > 3 ? parts[3].trim() : '';
      final notes = parts.length > 4 ? parts[4].trim() : '';

      students.add(_buildStudentFromRow(
        memberNames: [nameStr],
        courseTitle: courseTitle,
        dateLines: dateRaw.isEmpty ? [] : [dateRaw],
        feeRaw: feeRaw,
        notes: notes,
      ));
    }
    return students;
  }
}
