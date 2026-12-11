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
  final selectedWeekdays = <String>{};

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
    ('Việc đột xuất TT (+4 ngày)', 4, 'Trung tâm có việc đột xuất'),
  ];
  const weekdays = <String>['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  void applyWeekdaySelection() {
    if (selectedWeekdays.isEmpty) return;
    applyAll = false;
    selectedIds.clear();
    for (final pair in activePairs) {
      final hasMatch = pair.$1.scheduleDays.any((d) => selectedWeekdays.contains(d));
      if (hasMatch) {
        selectedIds.add(pair.$2.id);
      }
    }
  }

  return showDialog<HolidayBonusResult>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final q = query.trim().toLowerCase();
        var filteredPairs = q.isEmpty
            ? List<(Student, CourseEnrollment)>.from(activePairs)
            : activePairs.where((pair) {
                return pair.$1.fullName.toLowerCase().contains(q) ||
                    pair.$2.courseName.toLowerCase().contains(q) ||
                    pair.$1.scheduleDays.join(' ').toLowerCase().contains(q);
              }).toList();
        if (selectedWeekdays.isNotEmpty) {
          filteredPairs.sort((a, b) {
            final am = selectedIds.contains(a.$2.id) ? 0 : 1;
            final bm = selectedIds.contains(b.$2.id) ? 0 : 1;
            return am.compareTo(bm);
          });
        }

        return AlertDialog(
          title: const Text('Cộng bù Lễ / Tết / Việc đột xuất'),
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
                      final isSel = daysCtrl.text.trim() == '${p.$2}' &&
                          nameCtrl.text.trim() == p.$3;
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
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              '⚡ Chọn nhanh theo Thứ học:',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF9F1239),
                              ),
                            ),
                            if (selectedWeekdays.isNotEmpty)
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () => setState(() {
                                  selectedWeekdays.clear();
                                }),
                                child: const Text(
                                  'Xóa lọc',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: weekdays.map((day) {
                            final isOn = selectedWeekdays.contains(day);
                            return FilterChip(
                              label: Text(
                                day,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isOn ? Colors.white : Colors.black87,
                                ),
                              ),
                              selected: isOn,
                              selectedColor: Colors.red.shade600,
                              checkmarkColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => setState(() {
                                if (isOn) {
                                  selectedWeekdays.remove(day);
                                } else {
                                  selectedWeekdays.add(day);
                                }
                                if (selectedWeekdays.isNotEmpty) {
                                  applyWeekdaySelection();
                                }
                              }),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          selectedWeekdays.isEmpty
                              ? 'Bấm chọn Thứ (ví dụ T4) để tự tích đúng học viên học ngày đó.'
                              : 'Đã tự chọn ${selectedIds.length} khóa học có lịch ${selectedWeekdays.join(", ")} (không trừ vào 4 buổi cá nhân).',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.red.shade900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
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
                    onChanged: (v) => setState(() {
                      applyAll = v;
                      if (v) selectedWeekdays.clear();
                    }),
                  ),
                  if (!applyAll) ...[
                    TextField(
                      controller: searchCtrl,
                      onChanged: (v) => setState(() => query = v),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search, size: 18),
                        hintText: 'Tìm nhanh tên học viên hoặc thứ...',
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
                            selectedWeekdays.clear();
                          }),
                          child: const Text('Bỏ chọn hết'),
                        ),
                      ],
                    ),
                    ...filteredPairs.map((pair) {
                      final sched = pair.$1.scheduleDays.isNotEmpty
                          ? pair.$1.scheduleDays.join(', ')
                          : 'Chưa xếp thứ';
                      return CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(pair.$1.fullName),
                        subtitle: Text('${pair.$2.courseName} • $sched'),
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
                      );
                    }),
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
  final int days; // positive = add, negative = subtract/undo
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
  const maxPersonalMakeupDays = 14; // Tối đa 4 buổi = 2 tuần (14 ngày) / khóa
  final reasonCtrl = TextEditingController(text: 'Bù 1 buổi nghỉ');
  final daysCtrl = TextEditingController(text: '4');
  final df = DateFormat('dd/MM/yyyy');
  bool shiftUpcoming = hasUpcomingCourse;
  bool isSubtract = false;

  const presets = <(String, int, String)>[
    ('1 buổi (4 ngày)', 4, '1 buổi nghỉ'),
    ('1 buổi ca xa (5 ngày)', 5, '1 buổi nghỉ'),
    ('2 buổi (7 ngày)', 7, '2 buổi nghỉ (1 tuần)'),
    ('3 buổi (11 ngày)', 11, '3 buổi nghỉ'),
    ('4 buổi (14 ngày)', 14, '4 buổi nghỉ (2 tuần)'),
  ];

  return showDialog<StudentMakeupResult>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final days = int.tryParse(daysCtrl.text.trim()) ?? 0;
        final usedPersonal = course.personalMakeupDays;
        final remainingQuota =
            (maxPersonalMakeupDays - usedPersonal).clamp(0, maxPersonalMakeupDays);
        final exceedsCap =
            !isSubtract && (usedPersonal >= maxPersonalMakeupDays || (usedPersonal + days) > maxPersonalMakeupDays);

        final delta = isSubtract ? -days : days;
        final oldEnd = Student.dateOnly(course.endDate);
        final startDay = Student.dateOnly(course.startDate);
        DateTime newEnd = days > 0 ? oldEnd.add(Duration(days: delta)) : oldEnd;
        if (isSubtract && newEnd.isBefore(startDay)) {
          newEnd = startDay;
        }
        final sign = isSubtract ? '-' : '+';

        return AlertDialog(
          title: const Text('Cộng bù / Hoàn tác buổi nghỉ'),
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
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Bù nghỉ cá nhân đã dùng:',
                              style: TextStyle(fontSize: 12),
                            ),
                            Text(
                              '$usedPersonal / $maxPersonalMakeupDays ngày (tối đa 4 buổi)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: usedPersonal >= maxPersonalMakeupDays
                                    ? Colors.red.shade700
                                    : Colors.indigo.shade800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Nghỉ Lễ/Tết & việc đột xuất của trung tâm không tính vào định mức này.',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(
                            child: Text('+ Cộng bù', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                          ),
                          selected: !isSubtract,
                          onSelected: (_) => setState(() {
                            isSubtract = false;
                            if (reasonCtrl.text.startsWith('Hoàn tác ')) {
                              reasonCtrl.text = reasonCtrl.text.replaceFirst('Hoàn tác ', 'Bù ');
                            }
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(
                            child: Text('↩ Trừ bù / Hoàn tác', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                          ),
                          selected: isSubtract,
                          selectedColor: Colors.red.shade100,
                          onSelected: (_) => setState(() {
                            isSubtract = true;
                            if (reasonCtrl.text.startsWith('Bù ')) {
                              reasonCtrl.text = reasonCtrl.text.replaceFirst('Bù ', 'Hoàn tác ');
                            }
                          }),
                        ),
                      ),
                    ],
                  ),
                  if (exceedsCap && days > 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.shade300),
                      ),
                      child: Text(
                        remainingQuota <= 0
                            ? '⚠️ Đã đủ số ngày cộng bù tối đa (4 buổi / 14 ngày), không thể thực hiện!'
                            : '⚠️ Vượt giới hạn 4 buổi (14 ngày/khóa)! Khóa này chỉ còn cộng bù tối đa $remainingQuota ngày nữa, không thể thực hiện.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade800,
                        ),
                      ),
                    ),
                  ],
                  if (course.holidayBonusDays > 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Tổng đã cộng bù khóa này: +${course.holidayBonusDays} ngày',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.amber.shade900,
                              ),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red.shade700,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => setState(() {
                              isSubtract = true;
                              daysCtrl.text = '${course.holidayBonusDays}';
                              reasonCtrl.text = 'Hoàn tác toàn bộ ${course.holidayBonusDays} ngày đã bù';
                            }),
                            child: const Text(
                              '↩ Trừ hết',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    'Chọn nhanh số buổi (lịch 2 buổi/tuần):',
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
                        selectedColor: isSubtract ? Colors.red.shade100 : null,
                        onSelected: (_) {
                          setState(() {
                            daysCtrl.text = '${p.$2}';
                            reasonCtrl.text = isSubtract ? 'Hoàn tác ${p.$3}' : 'Bù ${p.$3}';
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
                      color: isSubtract ? Colors.red.shade50 : Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSubtract ? Colors.red.shade200 : Colors.indigo.shade200,
                      ),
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
                              ? 'Hạn mới: ${df.format(newEnd)} ($sign$days ngày)'
                              : 'Vui lòng nhập số ngày > 0',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: days > 0
                                ? (isSubtract ? Colors.red.shade800 : Colors.indigo.shade900)
                                : Colors.red,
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
                      labelText: 'Số ngày (tự điền theo buổi)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ghi chú lý do',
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
                        'Tự động cộng/trừ số ngày tương ứng cho khóa kế tiếp',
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
              style: isSubtract
                  ? FilledButton.styleFrom(backgroundColor: Colors.red.shade700)
                  : null,
              onPressed: () async {
                final d = int.tryParse(daysCtrl.text.trim()) ?? 0;
                if (d <= 0) return;
                if (!isSubtract && (usedPersonal >= maxPersonalMakeupDays || (usedPersonal + d) > maxPersonalMakeupDays)) {
                  await showDialog<void>(
                    context: ctx,
                    builder: (wCtx) => AlertDialog(
                      title: const Text('Không thể cộng bù thêm'),
                      content: Text(
                        remainingQuota <= 0
                            ? 'Đã đủ số ngày cộng bù tối đa (4 buổi / 14 ngày trong khóa), không thể thực hiện!'
                            : 'Đã vượt giới hạn 4 buổi (14 ngày/khóa). Khóa này chỉ còn cộng bù tối đa $remainingQuota ngày nữa, không thể thực hiện!',
                      ),
                      actions: [
                        FilledButton(
                          onPressed: () => Navigator.pop(wCtx),
                          child: const Text('Đã hiểu'),
                        ),
                      ],
                    ),
                  );
                  return;
                }
                if (!ctx.mounted) return;
                Navigator.pop(
                  ctx,
                  StudentMakeupResult(
                    reason: reasonCtrl.text.trim().isEmpty
                        ? (isSubtract ? 'Hoàn tác cộng bù' : 'Bù buổi nghỉ')
                        : reasonCtrl.text.trim(),
                    days: isSubtract ? -d : d,
                    shiftUpcoming: shiftUpcoming,
                  ),
                );
              },
              child: Text(isSubtract ? 'Xác nhận trừ bù' : 'Xác nhận cộng bù'),
            ),
          ],
        );
      },
    ),
  );
}
