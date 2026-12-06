import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/student.dart';

Future<CourseEnrollment?> showPreserveDialog(
  BuildContext context,
  Student student,
  CourseEnrollment course,
) async {
  DateTime pauseDate = Student.dateOnly(DateTime.now());
  final reasonCtrl = TextEditingController();
  final df = DateFormat('dd/MM/yyyy');

  return showDialog<CourseEnrollment>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final daysLeft = Student.dateOnly(course.endDate)
            .difference(Student.dateOnly(pauseDate))
            .inDays;
        final safeDays = daysLeft > 0 ? daysLeft : 0;

        return AlertDialog(
          title: const Text('Bảo lưu khóa học'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${student.fullName} • ${course.courseName}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ngày bắt đầu bảo lưu'),
                  subtitle: Text(df.format(pauseDate)),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: pauseDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      setState(() => pauseDate = Student.dateOnly(picked));
                    }
                  },
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Thời gian sẽ được bảo lưu:',
                        style: TextStyle(fontSize: 12, color: Colors.indigo),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$safeDays ngày còn lại',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                      Text(
                        'Hạn cũ: ${df.format(course.startDate)} - ${df.format(course.endDate)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Lý do nghỉ dài hạn (tùy chọn)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                ctx,
                course.pauseCourse(pauseDate, reason: reasonCtrl.text.trim()),
              ),
              child: const Text('Xác nhận bảo lưu'),
            ),
          ],
        );
      },
    ),
  );
}

Future<CourseEnrollment?> showResumeDialog(
  BuildContext context,
  Student student,
  CourseEnrollment course,
) async {
  DateTime resumeDate = Student.dateOnly(DateTime.now());
  final df = DateFormat('dd/MM/yyyy');

  return showDialog<CourseEnrollment>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final newEndDate = resumeDate.add(Duration(days: course.preservedDays));

        return AlertDialog(
          title: const Text('Kích hoạt học lại'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${student.fullName} • ${course.courseName}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ngày học viên quay lại'),
                subtitle: Text(df.format(resumeDate)),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: resumeDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setState(() => resumeDate = Student.dateOnly(picked));
                  }
                },
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Thời gian còn lại: ${course.preservedDays} ngày',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hạn đóng học phí mới: ${df.format(resumeDate)} - ${df.format(newEndDate)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, course.resumeCourse(resumeDate)),
              child: const Text('Xác nhận học lại'),
            ),
          ],
        );
      },
    ),
  );
}

class HolidayBonusResult {
  final String name;
  final int days;
  final Set<String>? selectedCourseIds;

  HolidayBonusResult({
    required this.name,
    required this.days,
    this.selectedCourseIds,
  });
}

Future<HolidayBonusResult?> showHolidayBonusDialog(
  BuildContext context,
  List<Student> students,
) async {
  final nameCtrl = TextEditingController(text: 'Nghỉ Tết Nguyên Đán');
  final daysCtrl = TextEditingController(text: '14');
  bool applyAll = true;

  final activePairs = <(Student, CourseEnrollment)>[];
  for (final s in students) {
    for (final c in s.courses) {
      if (c.status == CourseStatus.active) {
        activePairs.add((s, c));
      }
    }
  }
  final selectedIds = activePairs.map((e) => e.$2.id).toSet();

  return showDialog<HolidayBonusResult>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        return AlertDialog(
          title: const Text('Cộng bù ngày nghỉ Lễ / Tết'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tên kỳ nghỉ Lễ / Tết',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: daysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Số ngày cộng bù (ví dụ: 14)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cộng cho tất cả khóa đang học'),
                    value: applyAll,
                    onChanged: (v) => setState(() => applyAll = v),
                  ),
                  if (!applyAll)
                    ...activePairs.map(
                      (pair) => CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(pair.$1.fullName),
                        subtitle: Text(pair.$2.courseName),
                        value: selectedIds.contains(pair.$2.id),
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              selectedIds.add(pair.$2.id);
                            } else {
                              selectedIds.remove(pair.$2.id);
                            }
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                final days = int.tryParse(daysCtrl.text.trim()) ?? 0;
                if (days <= 0) return;
                Navigator.pop(
                  ctx,
                  HolidayBonusResult(
                    name: nameCtrl.text.trim().isEmpty
                        ? 'Nghỉ Lễ / Tết'
                        : nameCtrl.text.trim(),
                    days: days,
                    selectedCourseIds: applyAll ? null : selectedIds,
                  ),
                );
              },
              child: const Text('Áp dụng cộng bù'),
            ),
          ],
        );
      },
    ),
  );
}
