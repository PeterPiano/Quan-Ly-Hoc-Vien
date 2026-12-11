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
  final nameCtrl = TextEditingController(text: 'Nghỉ Lễ / Tết');
  final daysCtrl = TextEditingController(text: '7');
  final searchCtrl = TextEditingController();
  bool applyAll = true;
  String query = '';

  final activePairs = <(Student, CourseEnrollment)>[];
  for (final s in students) {
    for (final c in s.courses) {
      if (c.status == CourseStatus.active) {
        activePairs.add((s, c));
      }
    }
  }
  final selectedIds = activePairs.map((e) => e.$2.id).toSet();

  const presets = <(String, int, String)>[
    ('1 buổi (+4 ngày)', 4, 'Bù 1 buổi nghỉ'),
    ('2 buổi (+7 ngày)', 7, 'Bù 2 buổi nghỉ (1 tuần)'),
    ('3 buổi (+11 ngày)', 11, 'Bù 3 buổi nghỉ'),
    ('4 buổi (+14 ngày)', 14, 'Nghỉ Lễ / Tết (2 tuần)'),
  ];

  return showDialog<HolidayBonusResult>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final q = query.trim().toLowerCase();
        final filteredPairs = q.isEmpty
            ? activePairs
            : activePairs.where((pair) {
                return pair.$1.fullName.toLowerCase().contains(q) ||
                    pair.$2.courseName.toLowerCase().contains(q);
              }).toList();

        return AlertDialog(
          title: const Text('Cộng bù ngày nghỉ Lễ / Tết'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Chọn nhanh theo số buổi (lịch 2 buổi/tuần):',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: presets.map((p) {
                      final isSel = daysCtrl.text.trim() == '${p.$2}';
                      return ChoiceChip(
                        label: Text(p.$1, style: const TextStyle(fontSize: 12)),
                        selected: isSel,
                        onSelected: (_) {
                          setState(() {
                            daysCtrl.text = '${p.$2}';
                            nameCtrl.text = p.$3;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Lý do / Tên kỳ nghỉ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: daysCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Số ngày cộng bù (tự điền hoặc nhập tay)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cộng cho tất cả khóa đang học'),
                    subtitle: Text(
                      applyAll
                          ? 'Áp dụng cho toàn bộ ${activePairs.length} khóa đang học'
                          : 'Đang chọn ${selectedIds.length}/${activePairs.length} khóa',
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: applyAll,
                    onChanged: (v) => setState(() => applyAll = v),
                  ),
                  if (!applyAll) ...[
                    TextField(
                      controller: searchCtrl,
                      onChanged: (v) => setState(() => query = v),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search, size: 18),
                        hintText: 'Tìm nhanh tên học viên...',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => setState(() {
                            selectedIds.addAll(filteredPairs.map((e) => e.$2.id));
                          }),
                          child: const Text('Chọn tất cả'),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            selectedIds.clear();
                          }),
                          child: const Text('Bỏ chọn hết'),
                        ),
                      ],
                    ),
                    ...filteredPairs.map(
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
                if (!applyAll && selectedIds.isEmpty) return;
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

class StudentMakeupResult {
  final String reason;
  final int days;
  final bool shiftUpcoming;

  StudentMakeupResult({
    required this.reason,
    required this.days,
    required this.shiftUpcoming,
  });
}

Future<StudentMakeupResult?> showStudentMakeupDialog(
  BuildContext context,
  Student student,
  CourseEnrollment course, {
  bool hasUpcomingCourse = false,
}) async {
  final reasonCtrl = TextEditingController(text: 'Bù 1 buổi nghỉ');
  final daysCtrl = TextEditingController(text: '4');
  final df = DateFormat('dd/MM/yyyy');
  bool shiftUpcoming = hasUpcomingCourse;

  const presets = <(String, int, String)>[
    ('1 buổi (+4 ngày)', 4, 'Bù 1 buổi nghỉ'),
    ('1 buổi ca xa (+5 ngày)', 5, 'Bù 1 buổi nghỉ'),
    ('2 buổi (+7 ngày)', 7, 'Bù 2 buổi nghỉ (1 tuần)'),
    ('3 buổi (+11 ngày)', 11, 'Bù 3 buổi nghỉ'),
    ('4 buổi (+14 ngày)', 14, 'Bù 4 buổi nghỉ (2 tuần)'),
  ];

  return showDialog<StudentMakeupResult>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final days = int.tryParse(daysCtrl.text.trim()) ?? 0;
        final oldEnd = Student.dateOnly(course.endDate);
        final newEnd = days > 0 ? oldEnd.add(Duration(days: days)) : oldEnd;

        return AlertDialog(
          title: const Text('Cộng bù buổi nghỉ'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${student.fullName} • ${course.courseName}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Chọn nhanh số buổi học viên xin nghỉ:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: presets.map((p) {
                      final isSel = daysCtrl.text.trim() == '${p.$2}';
                      return ChoiceChip(
                        label: Text(p.$1, style: const TextStyle(fontSize: 12)),
                        selected: isSel,
                        onSelected: (_) {
                          setState(() {
                            daysCtrl.text = '${p.$2}';
                            reasonCtrl.text = p.$3;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.indigo.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hạn cũ: ${df.format(oldEnd)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          days > 0
                              ? 'Hạn mới: ${df.format(newEnd)} (+$days ngày)'
                              : 'Vui lòng nhập số ngày > 0',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: days > 0 ? Colors.indigo.shade900 : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: daysCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Số ngày cộng bù (tự điền theo buổi)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ghi chú lý do bù',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (hasUpcomingCourse) ...[
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Dời luôn ngày Khóa tiếp theo',
                        style: TextStyle(fontSize: 13),
                      ),
                      subtitle: const Text(
                        'Tránh trùng lịch với khóa học kế tiếp đã tạo sẵn',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      value: shiftUpcoming,
                      onChanged: (v) => setState(() => shiftUpcoming = v),
                    ),
                  ],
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
                final d = int.tryParse(daysCtrl.text.trim()) ?? 0;
                if (d <= 0) return;
                Navigator.pop(
                  ctx,
                  StudentMakeupResult(
                    reason: reasonCtrl.text.trim().isEmpty
                        ? 'Bù buổi nghỉ'
                        : reasonCtrl.text.trim(),
                    days: d,
                    shiftUpcoming: shiftUpcoming,
                  ),
                );
              },
              child: const Text('Xác nhận cộng bù'),
            ),
          ],
        );
      },
    ),
  );
}
