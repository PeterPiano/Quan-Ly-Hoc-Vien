import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/student.dart';

class StudentFormSheet extends StatefulWidget {
  final Student? existing;
  final int defaultReminderDays;

  const StudentFormSheet({
    super.key,
    this.existing,
    this.defaultReminderDays = 5,
  });

  @override
  State<StudentFormSheet> createState() => _StudentFormSheetState();
}

class _StudentFormSheetState extends State<StudentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _courseCtrl;
  late final TextEditingController _feeCtrl;
  late final TextEditingController _reminderCtrl;
  late DateTime _startDate;
  late DateTime _endDate;
  bool _isPaid = true;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.fullName ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _courseCtrl = TextEditingController(text: 'Piano Cơ Bản – Khóa 1');
    _feeCtrl = TextEditingController(text: '2400000');
    _reminderCtrl = TextEditingController(text: '${widget.defaultReminderDays}');
    final today = Student.dateOnly(DateTime.now());
    _startDate = today;
    _endDate = today.add(const Duration(days: 90));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    _courseCtrl.dispose();
    _feeCtrl.dispose();
    _reminderCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (widget.existing != null) {
      Navigator.pop(
        context,
        widget.existing!.copyWith(
          fullName: _nameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          notes: _notesCtrl.text.trim(),
        ),
      );
      return;
    }

    final fee =
        double.tryParse(_feeCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final rem =
        int.tryParse(_reminderCtrl.text.trim()) ?? widget.defaultReminderDays;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    Navigator.pop(
      context,
      Student(
        id: 'hv_$nowMs',
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        courses: [
          CourseEnrollment(
            id: 'c_$nowMs',
            courseName: _courseCtrl.text.trim(),
            tuitionFee: fee,
            startDate: _startDate,
            endDate: _endDate,
            reminderDaysBefore: rem.clamp(1, 30),
            isPaid: _isPaid,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy');
    final isNew = widget.existing == null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isNew ? 'Thêm học viên mới' : 'Cập nhật học viên',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Họ và tên học viên *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nhập họ tên' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Số điện thoại',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú lịch học',
                  border: OutlineInputBorder(),
                ),
              ),
              if (isNew) ...[
                const Divider(height: 24),
                TextFormField(
                  controller: _courseCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên khóa học đầu tiên *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Nhập khóa học' : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _feeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Học phí (VNĐ)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _reminderCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Nhắc trước',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: context,
                            initialDate: _startDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (p != null) setState(() => _startDate = p);
                        },
                        child: Text('BĐ: ${df.format(_startDate)}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: context,
                            initialDate: _endDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (p != null) setState(() => _endDate = p);
                        },
                        child: Text('KT: ${df.format(_endDate)}'),
                      ),
                    ),
                  ],
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Đã nộp học phí'),
                  value: _isPaid,
                  onChanged: (v) => setState(() => _isPaid = v ?? true),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: const Text('Lưu'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
