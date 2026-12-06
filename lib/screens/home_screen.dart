import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/student.dart';
import '../services/invoice_pdf_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../widgets/preserve_resume_dialogs.dart';
import '../widgets/student_form_sheet.dart';
import '../widgets/zalo_reminder_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final StorageService _storage = StorageService();
  AppSettings _settings = const AppSettings();
  List<Student> _students = [];
  List<HolidayLog> _holidayLogs = [];
  int _tabIndex = 0;
  String _searchQuery = '';
  String _statusFilter = 'all';
  bool _loading = true;

  final _currency = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: '₫',
    decimalDigits: 0,
  );
  final _df = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final settings = await _storage.loadSettings();
      final students = await _storage.loadStudents();
      final logs = await _storage.loadHolidayLogs();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _students = students;
        _holidayLogs = logs;
        _loading = false;
      });
      // Đồng bộ thông báo ở nền sau khi giao diện đã hiện
      NotificationService.instance
          .syncAll(students, settings.centerName)
          .catchError((_) {});
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _persistAll() async {
    await _storage.saveStudents(_students);
    await _storage.saveHolidayLogs(_holidayLogs);
    NotificationService.instance
        .syncAll(_students, _settings.centerName)
        .catchError((_) {});
  }

  Future<void> _addOrEditStudent([Student? existing]) async {
    final result = await showModalBottomSheet<Student>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => StudentFormSheet(
        existing: existing,
        defaultReminderDays: _settings.defaultReminderDays,
      ),
    );
    if (result == null) return;
    setState(() {
      if (existing == null) {
        _students.insert(0, result);
      } else {
        final idx = _students.indexWhere((s) => s.id == existing.id);
        if (idx != -1) _students[idx] = result;
      }
    });
    await _persistAll();
  }

  Future<void> _prepareNextCourse(Student student, CourseEnrollment prev) async {
    final nextStart = prev.endDate.add(const Duration(days: 1));
    final dur = prev.endDate.difference(prev.startDate).inDays.clamp(30, 365);
    final nextNum = student.courses.length + 1;
    final nextCourse = CourseEnrollment(
      id: 'c_${DateTime.now().millisecondsSinceEpoch}',
      courseName: '${prev.courseName.split('–').first.trim()} – Khóa $nextNum',
      tuitionFee: prev.tuitionFee,
      startDate: nextStart,
      endDate: nextStart.add(Duration(days: dur)),
      reminderDaysBefore: prev.reminderDaysBefore,
      status: nextStart.isAfter(DateTime.now())
          ? CourseStatus.upcoming
          : CourseStatus.active,
      isPaid: false,
    );

    setState(() {
      final sIdx = _students.indexWhere((s) => s.id == student.id);
      if (sIdx != -1) {
        final updatedCourses = List<CourseEnrollment>.from(_students[sIdx].courses);
        if (prev.isOverdue()) {
          final pIdx = updatedCourses.indexWhere((c) => c.id == prev.id);
          if (pIdx != -1) {
            updatedCourses[pIdx] =
                updatedCourses[pIdx].copyWith(status: CourseStatus.completed);
          }
        }
        updatedCourses.insert(0, nextCourse);
        _students[sIdx] = _students[sIdx].copyWith(courses: updatedCourses);
      }
    });
    await _persistAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã chuẩn bị "${nextCourse.courseName}" cho ${student.fullName}')),
    );
  }

  Future<void> _togglePaid(Student student, CourseEnrollment course) async {
    setState(() {
      final sIdx = _students.indexWhere((s) => s.id == student.id);
      if (sIdx == -1) return;
      final list = List<CourseEnrollment>.from(_students[sIdx].courses);
      final cIdx = list.indexWhere((c) => c.id == course.id);
      if (cIdx != -1) {
        list[cIdx] = list[cIdx].copyWith(isPaid: !list[cIdx].isPaid);
        _students[sIdx] = _students[sIdx].copyWith(courses: list);
      }
    });
    await _persistAll();
  }

  Future<void> _handlePreserve(Student student, CourseEnrollment course) async {
    final updated = await showPreserveDialog(context, student, course);
    if (updated == null) return;
    _replaceCourse(student.id, updated);
  }

  Future<void> _handleResume(Student student, CourseEnrollment course) async {
    final updated = await showResumeDialog(context, student, course);
    if (updated == null) return;
    _replaceCourse(student.id, updated);
  }

  Future<void> _replaceCourse(String studentId, CourseEnrollment updated) async {
    setState(() {
      final sIdx = _students.indexWhere((s) => s.id == studentId);
      if (sIdx == -1) return;
      final list = List<CourseEnrollment>.from(_students[sIdx].courses);
      final cIdx = list.indexWhere((c) => c.id == updated.id);
      if (cIdx != -1) {
        list[cIdx] = updated;
        _students[sIdx] = _students[sIdx].copyWith(courses: list);
      }
    });
    await _persistAll();
  }

  Future<void> _applyHolidayBonus() async {
    final res = await showHolidayBonusDialog(context, _students);
    if (res == null) return;
    int affected = 0;
    setState(() {
      _students = _students.map((s) {
        final updatedCourses = s.courses.map((c) {
          final isTarget = c.status == CourseStatus.active &&
              (res.selectedCourseIds == null ||
                  res.selectedCourseIds!.contains(c.id));
          if (isTarget) {
            affected++;
            return c.addHolidayBonus(res.days);
          }
          return c;
        }).toList();
        return s.copyWith(courses: updatedCourses);
      }).toList();

      if (affected > 0) {
        _holidayLogs.insert(
          0,
          HolidayLog(
            id: 'hl_${DateTime.now().millisecondsSinceEpoch}',
            name: res.name,
            days: res.days,
            affectedCount: affected,
            appliedDate: DateTime.now(),
          ),
        );
      }
    });
    await _persistAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã cộng bù +${res.days} ngày (${res.name}) cho $affected khóa học'),
      ),
    );
  }

  Future<void> _deleteStudent(Student student) async {
    setState(() => _students.removeWhere((s) => s.id == student.id));
    await _persistAll();
  }

  Future<void> _editCenterNameDialog() async {
    final nameCtrl = TextEditingController(text: _settings.centerName);
    final subCtrl = TextEditingController(text: _settings.centerSubtitle);
    final saved = await showDialog<AppSettings>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tùy chỉnh tên trung tâm'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên trung tâm',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: subCtrl,
              decoration: const InputDecoration(
                labelText: 'Mô tả / Khẩu hiệu',
                border: OutlineInputBorder(),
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
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(
                ctx,
                _settings.copyWith(
                  centerName: nameCtrl.text.trim(),
                  centerSubtitle: subCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (saved == null) return;
    setState(() => _settings = saved);
    await _storage.saveSettings(saved);
    await NotificationService.instance.syncAll(_students, saved.centerName);
  }

  List<(Student, CourseEnrollment)> get _allEnrollments {
    final res = <(Student, CourseEnrollment)>[];
    for (final s in _students) {
      for (final c in s.courses) {
        res.add((s, c));
      }
    }
    return res;
  }

  @override
  Widget build(BuildContext context) {
    final all = _allEnrollments;
    final reminderList = all
        .where((e) => e.$2.isOverdue() || e.$2.isDueSoon() || !e.$2.isPaid)
        .toList();
    final preservedCount =
        all.where((e) => e.$2.status == CourseStatus.preserved).length;
    final paidRevenue = all
        .where((e) => e.$2.isPaid)
        .fold<double>(0, (sum, e) => sum + e.$2.tuitionFee);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _settings.centerName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              _settings.centerSubtitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cộng bù Lễ / Tết',
            onPressed: _applyHolidayBonus,
            icon: const Icon(Icons.event_available_outlined),
          ),
          IconButton(
            tooltip: 'Đổi tên trung tâm',
            onPressed: _editCenterNameDialog,
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tabIndex,
              children: [
                _buildDashboard(reminderList, preservedCount, paidRevenue),
                _buildStudentList(),
                _buildRemindersTab(reminderList),
                _buildSettingsTab(),
              ],
            ),
      floatingActionButton: _tabIndex < 2
          ? FloatingActionButton.extended(
              onPressed: () => _addOrEditStudent(),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Thêm học viên'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Tổng quan',
          ),
          const NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Học viên',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: reminderList.isNotEmpty,
              label: Text('${reminderList.length}'),
              child: const Icon(Icons.notifications_outlined),
            ),
            label: 'Lịch nhắc',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Cài đặt',
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard(
    List<(Student, CourseEnrollment)> reminderList,
    int preservedCount,
    double paidRevenue,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.indigo.shade50,
          child: ListTile(
            leading: const Icon(Icons.celebration, color: Colors.indigo),
            title: const Text(
              'Cộng bù ngày nghỉ Lễ / Tết',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text('Cộng bù 14 ngày Tết cho tất cả hoặc tùy chọn học viên'),
            trailing: FilledButton(
              onPressed: _applyHolidayBonus,
              child: const Text('Cộng bù'),
            ),
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.6,
          children: [
            _statCard('Tổng học viên', '${_students.length}', Colors.indigo),
            _statCard('Cần nhắc / Chưa nộp', '${reminderList.length}', Colors.orange),
            _statCard('Khóa bảo lưu', '$preservedCount', Colors.blue),
            _statCard('Đã thu học phí', _currency.format(paidRevenue), Colors.teal),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Cần nhắc học phí & khóa tiếp theo (${reminderList.length})',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...reminderList.map((e) => _buildCourseCard(e.$1, e.$2)),
      ],
    );
  }

  Widget _statCard(String title, String value, Color color) {
    return Card(
      elevation: 0,
      color: color.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(title, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentList() {
    final filtered = _students.where((s) {
      final q = _searchQuery.toLowerCase();
      final matchText = q.isEmpty ||
          s.fullName.toLowerCase().contains(q) ||
          s.courses.any((c) => c.courseName.toLowerCase().contains(q));
      if (!matchText) return false;
      if (_statusFilter == 'unpaid') return s.courses.any((c) => !c.isPaid);
      if (_statusFilter == 'preserved') {
        return s.courses.any((c) => c.status == CourseStatus.preserved);
      }
      if (_statusFilter == 'group') return s.isGroup;
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Tìm học viên hoặc khóa học...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Tất cả'),
                selected: _statusFilter == 'all',
                onSelected: (_) => setState(() => _statusFilter = 'all'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Chưa nộp HP'),
                selected: _statusFilter == 'unpaid',
                onSelected: (_) => setState(() => _statusFilter = 'unpaid'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Bảo lưu'),
                selected: _statusFilter == 'preserved',
                onSelected: (_) => setState(() => _statusFilter = 'preserved'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Nhóm / Gia đình'),
                selected: _statusFilter == 'group',
                onSelected: (_) => setState(() => _statusFilter = 'group'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            itemCount: filtered.length,
            itemBuilder: (_, i) {
              final s = filtered[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${s.fullName}${s.isGroup ? ' [${s.groupName}]' : ''} (${s.courses.length} khóa)',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => _addOrEditStudent(s),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                          ),
                          IconButton(
                            onPressed: () => _deleteStudent(s),
                            icon: const Icon(Icons.delete_outline,
                                size: 20, color: Colors.red),
                          ),
                        ],
                      ),
                      ...s.courses.map((c) => _buildCourseCard(s, c, nested: true)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCourseCard(
    Student s,
    CourseEnrollment c, {
    bool nested = false,
  }) {
    final period = '${_df.format(c.startDate)} - ${_df.format(c.endDate)}';
    final card = Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.status == CourseStatus.completed
            ? Colors.grey.shade100
            : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!nested)
            Text(
              s.fullName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          Text(
            '${c.courseName} • ${_currency.format(c.tuitionFee)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Hạn học phí: $period${c.holidayBonusDays > 0 ? ' (+${c.holidayBonusDays} ngày lễ/Tết)' : ''}',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ActionChip(
                avatar: Icon(
                  c.isPaid ? Icons.check_circle : Icons.error_outline,
                  size: 16,
                  color: c.isPaid ? Colors.green : Colors.red,
                ),
                label: Text(c.isPaid ? 'Đã nộp HP' : 'Chưa nộp HP'),
                onPressed: () => _togglePaid(s, c),
              ),
              OutlinedButton.icon(
                onPressed: () => InvoicePdfService.showPrintSheet(
                  context: context,
                  centerName: _settings.centerName,
                  centerSubtitle: _settings.centerSubtitle,
                  student: s,
                  course: c,
                ),
                icon: const Icon(Icons.print_outlined, size: 16),
                label: const Text('In hóa đơn'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final updatedPhone = await showZaloReminderDialog(
                    context: context,
                    centerName: _settings.centerName,
                    student: s,
                    course: c,
                  );
                  if (updatedPhone != null && updatedPhone != s.phone) {
                    setState(() {
                      final idx = _students.indexWhere((x) => x.id == s.id);
                      if (idx != -1) {
                        _students[idx] = _students[idx].copyWith(phone: updatedPhone);
                      }
                    });
                    await _persistAll();
                  }
                },
                icon: const Icon(Icons.chat_bubble_outline, size: 16),
                label: const Text('Nhắn Zalo'),
              ),
              if (c.status == CourseStatus.active) ...[
                OutlinedButton(
                  onPressed: () => _handlePreserve(s, c),
                  child: const Text('Bảo lưu'),
                ),
                FilledButton.tonal(
                  onPressed: () => _prepareNextCourse(s, c),
                  child: const Text('+ Khóa tiếp theo'),
                ),
              ] else if (c.status == CourseStatus.preserved) ...[
                FilledButton(
                  onPressed: () => _handleResume(s, c),
                  child: Text('Học lại (Còn ${c.preservedDays} ngày)'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
    return nested ? card : Card(margin: const EdgeInsets.only(bottom: 8), child: card);
  }

  Widget _buildRemindersTab(List<(Student, CourseEnrollment)> reminderList) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: reminderList.isEmpty
          ? [const Center(child: Text('Không có khóa học nào cần nhắc.'))]
          : reminderList.map((e) => _buildCourseCard(e.$1, e.$2)).toList(),
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: Text(_settings.centerName),
            subtitle: Text(_settings.centerSubtitle),
            trailing: const Icon(Icons.edit),
            onTap: _editCenterNameDialog,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Lịch sử cộng bù Lễ / Tết (${_holidayLogs.length})',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        ..._holidayLogs.map(
          (l) => ListTile(
            leading: const Icon(Icons.celebration_outlined),
            title: Text('${l.name} (+${l.days} ngày)'),
            subtitle: Text('${_df.format(l.appliedDate)} • ${l.affectedCount} khóa học'),
          ),
        ),
      ],
    );
  }
}
