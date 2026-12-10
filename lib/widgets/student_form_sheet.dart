import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/student.dart';

class StudentFormSheet extends StatefulWidget {
  final Student? existing;
  final int defaultReminderDays;
  final List<Student> availableSingleStudents;
  final void Function(String mergedStudentId)? onMergedStudent;

  const StudentFormSheet({
    super.key,
    this.existing,
    this.defaultReminderDays = 5,
    this.availableSingleStudents = const [],
    this.onMergedStudent,
  });

  @override
  State<StudentFormSheet> createState() => _StudentFormSheetState();
}

class _StudentFormSheetState extends State<StudentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late bool _isGroup;
  late String _gender;
  late String _birthDate;
  late String _avatarData;
  late bool _isDropped;
  late List<MemberProfile> _memberProfiles;
  late final TextEditingController _groupNameCtrl;
  late final TextEditingController _membersCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _parentNameCtrl;
  late final TextEditingController _parentPinCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _slotCtrl;
  late final TextEditingController _levelCtrl;
  late final TextEditingController _recitalCtrl;
  late final TextEditingController _progressCtrl;
  late final TextEditingController _teacherCommentCtrl;
  late final TextEditingController _practiceVideoCtrl;
  late final TextEditingController _sheetMusicCtrl;
  late final TextEditingController _studentVideoCtrl;
  late Set<String> _scheduleDays;
  static const _allDays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  late final TextEditingController _courseCtrl;
  late final TextEditingController _feeCtrl;
  late final TextEditingController _reminderCtrl;
  late DateTime _startDate;
  late DateTime _endDate;
  late bool _isPaid;
  late int _discountPercent;
  late bool _isExempt;
  static const _discountOptions = [0, 10, 15, 20, 25, 30, 40, 50];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final currentCourse = (e != null && e.courses.isNotEmpty) ? e.courses.first : null;

    _isGroup = e?.isGroup ?? false;
    _gender = e?.gender ?? 'female';
    _birthDate = e?.birthDate ?? '';
    _avatarData = e?.avatarData ?? '';
    _isDropped = e?.isDropped ?? false;
    String parseGroupRecital(String groupRec, String mName) {
      if (groupRec.isEmpty || mName.isEmpty) return '';
      final low = mName.trim().toLowerCase();
      for (final part in groupRec.split(RegExp(r'[•;\n]+'))) {
        final idx = part.indexOf(':');
        if (idx > 0) {
          final left = part.substring(0, idx).trim().toLowerCase();
          if (left == low || left.contains(low) || low.contains(left)) {
            return part.substring(idx + 1).trim();
          }
        }
      }
      return '';
    }
    final rawProfiles = (e != null && e.memberProfiles.isNotEmpty)
        ? List<MemberProfile>.from(e.memberProfiles)
        : (e != null ? e.members.map((n) => MemberProfile(name: n, gender: e.gender)).toList() : <MemberProfile>[]);
    _memberProfiles = (e != null && e.isGroup)
        ? rawProfiles.map((mp) {
            final rp = mp.recitalPiece.isNotEmpty ? mp.recitalPiece : parseGroupRecital(e.recitalPiece, mp.name);
            return mp.copyWith(recitalPiece: rp);
          }).toList()
        : rawProfiles;
    _groupNameCtrl = TextEditingController(text: e?.groupName ?? '');
    _membersCtrl = TextEditingController(
      text: (e != null && e.isGroup) ? e.members.join('\n') : '',
    );
    _nameCtrl = TextEditingController(text: e?.fullName ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _parentNameCtrl = TextEditingController(text: e?.parentName ?? '');
    _parentPinCtrl = TextEditingController(text: e?.parentPin ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _slotCtrl = TextEditingController(text: e?.scheduleSlot ?? '');
    _levelCtrl = TextEditingController(text: e?.level ?? '');
    _recitalCtrl = TextEditingController(text: e?.recitalPiece ?? '');
    _progressCtrl = TextEditingController(text: e?.progressNote ?? '');
    _teacherCommentCtrl = TextEditingController(text: e?.teacherComment ?? '');
    _practiceVideoCtrl = TextEditingController(text: e?.practiceVideoUrl ?? '');
    _sheetMusicCtrl = TextEditingController(text: e?.sheetMusicUrl ?? '');
    _studentVideoCtrl = TextEditingController(text: e?.studentVideoUrl ?? '');
    _scheduleDays = Set<String>.from(e?.scheduleDays ?? const []);
    _courseCtrl = TextEditingController(
      text: currentCourse?.courseName ?? 'Piano Cơ Bản – Khóa 1',
    );
    _feeCtrl = TextEditingController(
      text: currentCourse != null
          ? currentCourse.tuitionFee.toInt().toString()
          : '900000',
    );
    _reminderCtrl = TextEditingController(
      text: '${currentCourse?.reminderDaysBefore ?? widget.defaultReminderDays}',
    );
    final today = Student.dateOnly(DateTime.now());
    _startDate = currentCourse?.startDate ?? today;
    _endDate = currentCourse?.endDate ?? today.add(const Duration(days: 90));
    _isPaid = currentCourse?.isPaid ?? true;
    _discountPercent = currentCourse?.discountPercent ?? 0;
    _isExempt = currentCourse?.isExempt ?? false;
  }

  Uint8List? _decodeAvatar(String raw) {
    if (raw.isEmpty) return null;
    try {
      final b64 = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _pickCompressedAvatarData() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (res == null || res.files.isEmpty) return null;
      Uint8List? bytes = res.files.first.bytes;
      if (bytes == null && res.files.first.path != null) {
        bytes = await File(res.files.first.path!).readAsBytes();
      }
      if (bytes == null || bytes.isEmpty) return null;
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 160);
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;
      final b64 = base64Encode(byteData.buffer.asUint8List());
      return 'data:image/png;base64,$b64';
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickAvatar() async {
    final picked = await _pickCompressedAvatarData();
    if (picked != null && mounted) {
      setState(() => _avatarData = picked);
    }
  }

  String _fmtBirthVN(String iso) {
    if (iso.isEmpty) return 'Chọn ngày sinh (không bắt buộc)';
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
  }

  @override
  void dispose() {
    _groupNameCtrl.dispose();
    _membersCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _parentNameCtrl.dispose();
    _parentPinCtrl.dispose();
    _notesCtrl.dispose();
    _slotCtrl.dispose();
    _levelCtrl.dispose();
    _recitalCtrl.dispose();
    _progressCtrl.dispose();
    _teacherCommentCtrl.dispose();
    _practiceVideoCtrl.dispose();
    _sheetMusicCtrl.dispose();
    _studentVideoCtrl.dispose();
    _courseCtrl.dispose();
    _feeCtrl.dispose();
    _reminderCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    List<String> members;
    String fullName;
    String groupName = '';

    List<MemberProfile> finalProfiles;
    if (_isGroup) {
      if (_memberProfiles.isNotEmpty) {
        finalProfiles = _memberProfiles.where((m) => m.name.trim().isNotEmpty).toList();
        members = finalProfiles.map((m) => m.name.trim()).toList();
      } else {
        members = _membersCtrl.text
            .split(RegExp(r'[\n,•]+'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        finalProfiles = members.map((n) => MemberProfile(name: n)).toList();
      }
      if (members.isEmpty) return;
      fullName = members.join(' • ');
      groupName = _groupNameCtrl.text.trim().isNotEmpty
          ? _groupNameCtrl.text.trim()
          : 'Nhóm gia đình (${members.length} HV)';
    } else {
      fullName = _nameCtrl.text.trim();
      if (fullName.isEmpty) return;
      members = [fullName];
      final prevProf = (widget.existing != null && widget.existing!.memberProfiles.isNotEmpty)
          ? widget.existing!.memberProfiles.first
          : null;
      finalProfiles = [
        MemberProfile(
          name: fullName,
          gender: _gender,
          birthDate: _birthDate,
          avatarData: _avatarData,
          level: _levelCtrl.text.trim(),
          recitalPiece: _recitalCtrl.text.trim(),
          teacherComment: _teacherCommentCtrl.text.trim(),
          lessonHistory: prevProf?.lessonHistory ?? const [],
          progressNote: _progressCtrl.text.trim(),
          practiceVideoUrl: _practiceVideoCtrl.text.trim(),
          sheetMusicUrl: _sheetMusicCtrl.text.trim(),
          studentVideoUrl: _studentVideoCtrl.text.trim(),
          birthdayGiftedYear: prevProf?.birthdayGiftedYear ?? (widget.existing?.birthdayGiftedYear ?? 0),
        )
      ];
    }

    final fee =
        double.tryParse(_feeCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final rem =
        (int.tryParse(_reminderCtrl.text.trim()) ?? widget.defaultReminderDays)
            .clamp(1, 30);

    if (widget.existing != null) {
      final existingCourses = List<CourseEnrollment>.from(widget.existing!.courses);
      if (existingCourses.isNotEmpty) {
        existingCourses[0] = existingCourses[0].copyWith(
          courseName: _courseCtrl.text.trim(),
          tuitionFee: fee,
          startDate: _startDate,
          endDate: _endDate,
          reminderDaysBefore: rem,
          isPaid: _isExempt ? true : _isPaid,
          discountPercent: _isExempt ? 0 : _discountPercent,
          isExempt: _isExempt,
        );
      } else {
        existingCourses.add(
          CourseEnrollment(
            id: 'c_${DateTime.now().millisecondsSinceEpoch}',
            courseName: _courseCtrl.text.trim(),
            tuitionFee: fee,
            startDate: _startDate,
            endDate: _endDate,
            reminderDaysBefore: rem,
            isPaid: _isExempt ? true : _isPaid,
            discountPercent: _isExempt ? 0 : _discountPercent,
            isExempt: _isExempt,
          ),
        );
      }
      Navigator.pop(
        context,
        widget.existing!.copyWith(
          fullName: fullName,
          isGroup: _isGroup,
          gender: _gender,
          birthDate: _birthDate,
          avatarData: _avatarData,
          isDropped: _isDropped,
          memberProfiles: finalProfiles,
          groupName: groupName,
          members: members,
          phone: _phoneCtrl.text.trim(),
          parentName: _parentNameCtrl.text.trim(),
          parentPin: _parentPinCtrl.text.trim(),
          notes: _notesCtrl.text.trim(),
          scheduleDays: _scheduleDays.toList(),
          scheduleSlot: _slotCtrl.text.trim(),
          level: _levelCtrl.text.trim(),
          recitalPiece: _recitalCtrl.text.trim(),
          progressNote: _progressCtrl.text.trim(),
          teacherComment: _teacherCommentCtrl.text.trim(),
          practiceVideoUrl: _practiceVideoCtrl.text.trim(),
          sheetMusicUrl: _sheetMusicCtrl.text.trim(),
          studentVideoUrl: _studentVideoCtrl.text.trim(),
          courses: existingCourses,
        ),
      );
      return;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    Navigator.pop(
      context,
      Student(
        id: 'hv_$nowMs',
        fullName: fullName,
        isGroup: _isGroup,
        gender: _gender,
        birthDate: _birthDate,
        avatarData: _avatarData,
        isDropped: _isDropped,
        memberProfiles: finalProfiles,
        groupName: groupName,
        members: members,
        phone: _phoneCtrl.text.trim(),
        parentName: _parentNameCtrl.text.trim(),
        parentPin: _parentPinCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        scheduleDays: _scheduleDays.toList(),
        scheduleSlot: _slotCtrl.text.trim(),
        level: _levelCtrl.text.trim(),
        recitalPiece: _recitalCtrl.text.trim(),
        progressNote: _progressCtrl.text.trim(),
        teacherComment: _teacherCommentCtrl.text.trim(),
        practiceVideoUrl: _practiceVideoCtrl.text.trim(),
        sheetMusicUrl: _sheetMusicCtrl.text.trim(),
        studentVideoUrl: _studentVideoCtrl.text.trim(),
        courses: [
          CourseEnrollment(
            id: 'c_$nowMs',
            courseName: _courseCtrl.text.trim(),
            tuitionFee: fee,
            startDate: _startDate,
            endDate: _endDate,
            reminderDaysBefore: rem,
            isPaid: _isExempt ? true : _isPaid,
            discountPercent: _isExempt ? 0 : _discountPercent,
            isExempt: _isExempt,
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
                isNew ? 'Thêm học viên mới' : 'Cập nhật học viên & học phí',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Học theo nhóm / Chung 1 gia đình'),
                value: _isGroup,
                onChanged: (v) {
                  setState(() {
                    _isGroup = v;
                    if (_isGroup && _membersCtrl.text.trim().isEmpty && _nameCtrl.text.trim().isNotEmpty) {
                      _membersCtrl.text = _nameCtrl.text.replaceAll(' • ', '\n');
                    }
                  });
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Đã nghỉ học (ngừng theo học)'),
                subtitle: const Text('Ẩn khỏi lịch nhắc học phí và lịch học hằng tuần'),
                value: _isDropped,
                onChanged: (v) => setState(() => _isDropped = v),
              ),
              if (_isGroup) ...[
                TextFormField(
                  controller: _groupNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên nhóm / Gia đình',
                    hintText: 'Ví dụ: Nhóm gia đình (3 HV)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Thành viên trong nhóm (chỉnh sửa riêng từng em):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                ..._memberProfiles.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final m = entry.value;
                  final mImgBytes = _decodeAvatar(m.avatarData);
                  final subParts = <String>[
                    m.gender == 'male' ? 'Nam' : 'Nữ',
                    if (m.birthDate.isNotEmpty) 'Sinh ${m.birthDate.split("-").reversed.join("/")}',
                    if (m.level.isNotEmpty) 'Trình độ: ${m.level}',
                    if (m.progressNote.isNotEmpty) 'Đang học: ${m.progressNote}',
                    if (m.recitalPiece.isNotEmpty) '🎤 Diễn: ${m.recitalPiece}',
                    if (m.teacherComment.isNotEmpty) '💬 ${m.teacherComment}',
                  ];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: ListTile(
                      dense: true,
                      leading: mImgBytes != null
                          ? CircleAvatar(
                              backgroundImage: MemoryImage(mImgBytes),
                            )
                          : CircleAvatar(
                              backgroundColor: m.gender == 'male'
                                  ? Colors.blue.shade100
                                  : Colors.pink.shade100,
                              child: Icon(
                                m.gender == 'male' ? Icons.boy : Icons.girl,
                                color: m.gender == 'male'
                                    ? Colors.blue.shade800
                                    : Colors.pink.shade700,
                              ),
                            ),
                      title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        subParts.join(' • '),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () async {
                              final nameC = TextEditingController(text: m.name);
                              final levelC = TextEditingController(text: m.level);
                              final progC = TextEditingController(text: m.progressNote);
                              final recitalC = TextEditingController(text: m.recitalPiece);
                              final commentC = TextEditingController(text: m.teacherComment);
                              final videoC = TextEditingController(text: m.practiceVideoUrl);
                              final sheetC = TextEditingController(text: m.sheetMusicUrl);
                              final studentVidC = TextEditingController(text: m.studentVideoUrl);
                              String g = m.gender;
                              String bd = m.birthDate;
                              String av = m.avatarData;
                              final updated = await showDialog<MemberProfile>(
                                context: context,
                                builder: (ctx) => StatefulBuilder(
                                  builder: (ctx, setM) {
                                    final dlgImgBytes = _decodeAvatar(av);
                                    return AlertDialog(
                                      title: const Text('Sửa thành viên trong nhóm'),
                                      content: SingleChildScrollView(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Row(
                                              children: [
                                                dlgImgBytes != null
                                                    ? CircleAvatar(
                                                        radius: 26,
                                                        backgroundImage: MemoryImage(dlgImgBytes),
                                                      )
                                                    : CircleAvatar(
                                                        radius: 26,
                                                        backgroundColor: g == 'male'
                                                            ? Colors.blue.shade100
                                                            : Colors.pink.shade100,
                                                        child: Icon(
                                                          g == 'male' ? Icons.boy : Icons.girl,
                                                          size: 28,
                                                          color: g == 'male'
                                                              ? Colors.blue.shade800
                                                              : Colors.pink.shade700,
                                                        ),
                                                      ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: OutlinedButton.icon(
                                                    onPressed: () async {
                                                      final picked = await _pickCompressedAvatarData();
                                                      if (picked != null) {
                                                        setM(() => av = picked);
                                                      }
                                                    },
                                                    icon: const Icon(Icons.photo_camera_outlined, size: 16),
                                                    label: Text(av.isEmpty ? 'Chọn ảnh riêng' : 'Đổi ảnh riêng'),
                                                  ),
                                                ),
                                                if (av.isNotEmpty)
                                                  IconButton(
                                                    tooltip: 'Xóa ảnh riêng',
                                                    icon: const Icon(Icons.close, size: 18, color: Colors.red),
                                                    onPressed: () => setM(() => av = ''),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            TextField(
                                              controller: nameC,
                                              decoration: const InputDecoration(
                                                labelText: 'Họ và tên',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                ChoiceChip(
                                                  label: const Text('Nam'),
                                                  selected: g == 'male',
                                                  onSelected: (_) => setM(() => g = 'male'),
                                                ),
                                                const SizedBox(width: 8),
                                                ChoiceChip(
                                                  label: const Text('Nữ'),
                                                  selected: g == 'female',
                                                  onSelected: (_) => setM(() => g = 'female'),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            SizedBox(
                                              width: double.infinity,
                                              child: OutlinedButton.icon(
                                                onPressed: () async {
                                                  final p = await showDatePicker(
                                                    context: ctx,
                                                    initialDate: DateTime.tryParse(bd) ?? DateTime(2015, 1, 1),
                                                    firstDate: DateTime(1950),
                                                    lastDate: DateTime.now(),
                                                  );
                                                  if (p != null) {
                                                    setM(() => bd = '${p.year}-${p.month.toString().padLeft(2, "0")}-${p.day.toString().padLeft(2, "0")}');
                                                  }
                                                },
                                                icon: const Icon(Icons.cake_outlined, size: 16),
                                                label: Text('Ngày sinh: ${_fmtBirthVN(bd)}'),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            TextField(
                                              controller: levelC,
                                              decoration: const InputDecoration(
                                                labelText: 'Trình độ riêng',
                                                hintText: 'VD: Cơ bản, Nâng cao...',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            TextField(
                                              controller: progC,
                                              decoration: const InputDecoration(
                                                labelText: 'Bài đang học riêng',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            TextField(
                                              controller: recitalC,
                                              decoration: const InputDecoration(
                                                labelText: 'Bài biểu diễn sự kiện',
                                                hintText: 'VD: Nhật Kí Của Mẹ...',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            TextField(
                                              controller: commentC,
                                              maxLines: 3,
                                              decoration: const InputDecoration(
                                                labelText: 'Nhận xét riêng của giáo viên',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            TextField(
                                              controller: videoC,
                                              decoration: const InputDecoration(
                                                labelText: '🎬 Link Video YouTube bài mẫu / clip',
                                                hintText: 'https://youtu.be/...',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            TextField(
                                              controller: sheetC,
                                              decoration: const InputDecoration(
                                                labelText: '🎼 Link Sheet nhạc PDF / Drive',
                                                hintText: 'https://hungmusic.com/...',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            TextField(
                                              controller: studentVidC,
                                              decoration: const InputDecoration(
                                                labelText: '🎥 Link Video của bé trên Drive (PH tải về)',
                                                hintText: 'https://drive.google.com/file/d/...',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
                                        FilledButton(
                                          onPressed: () => Navigator.pop(
                                            ctx,
                                            m.copyWith(
                                              name: nameC.text.trim(),
                                              gender: g,
                                              birthDate: bd,
                                              avatarData: av,
                                              level: levelC.text.trim(),
                                              progressNote: progC.text.trim(),
                                              recitalPiece: recitalC.text.trim(),
                                              teacherComment: commentC.text.trim(),
                                              practiceVideoUrl: videoC.text.trim(),
                                              sheetMusicUrl: sheetC.text.trim(),
                                              studentVideoUrl: studentVidC.text.trim(),
                                            ),
                                          ),
                                          child: const Text('Lưu'),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              );
                              if (updated != null && updated.name.isNotEmpty) {
                                setState(() => _memberProfiles[idx] = updated);
                              }
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Xác nhận xóa thành viên'),
                                  content: Text('Bạn có chắc chắn muốn xóa "${m.name}" khỏi nhóm này không?'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
                                    FilledButton(
                                      style: FilledButton.styleFrom(backgroundColor: Colors.red),
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text('Xác nhận xóa'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true && mounted) {
                                setState(() => _memberProfiles.removeAt(idx));
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final nameC = TextEditingController();
                        final added = await showDialog<String>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Thêm thành viên mới'),
                            content: TextField(
                              controller: nameC,
                              autofocus: true,
                              decoration: const InputDecoration(
                                labelText: 'Họ và tên thành viên',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, nameC.text.trim()),
                                child: const Text('Thêm'),
                              ),
                            ],
                          ),
                        );
                        if (added != null && added.isNotEmpty) {
                          setState(() => _memberProfiles.add(MemberProfile(name: added)));
                        }
                      },
                      icon: const Icon(Icons.person_add, size: 16),
                      label: const Text('+ Thành viên mới'),
                    ),
                    if (widget.availableSingleStudents.isNotEmpty)
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          final picked = await showDialog<Student>(
                            context: context,
                            builder: (ctx) => SimpleDialog(
                              title: const Text('Chọn học viên có sẵn đưa vào nhóm'),
                              children: widget.availableSingleStudents
                                  .map((st) => SimpleDialogOption(
                                        onPressed: () => Navigator.pop(ctx, st),
                                        child: Text(st.fullName),
                                      ))
                                  .toList(),
                            ),
                          );
                          if (picked != null) {
                            setState(() {
                              _memberProfiles.add(MemberProfile(
                                name: picked.fullName,
                                gender: picked.gender,
                                birthDate: picked.birthDate,
                                avatarData: picked.avatarData,
                                level: picked.level,
                                recitalPiece: picked.recitalPiece,
                                teacherComment: picked.teacherComment,
                                progressNote: picked.progressNote,
                                practiceVideoUrl: picked.practiceVideoUrl,
                                sheetMusicUrl: picked.sheetMusicUrl,
                                studentVideoUrl: picked.studentVideoUrl,
                              ));
                            });
                            widget.onMergedStudent?.call(picked.id);
                          }
                        },
                        icon: const Icon(Icons.group_add, size: 16),
                        label: const Text('+ Thêm HV có sẵn'),
                      ),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    const Text('Giới tính:', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(width: 10),
                    ChoiceChip(
                      avatar: const Icon(Icons.male, size: 16),
                      label: const Text('Nam'),
                      selected: _gender == 'male',
                      onSelected: (_) => setState(() => _gender = 'male'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      avatar: const Icon(Icons.female, size: 16),
                      label: const Text('Nữ'),
                      selected: _gender == 'female',
                      onSelected: (_) => setState(() => _gender = 'female'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Họ và tên học viên *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (!_isGroup && (v == null || v.trim().isEmpty))
                      ? 'Nhập họ tên'
                      : null,
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Builder(builder: (_) {
                    final imgBytes = _decodeAvatar(_avatarData);
                    if (imgBytes != null) {
                      return CircleAvatar(
                        radius: 24,
                        backgroundImage: MemoryImage(imgBytes),
                      );
                    }
                    final isMale = _gender == 'male';
                    return CircleAvatar(
                      radius: 24,
                      backgroundColor: _isGroup
                          ? Colors.purple.shade100
                          : (isMale ? Colors.blue.shade100 : Colors.pink.shade100),
                      child: Icon(
                        _isGroup ? Icons.groups : (isMale ? Icons.boy : Icons.girl),
                        size: 28,
                        color: _isGroup
                            ? Colors.purple.shade800
                            : (isMale ? Colors.blue.shade800 : Colors.pink.shade700),
                      ),
                    );
                  }),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickAvatar,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(_avatarData.isEmpty ? 'Chọn ảnh Avatar' : 'Đổi ảnh Avatar'),
                    ),
                  ),
                  if (_avatarData.isNotEmpty)
                    IconButton(
                      tooltip: 'Xóa ảnh',
                      onPressed: () => setState(() => _avatarData = ''),
                      icon: const Icon(Icons.close, color: Colors.red),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final initial = _birthDate.isNotEmpty
                      ? (DateTime.tryParse(_birthDate) ?? DateTime(2015, 1, 1))
                      : DateTime(2015, 1, 1);
                  final p = await showDatePicker(
                    context: context,
                    initialDate: initial,
                    firstDate: DateTime(1950),
                    lastDate: DateTime.now(),
                  );
                  if (p != null) {
                    setState(() {
                      _birthDate =
                          '${p.year}-${p.month.toString().padLeft(2, '0')}-${p.day.toString().padLeft(2, '0')}';
                    });
                  }
                },
                icon: const Icon(Icons.cake_outlined, size: 18),
                label: Text('Ngày sinh: ${_fmtBirthVN(_birthDate)}'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Số điện thoại (nhiều số cách nhau dấu phẩy)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _parentNameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tên phụ huynh (VD: Chị Lan / Anh Minh)',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _parentPinCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Mã PIN Cổng Phụ Huynh (bỏ trống = 4 số cuối SĐT)',
                  prefixIcon: Icon(Icons.key_outlined),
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
              const SizedBox(height: 10),
              if (!_isGroup) ...[
              TextFormField(
                controller: _levelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Trình độ (Nhập môn, Cơ bản 1, Trung cấp...)',
                  prefixIcon: Icon(Icons.school_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: ['Nhập môn', 'Cơ bản 1', 'Cơ bản 2', 'Trung cấp', 'Nâng cao']
                    .map(
                      (lv) => ActionChip(
                        label: Text(lv, style: const TextStyle(fontSize: 11.5)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _levelCtrl.text = lv),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _recitalCtrl,
                decoration: const InputDecoration(
                  labelText: '🏆 Bài dự thi chương trình cuối năm',
                  hintText: 'Ví dụ: River Flows in You, Für Elise...',
                  prefixIcon: Icon(Icons.emoji_events_outlined, color: Colors.amber),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _practiceVideoCtrl,
                decoration: const InputDecoration(
                  labelText: '🎬 Link Video YouTube bài mẫu / clip tiến độ',
                  hintText: 'https://youtu.be/... (hiện nút xem trên Cổng PH)',
                  prefixIcon: Icon(Icons.play_circle_outline, color: Colors.redAccent),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _sheetMusicCtrl,
                decoration: const InputDecoration(
                  labelText: '🎼 Link Sheet nhạc PDF / Giáo trình',
                  hintText: 'https://hungmusic.com/... hoặc link Drive',
                  prefixIcon: Icon(Icons.library_music_outlined, color: Colors.indigo),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _studentVideoCtrl,
                decoration: const InputDecoration(
                  labelText: '🎥 Link Video của bé trên Google Drive (PH tải về)',
                  hintText: 'https://drive.google.com/file/d/...',
                  prefixIcon: Icon(Icons.video_file_outlined, color: Colors.teal),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _progressCtrl,
                decoration: const InputDecoration(
                  labelText: 'Bài học hiện tại / Tiến độ giáo trình',
                  hintText: 'Ví dụ: Methode Rose bài 18, Đệm Thánh ca',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _teacherCommentCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: '💬 Nhận xét / Đánh giá của giáo viên (hiện Cổng PH)',
                  hintText: 'VD: Tập trung tốt, giữ nhịp vững...',
                  border: OutlineInputBorder(),
                ),
              ),
              ],
              const SizedBox(height: 10),
              const Text('Lịch học trong tuần:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: _allDays.map((d) => FilterChip(
                  label: Text(d),
                  selected: _scheduleDays.contains(d),
                  onSelected: (sel) => setState(() {
                    if (sel) { _scheduleDays.add(d); } else { _scheduleDays.remove(d); }
                  }),
                )).toList(),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _slotCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ca học / Giờ học',
                  hintText: 'Ví dụ: 18:00 - 19:00',
                  border: OutlineInputBorder(),
                ),
              ),
              const Divider(height: 24),
              Text(
                isNew ? 'Thông tin khóa học đầu tiên' : 'Chỉnh sửa khóa học hiện tại & học phí',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _courseCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tên khóa học *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nhập tên khóa học' : null,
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
                        labelText: 'Học phí (VNĐ) *',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Nhập học phí' : null,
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
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: _discountOptions.contains(_discountPercent) ? _discountPercent : 0,
                decoration: const InputDecoration(
                  labelText: 'Miễn giảm học phí (%)',
                  border: OutlineInputBorder(),
                ),
                items: _discountOptions
                    .map((p) => DropdownMenuItem(
                          value: p,
                          child: Text(p == 0 ? 'Không giảm (0%)' : 'Giảm $p% học phí'),
                        ))
                    .toList(),
                onChanged: _isExempt
                    ? null
                    : (v) => setState(() => _discountPercent = v ?? 0),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Miễn học phí (100%)'),
                value: _isExempt,
                onChanged: (v) => setState(() {
                  _isExempt = v ?? false;
                  if (_isExempt) _isPaid = true;
                }),
              ),
              if (!_isExempt)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Đã nộp học phí'),
                  value: _isPaid,
                  onChanged: (v) => setState(() => _isPaid = v ?? true),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: const Text('Lưu thay đổi'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
