import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../models/student.dart';
import '../services/custom_export_service.dart';
import '../services/google_sync_service.dart';
import '../services/import_service.dart';
import '../services/invoice_pdf_service.dart';
import '../services/notification_service.dart';
import '../services/report_backup_service.dart';
import '../services/storage_service.dart';
import '../services/vietqr_service.dart';
import '../widgets/preserve_resume_dialogs.dart';
import '../widgets/student_form_sheet.dart';
import '../widgets/zalo_reminder_dialog.dart';
import '../widgets/custom_export_sheet.dart';
import 'concert_scoring_screen.dart';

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
  List<PaymentTransaction> _paymentHistory = [];
  List<RecitalItem> _recitalItems = [];
  Map<String, dynamic>? _concertScores;
  final Set<String> _expandedCourseHistoryIds = {};
  Map<String, dynamic> _parentLoginStats = {};
  List<Map<String, dynamic>> _parentLoginLogs = [];
  List<Map<String, dynamic>> _parentRequests = [];
  bool _hasPendingSync = false;
  int _syncVersion = 0;
  String _syncStatus = 'disconnected'; // disconnected | connected | error
  int _tabIndex = 0;
  String _searchQuery = '';
  String _statusFilter = 'all';
  String _selectedDay = _todayCode();
  bool _loading = true;

  static const _weekDays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  static String _todayCode() {
    const map = {1: 'T2', 2: 'T3', 3: 'T4', 4: 'T5', 5: 'T6', 6: 'T7', 7: 'CN'};
    return map[DateTime.now().weekday] ?? 'T2';
  }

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
      final history = await _storage.loadPaymentHistory();
      final recitalItems = await _storage.loadRecitalItems();
      final concertScores = await _storage.loadConcertScores();
      final ver = await _storage.loadSyncVersion();
      final pReqs = await _storage.loadParentRequests();
      final pending = await _storage.loadPendingSync();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _students = students;
        _holidayLogs = logs;
        _paymentHistory = history;
        _recitalItems = recitalItems;
        _concertScores = concertScores;
        _syncVersion = ver;
        _parentRequests = pReqs;
        _hasPendingSync = pending;
        _loading = false;
      });
      NotificationService.instance
          .syncAll(students, settings.centerName)
          .catchError((_) {});
      if (settings.hasGoogleSync) {
        if (pending) {
          _pushToGoogle(silent: true);
        } else {
          _verifyAndPullGoogle(silent: true);
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _persistAll({bool pushCloud = true}) async {
    final savedOk = await _storage.saveStudents(_students);
    if (!savedOk && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('⚠️ Cảnh báo: Bộ nhớ máy đầy hoặc lỗi lưu! Hãy sao lưu JSON hoặc đồng bộ Google ngay.'),
        ),
      );
    }
    await _storage.saveHolidayLogs(_holidayLogs);
    await _storage.savePaymentHistory(_paymentHistory);
    await _storage.saveRecitalItems(_recitalItems);
    await _storage.saveSettings(_settings);
    NotificationService.instance
        .syncAll(_students, _settings.centerName)
        .catchError((_) {});
    if (pushCloud && _settings.hasGoogleSync) {
      await _pushToGoogle(silent: true);
    }
  }

  Future<void> _verifyAndPullGoogle({bool silent = false}) async {
    final ping = await GoogleSyncService.pingGoogle(_settings);
    if (!mounted) return;
    setState(() => _syncStatus = ping.ok ? 'connected' : 'error');
    if (ping.ok && ping.syncVersion > _syncVersion) {
      await _pullFromGoogle(silent: silent);
    }
  }

  Future<void> _pushToGoogle({bool silent = false, bool force = false}) async {
    if (!silent) _snack('Đang đẩy dữ liệu lên Google...');
    final res = await GoogleSyncService.pushToGoogle(
      settings: _settings,
      students: _students,
      holidayLogs: _holidayLogs,
      paymentHistory: _paymentHistory,
      recitalItems: _recitalItems,
      concertScores: _concertScores,
      baseVersion: _syncVersion,
      force: force,
    );
    if (!mounted) return;
    if (res.ok) {
      setState(() {
        _syncVersion = res.syncVersion;
        _syncStatus = 'connected';
        _hasPendingSync = false;
        if (res.parentRequests != null) _parentRequests = res.parentRequests!;
      });
      await _storage.saveSyncVersion(_syncVersion);
      await _storage.savePendingSync(false);
      if (res.parentRequests != null) {
        await _storage.saveParentRequests(res.parentRequests!);
      }
      if (!silent) _snack(res.message);
    } else if (res.conflict) {
      setState(() => _syncStatus = 'connected');
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Phát hiện bản mới hơn trên Google'),
          content: Text(res.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'pull'),
              child: const Text('Tải bản mới từ Google'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, 'force'),
              child: const Text('Ghi đè lên Google'),
            ),
          ],
        ),
      );
      if (action == 'pull') {
        await _pullFromGoogle();
      } else if (action == 'force') {
        await _pushToGoogle(silent: false, force: true);
      }
    } else {
      setState(() {
        _syncStatus = 'error';
        _hasPendingSync = true;
      });
      await _storage.savePendingSync(true);
      if (!silent) _snack('${res.message} (Đã lưu hàng đợi, sẽ tự đẩy lại khi có mạng)');
    }
  }

  Future<void> _pullFromGoogle({bool silent = false}) async {
    if (!silent) _snack('Đang tải dữ liệu từ Google...');
    final res = await GoogleSyncService.pullFromGoogle(settings: _settings);
    if (!mounted) return;
    if (res.ok && res.students != null) {
      setState(() {
        if (res.settings != null) _settings = res.settings!;
        _students = res.students!;
        if (res.holidayLogs != null) _holidayLogs = res.holidayLogs!;
        if (res.paymentHistory != null) _paymentHistory = res.paymentHistory!;
        if (res.recitalItems != null) _recitalItems = res.recitalItems!;
        if (res.concertScores != null) _concertScores = res.concertScores;
      if (res.parentLoginStats != null) _parentLoginStats = res.parentLoginStats!;
      if (res.parentLoginLogs != null) _parentLoginLogs = res.parentLoginLogs!;
      if (res.parentRequests != null) {
        _parentRequests = res.parentRequests!;
        _storage.saveParentRequests(res.parentRequests!);
      }
        _syncVersion = res.syncVersion;
        _syncStatus = 'connected';
      });
      await _storage.saveSettings(_settings);
      await _storage.saveStudents(_students);
      await _storage.saveHolidayLogs(_holidayLogs);
      await _storage.savePaymentHistory(_paymentHistory);
      await _storage.saveRecitalItems(_recitalItems);
      if (_concertScores != null) {
        await _storage.saveConcertScores(_concertScores!);
      }
      await _storage.saveSyncVersion(_syncVersion);
      if (!silent) _snack(res.message);
    } else {
      setState(() => _syncStatus = res.ok ? 'connected' : 'error');
      if (!silent) _snack(res.message);
    }
  }

  String _memberRecitalFallback(String groupRecital, String memberName) {
    if (groupRecital.isEmpty || memberName.isEmpty) return '';
    final low = memberName.trim().toLowerCase();
    for (final part in groupRecital.split(RegExp(r'[•;\n]+'))) {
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

  void _openAllParentLogsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, ctrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.visibility, color: Color(0xFF2563EB)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Toàn bộ lịch sử phụ huynh đăng nhập (${_parentLoginLogs.length})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _parentLoginLogs.isEmpty
                  ? const Center(child: Text('Chưa có lượt đăng nhập nào.'))
                  : ListView.builder(
                      controller: ctrl,
                      padding: const EdgeInsets.all(12),
                      itemCount: _parentLoginLogs.length,
                      itemBuilder: (_, i) {
                        final l = _parentLoginLogs[i];
                        final rawPhone = (l['phone'] ?? '').toString();
                        final dispPhone = (rawPhone.length == 9 && !rawPhone.startsWith('0'))
                            ? '0$rawPhone'
                            : rawPhone;
                        return Card(
                          child: ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              radius: 14,
                              backgroundColor: const Color(0xFFDBEAFE),
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8)),
                              ),
                            ),
                            title: Text(
                              '${l['studentName'] ?? ''}${(l['parentName'] ?? '').toString().isNotEmpty ? ' (${l['parentName']})' : ''}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            subtitle: Text(
                              '📱 $dispPhone • ${l['device'] ?? ''}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            trailing: Text(
                              '${l['at'] ?? ''}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openConcertScoring() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ConcertScoringScreen(
          settings: _settings,
          initialConcertScores: _concertScores,
          onSave: (scores, {bool pushCloud = true}) async {
            if (mounted) {
              setState(() => _concertScores = scores);
            } else {
              _concertScores = scores;
            }
            await _storage.saveConcertScores(scores);
            if (pushCloud && _settings.hasGoogleSync) {
              await _pushToGoogle(silent: true);
            }
          },
        ),
      ),
    );
  }

  Future<void> _editEventDialog() async {
    bool enabled = _settings.eventEnabled;
    final titleCtrl = TextEditingController(text: _settings.eventTitle);
    final locCtrl = TextEditingController(text: _settings.eventLocation);
    final detailsCtrl = TextEditingController(text: _settings.eventDetails);
    final sponsorCtrl = TextEditingController(text: _settings.eventSponsorNote);
    bool sponsorNoteEnabled = _settings.eventSponsorNoteEnabled;
    bool sponsorsEnabled = _settings.eventSponsorsEnabled;
    final galleryTitleCtrl = TextEditingController(text: _settings.eventGalleryTitle);
    final galleryUrlCtrl = TextEditingController(text: _settings.eventGalleryDriveUrl);
    String portalTheme = _settings.portalTheme;
    final sponsors = List<Map<String, dynamic>>.from(
      _settings.eventSponsors.map((e) => Map<String, dynamic>.from(e)),
    );
    int editingSponsorIdx = -1;
    final spNameCtrl = TextEditingController();
    final spAmtCtrl = TextEditingController();
    final spGiftCtrl = TextEditingController();
    String imgData = _settings.eventImage;
    DateTime pickedDate = DateTime.now().add(const Duration(days: 14));
    TimeOfDay pickedTime = const TimeOfDay(hour: 18, minute: 0);
    if (_settings.eventDate.isNotEmpty) {
      final parsed = DateTime.tryParse(_settings.eventDate);
      if (parsed != null) {
        pickedDate = parsed;
        pickedTime = TimeOfDay(hour: parsed.hour, minute: parsed.minute);
      }
    }

    final saved = await showDialog<AppSettings>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          title: const Text('🎉 Sự kiện & Đếm ngược'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Hiển thị trên Cổng Phụ Huynh'),
                  value: enabled,
                  onChanged: (v) => setDState(() => enabled = v),
                ),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: const Color(0xFFEDE9FE),
                      backgroundImage: imgData.isNotEmpty
                          ? MemoryImage(base64Decode(imgData.contains(',') ? imgData.split(',').last : imgData))
                          : null,
                      child: imgData.isEmpty ? const Text('🎉', style: TextStyle(fontSize: 20)) : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              try {
                                final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                                if (res == null || res.files.isEmpty || res.files.first.bytes == null) return;
                                final codec = await ui.instantiateImageCodec(res.files.first.bytes!, targetWidth: 320);
                                final frame = await codec.getNextFrame();
                                final bd = await frame.image.toByteData(format: ui.ImageByteFormat.png);
                                if (bd != null) {
                                  setDState(() => imgData = 'data:image/png;base64,${base64Encode(bd.buffer.asUint8List())}');
                                }
                              } catch (_) {}
                            },
                            icon: const Icon(Icons.photo, size: 16),
                            label: const Text('Ảnh sự kiện', style: TextStyle(fontSize: 12)),
                          ),
                          if (imgData.isNotEmpty)
                            TextButton(
                              onPressed: () => setDState(() => imgData = ''),
                              child: const Text('Xóa ảnh', style: TextStyle(fontSize: 12)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên sự kiện *',
                    hintText: 'VD: Đêm Nhạc Tài Năng Nhí 2026',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: pickedDate,
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2035),
                          );
                          if (d != null) setDState(() => pickedDate = d);
                        },
                        icon: const Icon(Icons.calendar_today, size: 15),
                        label: Text(DateFormat('dd/MM/yyyy').format(pickedDate), style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(
                            context: ctx,
                            initialTime: pickedTime,
                            builder: (c, child) => MediaQuery(
                              data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
                              child: child!,
                            ),
                          );
                          if (t != null) setDState(() => pickedTime = t);
                        },
                        icon: const Icon(Icons.access_time, size: 15),
                        label: Text(
                          '${pickedTime.hour.toString().padLeft(2, '0')}:${pickedTime.minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Địa điểm (tùy chọn)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: detailsCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: '📋 Chi tiết chương trình',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: sponsorNoteEnabled,
                  onChanged: (v) => setDState(() => sponsorNoteEnabled = v),
                  title: const Text(
                    '💝 Hiện hộp Lời kêu gọi / Lời cảm ơn trên Cổng PH',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                TextField(
                  controller: sponsorCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Lời kêu gọi ủng hộ / Lời cảm ơn sau chương trình',
                    hintText: 'Để trống hoặc tắt công tắc trên để ẩn trên Cổng PH',
                    border: OutlineInputBorder(),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => setDState(() {
                      sponsorNoteEnabled = true;
                      sponsorCtrl.text =
                          '💐 Hùng Music Academy xin chân thành cảm ơn Quý phụ huynh đã luôn đồng hành, ủng hộ và cổ vũ nhiệt tình cho các bé trong chương trình SPRING TIME – MINI CONCERT 2027! Chúc các em luôn giữ vững niềm đam mê âm nhạc.';
                    }),
                    icon: const Icon(Icons.favorite_outline, size: 14, color: Colors.pink),
                    label: const Text(
                      '💐 Chèn mẫu lời cảm ơn sau CT',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: galleryTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: '📸 Tiêu đề Kho Ảnh Sự Kiện (Cổng PH)',
                    hintText: 'VD: Kho Ảnh & Video Sự Kiện 2026',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: galleryUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: '📂 Link thư mục Ảnh/Video Sự Kiện trên Google Drive',
                    hintText: 'https://drive.google.com/drive/folders/...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: ['none', 'winter', 'spring'].contains(portalTheme) ? portalTheme : 'none',
                  decoration: const InputDecoration(
                    labelText: '🎨 Hiệu ứng mùa Cổng Phụ Huynh',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'none', child: Text('Mặc định')),
                    DropdownMenuItem(value: 'winter', child: Text('🎅 Mùa Đông – Noel & Tuyết rơi')),
                    DropdownMenuItem(value: 'spring', child: Text('🌸 Mùa Xuân – Hoa mai & Hoa đào')),
                  ],
                  onChanged: (v) => setDState(() => portalTheme = v ?? 'none'),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: sponsorsEnabled,
                  onChanged: (v) => setDState(() => sponsorsEnabled = v),
                  title: const Text(
                    '🏆 Hiện Bảng Vàng ủng hộ trên Cổng PH',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '🏆 Bảng Vàng ủng hộ (${sponsors.length} phụ huynh)',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                      ),
                    ),
                    if (sponsors.isNotEmpty)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: ctx,
                            builder: (c2) => AlertDialog(
                              title: const Text('Xóa hết danh sách?'),
                              content: Text(
                                'Bạn có chắc chắn muốn xóa toàn bộ ${sponsors.length} phụ huynh trong danh sách ủng hộ không?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(c2, false),
                                  child: const Text('Hủy'),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(backgroundColor: Colors.red),
                                  onPressed: () => Navigator.pop(c2, true),
                                  child: const Text('Xóa hết'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            setDState(() {
                              sponsors.clear();
                              editingSponsorIdx = -1;
                              spNameCtrl.clear();
                              spAmtCtrl.clear();
                              spGiftCtrl.clear();
                            });
                          }
                        },
                        icon: const Icon(Icons.delete_sweep_outlined, size: 15),
                        label: const Text('Xóa hết', style: TextStyle(fontSize: 11.5)),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: spNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên phụ huynh ủng hộ',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: spAmtCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Số tiền (VNĐ)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: spGiftCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Quà tặng / Ghi chú',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (editingSponsorIdx >= 0) ...[
                      TextButton(
                        onPressed: () => setDState(() {
                          editingSponsorIdx = -1;
                          spNameCtrl.clear();
                          spAmtCtrl.clear();
                          spGiftCtrl.clear();
                        }),
                        child: const Text('Hủy sửa', style: TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 4),
                    ],
                    FilledButton.tonalIcon(
                      onPressed: () {
                        final nm = spNameCtrl.text.trim();
                        if (nm.isEmpty) return;
                        final amt = int.tryParse(spAmtCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                        setDState(() {
                          if (editingSponsorIdx >= 0 && editingSponsorIdx < sponsors.length) {
                            sponsors[editingSponsorIdx] = {
                              ...sponsors[editingSponsorIdx],
                              'name': nm,
                              'amount': amt,
                              'giftNote': spGiftCtrl.text.trim(),
                            };
                            editingSponsorIdx = -1;
                          } else {
                            sponsors.add({
                              'id': 'sp_${DateTime.now().millisecondsSinceEpoch}',
                              'name': nm,
                              'amount': amt,
                              'giftNote': spGiftCtrl.text.trim(),
                            });
                          }
                          spNameCtrl.clear();
                          spAmtCtrl.clear();
                          spGiftCtrl.clear();
                        });
                      },
                      icon: Icon(editingSponsorIdx >= 0 ? Icons.save_outlined : Icons.add, size: 15),
                      label: Text(
                        editingSponsorIdx >= 0 ? 'Lưu thay đổi' : 'Thêm ủng hộ',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                ...sponsors.asMap().entries.map(
                      (entry) {
                        final idx = entry.key;
                        final sp = entry.value;
                        final isEditing = editingSponsorIdx == idx;
                        return Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isEditing ? Colors.indigo.shade50 : Colors.amber.shade50.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isEditing ? Colors.indigo.shade300 : Colors.amber.shade200,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${idx + 1}. ${sp['name'] ?? ''}',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                    if (((sp['amount'] as num?) ?? 0) > 0 ||
                                        (sp['giftNote'] ?? '').toString().isNotEmpty)
                                      Text(
                                        [
                                          if (((sp['amount'] as num?) ?? 0) > 0)
                                            '${NumberFormat('#,###', 'vi_VN').format(sp['amount'])} đ',
                                          if ((sp['giftNote'] ?? '').toString().isNotEmpty)
                                            '${sp['giftNote']}',
                                        ].join(' • '),
                                        style: const TextStyle(fontSize: 11, color: Colors.black54),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                tooltip: 'Chuyển lên',
                                icon: const Icon(Icons.arrow_upward, size: 15),
                                onPressed: idx > 0
                                    ? () => setDState(() {
                                          final tmp = sponsors[idx - 1];
                                          sponsors[idx - 1] = sponsors[idx];
                                          sponsors[idx] = tmp;
                                          if (editingSponsorIdx == idx) {
                                            editingSponsorIdx = idx - 1;
                                          } else if (editingSponsorIdx == idx - 1) {
                                            editingSponsorIdx = idx;
                                          }
                                        })
                                    : null,
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                tooltip: 'Chuyển xuống',
                                icon: const Icon(Icons.arrow_downward, size: 15),
                                onPressed: idx < sponsors.length - 1
                                    ? () => setDState(() {
                                          final tmp = sponsors[idx + 1];
                                          sponsors[idx + 1] = sponsors[idx];
                                          sponsors[idx] = tmp;
                                          if (editingSponsorIdx == idx) {
                                            editingSponsorIdx = idx + 1;
                                          } else if (editingSponsorIdx == idx + 1) {
                                            editingSponsorIdx = idx;
                                          }
                                        })
                                    : null,
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                tooltip: 'Chỉnh sửa',
                                icon: const Icon(Icons.edit_outlined, size: 15, color: Colors.indigo),
                                onPressed: () => setDState(() {
                                  editingSponsorIdx = idx;
                                  spNameCtrl.text = (sp['name'] ?? '').toString();
                                  final a = ((sp['amount'] as num?) ?? 0).toInt();
                                  spAmtCtrl.text = a > 0 ? '$a' : '';
                                  spGiftCtrl.text = (sp['giftNote'] ?? '').toString();
                                }),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                tooltip: 'Xóa',
                                icon: const Icon(Icons.close, size: 15, color: Colors.red),
                                onPressed: () => setDState(() {
                                  sponsors.removeAt(idx);
                                  if (editingSponsorIdx == idx) {
                                    editingSponsorIdx = -1;
                                    spNameCtrl.clear();
                                    spAmtCtrl.clear();
                                    spGiftCtrl.clear();
                                  } else if (editingSponsorIdx > idx) {
                                    editingSponsorIdx--;
                                  }
                                }),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(
              onPressed: () {
                final pendingName = spNameCtrl.text.trim();
                if (pendingName.isNotEmpty) {
                  final pendingAmt = int.tryParse(spAmtCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                  if (editingSponsorIdx >= 0 && editingSponsorIdx < sponsors.length) {
                    sponsors[editingSponsorIdx] = {
                      ...sponsors[editingSponsorIdx],
                      'name': pendingName,
                      'amount': pendingAmt,
                      'giftNote': spGiftCtrl.text.trim(),
                    };
                  } else {
                    sponsors.add({
                      'id': 'sp_${DateTime.now().millisecondsSinceEpoch}',
                      'name': pendingName,
                      'amount': pendingAmt,
                      'giftNote': spGiftCtrl.text.trim(),
                    });
                  }
                }
                final iso = '${DateFormat('yyyy-MM-dd').format(pickedDate)}T${pickedTime.hour.toString().padLeft(2, '0')}:${pickedTime.minute.toString().padLeft(2, '0')}';
                Navigator.pop(
                  ctx,
                  _settings.copyWith(
                    eventEnabled: enabled,
                    eventTitle: titleCtrl.text.trim(),
                    eventDate: iso,
                    eventLocation: locCtrl.text.trim(),
                    eventImage: imgData,
                    eventDetails: detailsCtrl.text.trim(),
                    eventGalleryTitle: galleryTitleCtrl.text.trim().isEmpty ? 'Kho Ảnh & Video Sự Kiện' : galleryTitleCtrl.text.trim(),
                    eventGalleryDriveUrl: galleryUrlCtrl.text.trim(),
                    eventSponsorNote: sponsorCtrl.text.trim(),
                    eventSponsorNoteEnabled: sponsorNoteEnabled,
                    eventSponsorsEnabled: sponsorsEnabled,
                    portalTheme: portalTheme,
                    eventSponsors: List<Map<String, dynamic>>.from(sponsors),
                  ),
                );
              },
              child: const Text('Lưu & Đồng bộ'),
            ),
          ],
        ),
      ),
    );
    if (saved != null) {
      setState(() => _settings = saved);
      await _storage.saveSettings(saved);
      await _persistAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(saved.eventEnabled ? 'Đã lưu sự kiện & đồng bộ Cổng Phụ Huynh!' : 'Đã ẩn sự kiện.')),
        );
      }
    }
  }

  Future<void> _editGoogleSyncDialog() async {
    final urlCtrl = TextEditingController(text: _settings.googleSyncUrl);
    final keyCtrl = TextEditingController(text: _settings.googleSyncKey);
    final portalUrlCtrl = TextEditingController(text: _settings.parentPortalUrl);
    final saved = await showDialog<AppSettings>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đồng bộ 2 chiều Google Sheets'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Dán URL Google Apps Script Web App giống nhau trên cả Web App và Android để mọi thay đổi tự động đồng bộ lên Google Sheets.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'URL Google Apps Script (https://script.google.com/...)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: keyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Mã bảo mật (Sync Key)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: portalUrlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Link Cổng Phụ Huynh (GitHub Pages công khai)',
                  hintText: 'https://tenban.github.io/Cong-Phu-Huynh/',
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
              _settings.copyWith(
                googleSyncUrl: urlCtrl.text.trim(),
                googleSyncKey: keyCtrl.text.trim(),
                parentPortalUrl: portalUrlCtrl.text.trim(),
              ),
            ),
            child: const Text('Lưu & Kết nối'),
          ),
        ],
      ),
    );
    if (saved == null) return;
    setState(() => _settings = saved);
    await _storage.saveSettings(saved);
    if (saved.hasGoogleSync) {
      await _pushToGoogle();
    } else {
      _snack('Đã lưu cấu hình đồng bộ.');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _addOrEditStudent([Student? existing]) async {
    final result = await showModalBottomSheet<Student>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => StudentFormSheet(
        existing: existing,
        defaultReminderDays: _settings.defaultReminderDays,
        availableSingleStudents: _students
            .where((s) => !s.isGroup && !s.isDropped && s.id != existing?.id)
            .toList(),
        onMergedStudent: (mergedId) {
          setState(() => _students.removeWhere((s) => s.id == mergedId));
        },
      ),
    );
    if (result == null) return;
    if (existing != null) {
      final okSave = await _showConfirmDialog(
        title: 'Xác nhận lưu thay đổi',
        message: 'Bạn có chắc chắn muốn lưu thay đổi thông tin của học viên "${result.fullName}" không?',
        cancelText: 'Quay lại',
        confirmText: 'Xác nhận lưu',
      );
      if (!okSave) return;
    }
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

  Future<bool> _showConfirmDialog({
    required String title,
    required String message,
    String confirmText = 'Xác nhận',
    String cancelText = 'Hủy',
    bool danger = false,
    bool alertOnly = false,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        content: Text(message, style: const TextStyle(fontSize: 13.5, height: 1.45)),
        actions: [
          if (!alertOnly)
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(cancelText),
            ),
          FilledButton(
            style: danger ? FilledButton.styleFrom(backgroundColor: Colors.red) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmText),
          ),
        ],
      ),
    );
    return res == true;
  }

  void _showStudentDetailSheet(Student s) {
    final genderLabel = s.isGroup
        ? (s.groupName.isNotEmpty ? s.groupName : 'Nhóm gia đình')
        : (s.gender == 'male' ? 'Nam' : 'Nữ');
    final birthLabel = s.birthDate.isNotEmpty
        ? s.birthDate.split('-').reversed.join('/')
        : 'Chưa cập nhật';
    final schedLabel = s.scheduleDays.isNotEmpty
        ? '${s.scheduleDays.join(", ")}${s.scheduleSlot.isNotEmpty ? " • ${s.scheduleSlot}" : ""}'
        : 'Chưa xếp lịch';
    final txList =
        _paymentHistory.where((t) => t.studentName == s.fullName).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                _buildAvatar(s),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.fullName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          _buildStars(s.starRating),
                          const SizedBox(width: 8),
                          Text(
                            genderLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.indigo.shade700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _addOrEditStudent(s);
                  },
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('Sửa'),
                ),
              ],
            ),
            const Divider(height: 24),
            if (s.isGroup && s.memberProfiles.isNotEmpty) ...[
              const Text(
                'Thành viên trong nhóm',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.deepPurple),
              ),
              const SizedBox(height: 6),
              ...s.memberProfiles.map((mp) {
                final details = <String>[
                  mp.gender == 'male' ? 'Nam' : 'Nữ',
                  if (mp.birthDate.isNotEmpty) 'Sinh ${mp.birthDate.split("-").reversed.join("/")}',
                  if (mp.level.isNotEmpty) 'Trình độ: ${mp.level}',
                  if (mp.progressNote.isNotEmpty) 'Đang học: ${mp.progressNote}',
                  if (mp.recitalPiece.isNotEmpty) '🎤 Bài diễn: ${mp.recitalPiece}',
                  if (mp.teacherComment.isNotEmpty) '💬 Nhận xét: ${mp.teacherComment}',
                ];
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  color: Colors.deepPurple.shade50.withOpacity(0.45),
                  elevation: 0,
                  child: ListTile(
                    dense: true,
                    leading: _buildMemberAvatar(mp, radius: 18),
                    title: Text(mp.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                    subtitle: Text(details.join(' • '), style: const TextStyle(fontSize: 12)),
                  ),
                );
              }),
              const Divider(height: 20),
            ],
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cake_outlined),
              title: const Text('Ngày sinh'),
              trailing: Text(birthLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone_outlined),
              title: const Text('Phụ huynh / SĐT'),
              trailing: Text(
                [if (s.parentName.isNotEmpty) s.parentName, if (s.phone.isNotEmpty) s.phone].isNotEmpty ? [if (s.parentName.isNotEmpty) s.parentName, if (s.phone.isNotEmpty) s.phone].join(' • ') : 'Chưa cập nhật',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Builder(
              builder: (_) {
                final phoneList = s.phone
                    .split(RegExp(r'[,;/|\n]+'))
                    .map((p) {
                      var d = p.replaceAll(RegExp(r'\D'), '');
                      if (d.startsWith('84') && d.length >= 11) d = '0${d.substring(2)}';
                      return d;
                    })
                    .where((d) => d.length >= 8)
                    .toList();
                final cleanP = phoneList.isNotEmpty ? phoneList.first : '';
                int loginCount = 0;
                String lastLoginAt = '';
                for (final ph in phoneList) {
                  final noZero = ph.startsWith('0') ? ph.substring(1) : ph;
                  final st = (_parentLoginStats[ph] ?? _parentLoginStats[noZero]) as Map<String, dynamic>?;
                  if (st != null) {
                    loginCount += (st['count'] as int?) ?? 0;
                    final la = (st['lastAt'] as String?) ?? '';
                    if (la.isNotEmpty && la.compareTo(lastLoginAt) > 0) lastLoginAt = la;
                  }
                }
                final effPin = s.parentPin.trim().isNotEmpty
                    ? s.parentPin.trim()
                    : (cleanP.length >= 4 ? cleanP.substring(cleanP.length - 4) : '');
                if (cleanP.isEmpty) return const SizedBox.shrink();
                return Container(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Cổng Phụ Huynh (SĐT + PIN)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                              color: Color(0xFF1E3A8A),
                            ),
                          ),
                          Text(
                            'PIN: $effPin',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        loginCount > 0
                            ? '👁️ Phụ huynh đã đăng nhập $loginCount lần (gần nhất: $lastLoginAt)'
                            : 'Chưa có lượt đăng nhập Cổng PH (kéo đồng bộ Google để cập nhật)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: loginCount > 0 ? FontWeight.w600 : FontWeight.normal,
                          color: loginCount > 0 ? const Color(0xFF047857) : Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            final portalUrl = _settings.parentPortalUrl.trim();
                            final apiUrl = _settings.googleSyncUrl.trim();
                            var linkLine = '';
                            if (portalUrl.isNotEmpty) {
                              final sep = portalUrl.contains('?') ? '&' : '?';
                              final qp = <String>[
                                'p=${Uri.encodeComponent(cleanP)}',
                                'pin=${Uri.encodeComponent(effPin)}',
                              ].join('&');
                              linkLine = '\n🔗 Link xem nhanh 1 chạm: $portalUrl$sep$qp';
                            }
                            final msg =
                                'Chào ${s.parentName.isNotEmpty ? s.parentName : 'quý phụ huynh'}, ${_settings.centerName} gửi thông tin Cổng Phụ Huynh để theo dõi lịch học, tiến độ và học phí của em ${s.fullName}:$linkLine\n📱 Số điện thoại đăng nhập: ${s.phone}\n🔑 Mã PIN tra cứu: $effPin\nPhụ huynh chỉ cần bấm vào link (hoặc nhập SĐT + Mã PIN) là xem được ngay trên điện thoại ạ!';
                            Share.share(msg, subject: 'Cổng Phụ Huynh - ${s.fullName}');
                          },
                          icon: const Icon(Icons.send, size: 16),
                          label: const Text('Gửi Cổng Phụ Huynh (Zalo)'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_outlined),
              title: const Text('Lịch học'),
              trailing: Text(schedLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_repeat_outlined),
              title: const Text('Buổi nghỉ / Nợ học bù'),
              trailing: Text(
                s.owedMakeupCount > 0
                    ? 'Còn nợ ${s.owedMakeupCount} buổi bù'
                    : 'Đầy đủ (0 nợ bù)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: s.owedMakeupCount > 0 ? Colors.deepOrange : Colors.green,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDFA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF99F6E4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Theo dõi bài học & Dự thi cuối năm',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Color(0xFF115E59),
                        ),
                      ),
                      if (s.level.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0E7FF),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '🎓 ${s.level}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF3730A3),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (s.isGroup && s.memberProfiles.isNotEmpty) ...[
                    ...s.memberProfiles.map(
                      (m) => Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFCCFBF1)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m.name}${m.level.isNotEmpty ? '  •  🎓 ${m.level}' : ''}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                            ),
                            Text(
                              '🎹 Bài đang học: ${m.progressNote.isNotEmpty ? m.progressNote : 'Chưa cập nhật'}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            Text(
                              '🏆 Dự thi cuối năm: ${(m.recitalPiece.isNotEmpty ? m.recitalPiece : _memberRecitalFallback(s.recitalPiece, m.name)).isNotEmpty ? (m.recitalPiece.isNotEmpty ? m.recitalPiece : _memberRecitalFallback(s.recitalPiece, m.name)) : 'Chưa chọn'}',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                            ),
                            _buildMediaLinkRow(m.practiceVideoUrl, m.sheetMusicUrl, studentVideoUrl: m.studentVideoUrl),
                            if (m.teacherComment.isNotEmpty)
                              Text(
                                '💬 Nhận xét GV: ${m.teacherComment}',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF1E40AF)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                  Text(
                    '🎹 Bài học hiện tại: ${s.progressNote.isNotEmpty ? s.progressNote : 'Chưa cập nhật'}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '🏆 Bài dự thi cuối năm: ${s.recitalPiece.isNotEmpty ? s.recitalPiece : 'Chưa chọn'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF92400E),
                    ),
                  ),
                  _buildMediaLinkRow(s.practiceVideoUrl, s.sheetMusicUrl, studentVideoUrl: s.studentVideoUrl),
                  if (s.teacherComment.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '💬 Nhận xét GV: ${s.teacherComment}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF1E40AF),
                      ),
                    ),
                  ],
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (s.progressNote.isNotEmpty)
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () {
                              final updated = s.copyWith(
                                lessonHistory: [
                                  ...s.lessonHistory,
                                  LessonLog(
                                    id: 'ls_${DateTime.now().millisecondsSinceEpoch}',
                                    date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                    title: s.progressNote.trim(),
                                    note: 'Hoàn thành bài học',
                                  ),
                                ],
                                progressNote: '',
                              );
                              setState(() {
                                final idx = _students.indexWhere((x) => x.id == s.id);
                                if (idx >= 0) _students[idx] = updated;
                              });
                              _persistAll();
                              Navigator.pop(ctx);
                              _showStudentDetailSheet(updated);
                            },
                            icon: const Icon(Icons.check, size: 15),
                            label: const Text('Xong bài này', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                      if (s.progressNote.isNotEmpty) const SizedBox(width: 6),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () async {
                            final titleCtrl = TextEditingController();
                            final noteCtrl = TextEditingController();
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (dCtx) => AlertDialog(
                                title: const Text('Lưu bài đã học'),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextField(
                                      controller: titleCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Tên bài / Giáo trình *',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: noteCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Nhận xét của giáo viên (tùy chọn)',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(dCtx, false),
                                    child: const Text('Hủy'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(dCtx, true),
                                    child: const Text('Lưu'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true && titleCtrl.text.trim().isNotEmpty) {
                              final updated = s.copyWith(
                                lessonHistory: [
                                  ...s.lessonHistory,
                                  LessonLog(
                                    id: 'ls_${DateTime.now().millisecondsSinceEpoch}',
                                    date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                    title: titleCtrl.text.trim(),
                                    note: noteCtrl.text.trim(),
                                  ),
                                ],
                              );
                              setState(() {
                                final idx = _students.indexWhere((x) => x.id == s.id);
                                if (idx >= 0) _students[idx] = updated;
                              });
                              _persistAll();
                              if (ctx.mounted) Navigator.pop(ctx);
                              _showStudentDetailSheet(updated);
                            }
                          },
                          icon: const Icon(Icons.add, size: 15),
                          label: const Text('Lưu bài đã học', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                  if (s.lessonHistory.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Lịch sử các bài đã học (${s.lessonHistory.length} bài):',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    ...s.lessonHistory.reversed.take(10).map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '• ${item.title} (${item.date})${item.note.isNotEmpty ? ' - ${item.note}' : ''}',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    final updated = s.copyWith(
                                      lessonHistory: s.lessonHistory
                                          .where((x) => x.id != item.id)
                                          .toList(),
                                    );
                                    setState(() {
                                      final idx = _students.indexWhere((x) => x.id == s.id);
                                      if (idx >= 0) _students[idx] = updated;
                                    });
                                    _persistAll();
                                    Navigator.pop(ctx);
                                    _showStudentDetailSheet(updated);
                                  },
                                  child: const Icon(Icons.close, size: 15, color: Colors.black45),
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ],
              ),
            ),
            if (s.notes.isNotEmpty)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notes_outlined),
                title: const Text('Ghi chú'),
                subtitle: Text(s.notes),
              ),
            if (s.isGroup && s.members.length > 1) ...[
              const SizedBox(height: 8),
              Text(
                'Thành viên nhóm (${s.members.length} em):',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: s.members.map((m) => Chip(label: Text(m))).toList(),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Khóa học (${s.courses.length})',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            ..._buildStudentCoursesCollapsible(s, inDetailSheet: true),
            if (txList.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'Lịch sử nộp học phí (${txList.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              ...txList.take(10).map(
                (tx) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${tx.courseName} • ${_currency.format(tx.amount)}'),
                  subtitle: Text(
                    tx.date.replaceAll('T', ' ').substring(
                          0,
                          tx.date.length >= 16 ? 16 : tx.date.length,
                        ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _markAttendance(Student student, String status) async {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    setState(() {
      final idx = _students.indexWhere((s) => s.id == student.id);
      if (idx == -1) return;
      final list = List<AttendanceRecord>.from(_students[idx].attendance);
      list.removeWhere((a) => a.date == todayStr);
      list.insert(0, AttendanceRecord(date: todayStr, status: status));
      _students[idx] = _students[idx].copyWith(attendance: list);
    });
    await _persistAll();
    final label = status == 'present'
        ? 'Có mặt'
        : status == 'absent'
            ? 'Nghỉ (cộng 1 buổi bù)'
            : 'Đã học bù';
    _snack('${student.fullName}: $label');
  }

  Future<void> _prepareNextCourse(Student student, CourseEnrollment prev) async {
    final today = CourseEnrollment.dateOnly(DateTime.now());
    final studyDaysLeft = prev.status == CourseStatus.preserved
        ? prev.preservedDays
        : CourseEnrollment.dateOnly(prev.endDate).difference(today).inDays;
    if (studyDaysLeft >= 10) {
      await _showConfirmDialog(
        title: '⛔ Chưa thể tạo khóa học tiếp theo',
        message:
            'Khóa "${prev.courseName}" của học viên ${student.fullName} vẫn còn $studyDaysLeft ngày học (đến ${_df.format(prev.endDate)}).\n\nChỉ được tạo khóa tiếp theo khi học viên còn dưới 10 ngày học.',
        confirmText: 'Đã hiểu',
        alertOnly: true,
      );
      return;
    }
    await _openCourseFormDialog(student, prepareNextFrom: prev);
  }

  Future<void> _openCourseFormDialog(
    Student student, {
    CourseEnrollment? existingCourse,
    CourseEnrollment? prepareNextFrom,
  }) async {
    final now = CourseEnrollment.dateOnly(DateTime.now());
    final isEdit = existingCourse != null;
    String initName = '';
    double initFee = 2400000;
    DateTime startDate = now;
    DateTime endDate = now.add(const Duration(days: 90));
    int reminderDays = _settings.defaultReminderDays;
    int discountPct = 0;
    bool isExempt = false;
    bool isPaid = true;
    CourseStatus status = CourseStatus.active;

    if (existingCourse != null) {
      initName = existingCourse.courseName;
      initFee = existingCourse.tuitionFee;
      startDate = existingCourse.startDate;
      endDate = existingCourse.endDate;
      reminderDays = existingCourse.reminderDaysBefore;
      discountPct = existingCourse.discountPercent;
      isExempt = existingCourse.isExempt;
      isPaid = existingCourse.isPaid;
      status = existingCourse.status;
    } else if (prepareNextFrom != null) {
      final nextNum = student.courses.length + 1;
      final baseName = prepareNextFrom.courseName.split('–').first.trim();
      final nextStart = prepareNextFrom.endDate.add(const Duration(days: 1));
      final dur = prepareNextFrom.endDate.difference(prepareNextFrom.startDate).inDays.clamp(30, 365);
      initName = '$baseName – Khóa $nextNum';
      initFee = prepareNextFrom.tuitionFee;
      startDate = nextStart;
      endDate = nextStart.add(Duration(days: dur));
      reminderDays = prepareNextFrom.reminderDaysBefore;
      discountPct = prepareNextFrom.discountPercent;
      isExempt = prepareNextFrom.isExempt;
      isPaid = isExempt;
      status = nextStart.isAfter(now) ? CourseStatus.upcoming : CourseStatus.active;
    }

    final nameCtrl = TextEditingController(text: initName);
    final feeCtrl = TextEditingController(text: initFee.round().toString());
    final remCtrl = TextEditingController(text: reminderDays.toString());

    final CourseEnrollment? draft = await showDialog<CourseEnrollment>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(
            isEdit
                ? 'Sửa khóa học'
                : (prepareNextFrom != null ? 'Chuẩn bị khóa học tiếp theo' : 'Thêm khóa học mới'),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Học viên: ${student.fullName}',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.indigo.shade700),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên khóa học *',
                    hintText: 'VD: Piano – Khóa 2',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: feeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Học phí (VNĐ)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: remCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Nhắc (ngày)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: ctx,
                            initialDate: startDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (p != null) setD(() => startDate = p);
                        },
                        child: Text('BĐ: ${_df.format(startDate)}', style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: ctx,
                            initialDate: endDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (p != null) setD(() => endDate = p);
                        },
                        child: Text('KT: ${_df.format(endDate)}', style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: const [0, 10, 15, 20, 25, 30, 40, 50].contains(discountPct) ? discountPct : 0,
                  decoration: const InputDecoration(
                    labelText: 'Giảm học phí',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [0, 10, 15, 20, 25, 30, 40, 50]
                      .map((v) => DropdownMenuItem(value: v, child: Text(v == 0 ? 'Không giảm (0%)' : 'Giảm $v%')))
                      .toList(),
                  onChanged: isExempt ? null : (v) => setD(() => discountPct = v ?? 0),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<CourseStatus>(
                  value: status == CourseStatus.preserved ? CourseStatus.active : status,
                  decoration: const InputDecoration(
                    labelText: 'Trạng thái khóa',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: CourseStatus.active, child: Text('Đang học')),
                    DropdownMenuItem(value: CourseStatus.upcoming, child: Text('Khóa tiếp theo (chờ)')),
                    DropdownMenuItem(value: CourseStatus.completed, child: Text('Đã hoàn thành')),
                  ],
                  onChanged: (v) {
                    if (v != null) setD(() => status = v);
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Miễn học phí (100%)', style: TextStyle(fontSize: 13)),
                  value: isExempt,
                  onChanged: (v) => setD(() {
                    isExempt = v;
                    if (v) {
                      isPaid = true;
                      discountPct = 0;
                    }
                  }),
                ),
                if (!isExempt)
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Đã nộp học phí', style: TextStyle(fontSize: 13)),
                    value: isPaid,
                    onChanged: (v) => setD(() => isPaid = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(
              onPressed: () {
                final cName = nameCtrl.text.trim();
                if (cName.isEmpty) return;
                final feeVal = double.tryParse(feeCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                final remVal = (int.tryParse(remCtrl.text.trim()) ?? _settings.defaultReminderDays).clamp(1, 30);
                final resCourse = existingCourse != null
                    ? existingCourse.copyWith(
                        courseName: cName,
                        tuitionFee: feeVal,
                        startDate: startDate,
                        endDate: endDate,
                        reminderDaysBefore: remVal,
                        discountPercent: isExempt ? 0 : discountPct,
                        isExempt: isExempt,
                        isPaid: isExempt ? true : isPaid,
                        status: status,
                      )
                    : CourseEnrollment(
                        id: 'c_${DateTime.now().millisecondsSinceEpoch}',
                        courseName: cName,
                        tuitionFee: feeVal,
                        startDate: startDate,
                        endDate: endDate,
                        reminderDaysBefore: remVal,
                        discountPercent: isExempt ? 0 : discountPct,
                        isExempt: isExempt,
                        isPaid: isExempt ? true : isPaid,
                        status: status,
                      );
                Navigator.pop(ctx, resCourse);
              },
              child: Text(isEdit ? 'Lưu thay đổi' : 'Tiếp tục'),
            ),
          ],
        ),
      ),
    );
    if (draft == null || !mounted) return;

    final feeLine = draft.isExempt
        ? 'Miễn học phí'
        : (draft.discountPercent > 0
            ? '${_currency.format(draft.finalFee)} (đã giảm ${draft.discountPercent}%)'
            : _currency.format(draft.finalFee));
    final paidLine = draft.isExempt ? 'Miễn học phí' : (draft.isPaid ? 'Đã nộp học phí' : 'Chưa nộp học phí');

    final confirmed = await _showConfirmDialog(
      title: isEdit ? 'Xác nhận lưu thay đổi khóa học' : 'Xác nhận tạo khóa học mới',
      message: (isEdit
              ? 'Bạn có chắc chắn muốn lưu thay đổi cho khóa học này không?\n\n'
              : 'Vui lòng kiểm tra lại thông tin trước khi tạo khóa học:\n\n') +
          '• Học viên: ${student.fullName}\n'
              '• Tên khóa: ${draft.courseName}\n'
              '• Thời gian: ${_df.format(draft.startDate)} – ${_df.format(draft.endDate)}\n'
              '• Học phí: $feeLine\n'
              '• Trạng thái: $paidLine',
      cancelText: 'Quay lại sửa',
      confirmText: isEdit ? 'Xác nhận lưu' : 'Xác nhận tạo khóa',
    );
    if (!confirmed || !mounted) return;

    setState(() {
      final sIdx = _students.indexWhere((s) => s.id == student.id);
      if (sIdx != -1) {
        final updatedCourses = List<CourseEnrollment>.from(_students[sIdx].courses);
        if (isEdit) {
          final cIdx = updatedCourses.indexWhere((c) => c.id == existingCourse.id);
          if (cIdx != -1) updatedCourses[cIdx] = draft;
        } else {
          if (prepareNextFrom != null && prepareNextFrom.isOverdue()) {
            final pIdx = updatedCourses.indexWhere((c) => c.id == prepareNextFrom.id);
            if (pIdx != -1) {
              updatedCourses[pIdx] = updatedCourses[pIdx].copyWith(status: CourseStatus.completed);
            }
          }
          updatedCourses.insert(0, draft);
        }
        _students[sIdx] = _students[sIdx].copyWith(courses: updatedCourses);
      }
    });
    await _persistAll();
    _snack(isEdit
        ? 'Đã cập nhật khóa "${draft.courseName}"'
        : 'Đã tạo khóa "${draft.courseName}" cho ${student.fullName}');
  }

  Future<void> _deleteCourse(Student student, CourseEnrollment course) async {
    final confirmed = await _showConfirmDialog(
      title: 'Xác nhận xóa khóa học',
      message:
          'Bạn có chắc chắn muốn xóa khóa học "${course.courseName}" (${_df.format(course.startDate)} – ${_df.format(course.endDate)}) của học viên ${student.fullName} không?\n\nHành động này không thể hoàn tác.',
      cancelText: 'Hủy',
      confirmText: 'Xác nhận xóa',
      danger: true,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      final sIdx = _students.indexWhere((s) => s.id == student.id);
      if (sIdx != -1) {
        final updatedCourses = _students[sIdx].courses.where((c) => c.id != course.id).toList();
        _students[sIdx] = _students[sIdx].copyWith(courses: updatedCourses);
      }
    });
    await _persistAll();
    _snack('Đã xóa khóa "${course.courseName}"');
  }

  Future<void> _togglePaid(Student student, CourseEnrollment course) async {
    final pinCtrl = TextEditingController();
    String? errorText;
    final nextLabel = course.isPaid ? 'CHƯA NỘP HP' : 'ĐÃ NỘP HP';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.lock_outline, color: Colors.indigo),
              SizedBox(width: 8),
              Expanded(child: Text('Xác nhận mật khẩu')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Đổi trạng thái khóa "${course.courseName}" (${student.fullName}) thành $nextLabel?',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Nhập mật khẩu xác nhận',
                  hintText: 'Mặc định: 1234',
                  errorText: errorText,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                if (pinCtrl.text.trim() == _settings.paymentPin) {
                  Navigator.pop(ctx, true);
                } else {
                  setDlgState(() => errorText = 'Mật khẩu không đúng!');
                }
              },
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    setState(() {
      final sIdx = _students.indexWhere((s) => s.id == student.id);
      if (sIdx == -1) return;
      final list = List<CourseEnrollment>.from(_students[sIdx].courses);
      final cIdx = list.indexWhere((c) => c.id == course.id);
      if (cIdx != -1) {
        final nowPaid = !list[cIdx].isPaid;
        list[cIdx] = list[cIdx].copyWith(isPaid: nowPaid);
        _students[sIdx] = _students[sIdx].copyWith(courses: list);
        _paymentHistory.insert(
          0,
          PaymentTransaction(
            id: 'tx_${DateTime.now().millisecondsSinceEpoch}',
            date: DateTime.now().toIso8601String(),
            studentName: student.fullName,
            courseName: course.courseName,
            amount: course.finalFee,
            type: nowPaid ? 'paid' : 'refund',
            note: nowPaid ? 'Xác nhận thu học phí' : 'Chuyển lại chưa nộp',
          ),
        );
      }
    });
    await _persistAll();
    _snack('Đã chuyển sang $nextLabel (${student.fullName})');
  }

  Future<void> _handlePreserve(Student student, CourseEnrollment course) async {
    final updated = await showPreserveDialog(context, student, course);
    if (updated == null) return;
    await _replaceCourse(student.id, updated);
  }

  Future<void> _handleResume(Student student, CourseEnrollment course) async {
    final updated = await showResumeDialog(context, student, course);
    if (updated == null) return;
    await _replaceCourse(student.id, updated);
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
    _snack('Đã cộng bù +${res.days} ngày (${res.name}) cho $affected khóa học');
  }

  Future<void> _handleStudentMakeupBonus(
    Student student,
    CourseEnrollment course,
  ) async {
    final hasUpcoming =
        student.courses.any((c) => c.status == CourseStatus.upcoming);
    final res = await showStudentMakeupDialog(
      context,
      student,
      course,
      hasUpcomingCourse: hasUpcoming,
    );
    if (res == null) return;

    final isSub = res.days < 0;
    final absDays = res.days.abs();

    setState(() {
      _students = _students.map((s) {
        if (s.id != student.id) return s;
        final updatedCourses = s.courses.map((c) {
          if (c.id == course.id) {
            final startDay = Student.dateOnly(c.startDate);
            var nextEnd = Student.dateOnly(c.endDate).add(Duration(days: res.days));
            if (isSub && nextEnd.isBefore(startDay)) {
              nextEnd = startDay;
            }
            final nextBonus = c.holidayBonusDays + res.days;
            final nextPersonal = c.personalMakeupDays + res.days;
            return c.copyWith(
              endDate: nextEnd,
              holidayBonusDays: nextBonus < 0 ? 0 : nextBonus,
              personalMakeupDays: nextPersonal < 0 ? 0 : nextPersonal,
            );
          }
          if (res.shiftUpcoming && c.status == CourseStatus.upcoming) {
            return c.copyWith(
              startDate:
                  Student.dateOnly(c.startDate).add(Duration(days: res.days)),
              endDate:
                  Student.dateOnly(c.endDate).add(Duration(days: res.days)),
            );
          }
          return c;
        }).toList();
        return s.copyWith(courses: updatedCourses);
      }).toList();

      _holidayLogs.insert(
        0,
        HolidayLog(
          id: 'hl_${DateTime.now().millisecondsSinceEpoch}',
          name: '${student.fullName} • ${res.reason}',
          days: res.days,
          affectedCount: 1,
          appliedDate: DateTime.now(),
        ),
      );
    });
    await _persistAll();
    _snack(
      isSub
          ? 'Đã trừ bù -$absDays ngày (${res.reason}) cho ${student.fullName}'
          : 'Đã cộng bù +$absDays ngày (${res.reason}) cho ${student.fullName}',
    );
  }

  void _openCustomExportSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => CustomExportSheet(
        settings: _settings,
        students: _students,
      ),
    );
  }

  Future<void> _importFromFile() async {
    try {
      final imported = await ImportService.pickAndImportFile();
      if (imported.isEmpty) return;
      final count = imported.fold<int>(0, (sum, s) => sum + s.headcount);
      setState(() => _students.insertAll(0, imported));
      await _persistAll();
      _snack('Đã nhập thành công $count học viên (${imported.length} hồ sơ)!');
    } catch (_) {
      _snack('Không thể đọc file. Vui lòng chọn file .docx, .xlsx hoặc .txt hợp lệ.');
    }
  }

  Future<void> _deleteStudent(Student student) async {
    setState(() => _students.removeWhere((s) => s.id == student.id));
    await _persistAll();
  }

  Future<void> _editTimetableDialog() async {
    final s1lCtrl = TextEditingController(text: _settings.timetableShift1Label);
    final s1tCtrl = TextEditingController(text: _settings.timetableShift1Time);
    final s2lCtrl = TextEditingController(text: _settings.timetableShift2Label);
    final s2tCtrl = TextEditingController(text: _settings.timetableShift2Time);
    final s3lCtrl = TextEditingController(text: _settings.timetableShift3Label);
    final s3tCtrl = TextEditingController(text: _settings.timetableShift3Time);
    final noteCtrl = TextEditingController(text: _settings.timetableNote);
    String imgData = _settings.timetableImage;

    final saved = await showDialog<AppSettings>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          title: const Text('📅 Thời khóa biểu & Ca học'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    imgData.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              base64Decode(imgData.contains(',') ? imgData.split(',').last : imgData),
                              width: 52,
                              height: 64,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(Icons.calendar_month, size: 36),
                            ),
                          )
                        : Container(
                            width: 52,
                            height: 64,
                            decoration: BoxDecoration(
                              color: Colors.lightBlue.shade50,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.calendar_month, color: Colors.blue),
                          ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              try {
                                final res = await FilePicker.platform.pickFiles(
                                  type: FileType.image,
                                  withData: true,
                                );
                                if (res == null || res.files.isEmpty) return;
                                Uint8List? bytes = res.files.first.bytes;
                                if (bytes == null && res.files.first.path != null) {
                                  bytes = await File(res.files.first.path!).readAsBytes();
                                }
                                if (bytes == null || bytes.isEmpty) return;
                                final codec = await ui.instantiateImageCodec(bytes, targetWidth: 720);
                                final frame = await codec.getNextFrame();
                                final bd = await frame.image.toByteData(format: ui.ImageByteFormat.png);
                                if (bd != null) {
                                  setDState(() => imgData = 'data:image/png;base64,${base64Encode(bd.buffer.asUint8List())}');
                                }
                              } catch (_) {}
                            },
                            icon: const Icon(Icons.photo_camera_outlined, size: 16),
                            label: Text(imgData.isEmpty ? 'Chọn ảnh' : 'Đổi ảnh'),
                          ),
                          if (imgData.isNotEmpty)
                            TextButton(
                              onPressed: () => setDState(() => imgData = ''),
                              child: const Text('Xóa ảnh', style: TextStyle(color: Colors.red)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: s1lCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên Ca 1',
                    hintText: 'VD: CA 1 • Thứ 2 – Thứ 7',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: s1tCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Giờ học Ca 1',
                    hintText: 'VD: 15:00 – 16:30',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: s2lCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên Ca 2 (để trống sẽ ẩn)',
                    hintText: 'VD: CA 2 • Thứ 2 – Thứ 7',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: s2tCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Giờ học Ca 2',
                    hintText: 'VD: 17:00 – 18:30',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: s3lCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên Ca 3 (tùy chọn)',
                    hintText: 'VD: CA 3 • Thứ 7 – Chủ nhật',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: s3tCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Giờ học Ca 3 (tùy chọn)',
                    hintText: 'VD: 08:30 – 10:00',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Chú thích & Hotline',
                    border: OutlineInputBorder(),
                    isDense: true,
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
                _settings.copyWith(
                  timetableImage: imgData,
                  timetableShift1Label: s1lCtrl.text.trim(),
                  timetableShift1Time: s1tCtrl.text.trim(),
                  timetableShift2Label: s2lCtrl.text.trim(),
                  timetableShift2Time: s2tCtrl.text.trim(),
                  timetableShift3Label: s3lCtrl.text.trim(),
                  timetableShift3Time: s3tCtrl.text.trim(),
                  timetableNote: noteCtrl.text.trim(),
                ),
              ),
              child: const Text('Lưu & Đồng bộ'),
            ),
          ],
        ),
      ),
    );
    if (saved == null) return;
    setState(() => _settings = saved);
    await _storage.saveSettings(saved);
    if (saved.hasGoogleSync) {
      await _pushToGoogle(silent: true);
    }
    _snack('📅 Đã lưu & đồng bộ Thời khóa biểu lên Cổng Phụ Huynh!');
  }

  Future<void> _editCenterAndBankDialog() async {
    final nameCtrl = TextEditingController(text: _settings.centerName);
    final subCtrl = TextEditingController(text: _settings.centerSubtitle);
    final accCtrl = TextEditingController(text: _settings.bankAccount);
    final ownerCtrl = TextEditingController(text: _settings.bankOwner);
    final pinCtrl = TextEditingController(text: _settings.paymentPin);
    String selectedBank = _settings.bankCode;

    final saved = await showDialog<AppSettings>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Trung tâm & Tài khoản VietQR'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên trung tâm',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: subCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Khẩu hiệu / Mô tả',
                    border: OutlineInputBorder(),
                  ),
                ),
                const Divider(height: 20),
                DropdownButtonFormField<String>(
                  value: selectedBank,
                  decoration: const InputDecoration(
                    labelText: 'Ngân hàng nhận học phí (VietQR)',
                    border: OutlineInputBorder(),
                  ),
                  items: VietQrService.banks
                      .map((b) => DropdownMenuItem(
                            value: b.code,
                            child: Text('${b.name} (${b.code})'),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => selectedBank = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: accCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Số tài khoản ngân hàng',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ownerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên chủ tài khoản (không dấu)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Mật khẩu xác nhận nộp học phí (mặc định 1234)',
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
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(
                  ctx,
                  _settings.copyWith(
                    centerName: nameCtrl.text.trim(),
                    centerSubtitle: subCtrl.text.trim(),
                    bankCode: selectedBank,
                    bankAccount: accCtrl.text.trim(),
                    bankOwner: ownerCtrl.text.trim(),
                    paymentPin: pinCtrl.text.trim().isEmpty ? '1234' : pinCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    if (saved == null) return;
    setState(() => _settings = saved);
    await _storage.saveSettings(saved);
    _snack('Đã lưu cài đặt trung tâm & VietQR!');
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
    bool hasFollowupCourse(Student s, CourseEnrollment c) {
      final endDay = CourseEnrollment.dateOnly(c.endDate);
      return s.courses.any((other) =>
          other.id != c.id &&
          other.status != CourseStatus.completed &&
          other.status != CourseStatus.preserved &&
          (!CourseEnrollment.dateOnly(other.startDate).isBefore(endDay) ||
              CourseEnrollment.dateOnly(other.endDate).isAfter(endDay)));
    }

    final reminderList = all
        .where((e) {
          if (e.$1.isDropped) return false;
          final c = e.$2;
          if (c.isExempt ||
              c.status == CourseStatus.completed ||
              c.status == CourseStatus.preserved) {
            return false;
          }
          final rem = c.remainingDays();
          // 1. Chưa nộp học phí: chỉ nhắc khi quá hạn (< 0) hoặc còn <= 10 ngày đến hạn
          if (!c.isPaid) return !_hasPaidFollowupCourse(e.$1, c) && rem <= 10;
          // 2. Đã nộp học phí & đang học: chỉ nhắc khi sắp hết khóa (<= 10 ngày) và chưa tạo khóa kế tiếp
          if (c.status == CourseStatus.active &&
              rem <= 10 &&
              !hasFollowupCourse(e.$1, c)) {
            return true;
          }
          return false;
        })
        .toList()
      ..sort((a, b) => a.$2.remainingDays().compareTo(b.$2.remainingDays()));
    final totalPeople = _students.where((s) => !s.isDropped).fold<int>(0, (sum, s) => sum + s.headcount);
    final totalGroups = _students.where((s) => s.isGroup).length;
    final upcomingBirthdays = UpcomingBirthday.collectUpcoming(_students, windowDays: 14);
    final ungiftedBirthdayCount = upcomingBirthdays.where((b) => !b.isGifted).length;
    final pendingParentReqCount = _parentRequests.where((r) => (r['status'] ?? 'pending') == 'pending').length;
    final paidRevenue = all
        .where((e) => e.$2.isPaid && !e.$2.isExempt)
        .fold<double>(0, (sum, e) => sum + e.$2.finalFee);
    final unpaidRevenue = all
        .where((e) => !e.$2.isPaid && !e.$2.isExempt)
        .fold<double>(0, (sum, e) => sum + e.$2.finalFee);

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
            tooltip: 'Đồng bộ Google ngay',
            onPressed: _settings.hasGoogleSync ? () => _pullFromGoogle() : _editGoogleSyncDialog,
            icon: Icon(
              Icons.cloud_sync_outlined,
              color: _syncStatus == 'connected' ? Colors.green : (_syncStatus == 'error' ? Colors.red : null),
            ),
          ),
          IconButton(
            tooltip: 'Nhập Word / Excel / TXT',
            onPressed: _importFromFile,
            icon: const Icon(Icons.upload_file_outlined),
          ),
          IconButton(
            tooltip: 'Chấm điểm Live Concert 2027 & Xuất ảnh MC',
            onPressed: _openConcertScoring,
            icon: const Icon(Icons.scoreboard_outlined, color: Color(0xFFB45309)),
          ),
          IconButton(
            tooltip: 'Chương trình Biểu diễn (Recital)',
            onPressed: _openRecitalCoordinatorSheet,
            icon: const Icon(Icons.emoji_events_outlined),
          ),
          IconButton(
            tooltip: 'Xuất Word / PDF tùy chọn',
            onPressed: _openCustomExportSheet,
            icon: const Icon(Icons.description_outlined),
          ),
          IconButton(
            tooltip: 'Cộng bù Lễ / Tết',
            onPressed: _applyHolidayBonus,
            icon: const Icon(Icons.event_available_outlined),
          ),
          IconButton(
            tooltip: 'Cài đặt Trung tâm & VietQR',
            onPressed: _editCenterAndBankDialog,
            icon: const Icon(Icons.qr_code_2),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tabIndex,
              children: [
                _buildDashboard(
                  reminderList,
                  upcomingBirthdays,
                  totalPeople,
                  totalGroups,
                  paidRevenue,
                  unpaidRevenue,
                ),
                _buildStudentList(),
                _buildScheduleAndAttendanceTab(),
                _buildRemindersTab(reminderList, upcomingBirthdays),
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
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Tổng quan',
          ),
          const NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Học viên',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Lịch & Điểm danh',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: (reminderList.length + ungiftedBirthdayCount + pendingParentReqCount) > 0,
              label: Text('${reminderList.length + ungiftedBirthdayCount + pendingParentReqCount}'),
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
    List<UpcomingBirthday> upcomingBirthdays,
    int totalPeople,
    int totalGroups,
    double paidRevenue,
    double unpaidRevenue,
  ) {
    // Breakdown by subject
    final subjectCount = <String, int>{'Piano': 0, 'Organ': 0, 'Guitar': 0, 'Khác': 0};
    for (final s in _students) {
      final cname = s.courses.isNotEmpty ? s.courses.first.courseName.toLowerCase() : '';
      if (cname.contains('piano')) {
        subjectCount['Piano'] = subjectCount['Piano']! + s.headcount;
      } else if (cname.contains('organ')) {
        subjectCount['Organ'] = subjectCount['Organ']! + s.headcount;
      } else if (cname.contains('guitar')) {
        subjectCount['Guitar'] = subjectCount['Guitar']! + s.headcount;
      } else {
        subjectCount['Khác'] = subjectCount['Khác']! + s.headcount;
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _statCard('Tổng học viên ($totalGroups nhóm)', '$totalPeople', Colors.indigo),
            _statCard('Sắp hết / Chưa nộp', '${reminderList.length}', Colors.orange),
            _statCard('Đã thu học phí', _currency.format(paidRevenue), Colors.teal),
            _statCard('Chưa thu (Công nợ)', _currency.format(unpaidRevenue), Colors.red),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Thống kê theo bộ môn',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: _openCustomExportSheet,
                          icon: const Icon(Icons.description_outlined, size: 16),
                          label: const Text('Word / PDF'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            await ReportBackupService.exportRevenueExcel(
                              settings: _settings,
                              students: _students,
                            );
                          },
                          icon: const Icon(Icons.table_view, size: 16),
                          label: const Text('Excel'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: subjectCount.entries
                      .where((e) => e.value > 0)
                      .map((e) => Chip(label: Text('${e.key}: ${e.value} HV')))
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '🎂 Sinh nhật sắp tới 14 ngày (${upcomingBirthdays.length})',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold, color: Colors.pink.shade700),
            ),
            if (upcomingBirthdays.isNotEmpty)
              TextButton(
                onPressed: () => setState(() => _tabIndex = 3),
                child: const Text('Xem tất cả'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (upcomingBirthdays.isEmpty)
          Card(
            color: Colors.pink.shade50.withOpacity(0.5),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                '🎂 Chưa có học viên nào sinh nhật trong 14 ngày tới. Hãy nhập ngày sinh trong hồ sơ học viên để hệ thống tự nhắc nhé!',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
          )
        else
          ...upcomingBirthdays.take(5).map(_buildBirthdayCard),
        const SizedBox(height: 14),
        Text(
          'Cần nhắc học phí & khóa tiếp theo (${reminderList.length})',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...reminderList.take(8).map((e) => _buildCourseCard(e.$1, e.$2)),
      ],
    );
  }

  Widget _buildMemberAvatar(MemberProfile m, {double radius = 14}) {
    if (m.avatarData.isNotEmpty) {
      try {
        final b64 = m.avatarData.contains(',')
            ? m.avatarData.split(',').last
            : m.avatarData;
        return CircleAvatar(
          radius: radius,
          backgroundImage: MemoryImage(base64Decode(b64)),
        );
      } catch (_) {}
    }
    final isMale = m.gender == 'male';
    return CircleAvatar(
      radius: radius,
      backgroundColor: isMale ? Colors.blue.shade100 : Colors.pink.shade100,
      child: Icon(
        isMale ? Icons.boy : Icons.girl,
        size: radius * 1.25,
        color: isMale ? Colors.blue.shade800 : Colors.pink.shade700,
      ),
    );
  }

  Widget _buildAvatar(Student s) {
    String effectiveAvatar = s.avatarData;
    if (effectiveAvatar.isEmpty && s.isGroup && s.memberProfiles.isNotEmpty) {
      for (final m in s.memberProfiles) {
        if (m.avatarData.isNotEmpty) {
          effectiveAvatar = m.avatarData;
          break;
        }
      }
    }
    if (effectiveAvatar.isNotEmpty) {
      try {
        final b64 = effectiveAvatar.contains(',')
            ? effectiveAvatar.split(',').last
            : effectiveAvatar;
        final avatarWidget = CircleAvatar(
          radius: 19,
          backgroundImage: MemoryImage(base64Decode(b64)),
        );
        if (s.isGroup) {
          return Stack(
            clipBehavior: Clip.none,
            children: [
              avatarWidget,
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.deepPurple,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: const Icon(Icons.groups, size: 10, color: Colors.white),
                ),
              ),
            ],
          );
        }
        return avatarWidget;
      } catch (_) {}
    }
    if (s.isGroup) {
      return CircleAvatar(
        radius: 19,
        backgroundColor: Colors.purple.shade100,
        child: Icon(Icons.groups, size: 22, color: Colors.purple.shade800),
      );
    }
    final isMale = s.gender == 'male';
    return CircleAvatar(
      radius: 19,
      backgroundColor: isMale ? Colors.blue.shade100 : Colors.pink.shade100,
      child: Icon(
        isMale ? Icons.boy : Icons.girl,
        size: 24,
        color: isMale ? Colors.blue.shade800 : Colors.pink.shade700,
      ),
    );
  }

  Widget _buildStars(int rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        5,
        (i) => Icon(
          i < rating ? Icons.star : Icons.star_border,
          size: 15,
          color: i < rating ? Colors.amber.shade600 : Colors.grey.shade400,
        ),
      ),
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
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleAndAttendanceTab() {
    final scheduledToday = _students
        .where((s) => !s.isDropped && s.scheduleDays.contains(_selectedDay))
        .toList();
    final unscheduled = _students.where((s) => !s.isDropped && s.scheduleDays.isEmpty).toList();

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: _weekDays
                .map((d) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(d),
                        selected: _selectedDay == d,
                        onSelected: (_) => setState(() => _selectedDay = d),
                      ),
                    ))
                .toList(),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Text(
                'Lịch học $_selectedDay (${scheduledToday.fold<int>(0, (s, x) => s + x.headcount)} HV)',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 8),
              if (scheduledToday.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Chưa có học viên nào xếp lịch vào ngày này. Bấm "Xếp lịch" bên dưới để gán thứ & ca học.'),
                  ),
                )
              else
                ...scheduledToday.map(_buildAttendanceCard),
              if (unscheduled.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Chưa xếp ca học (${unscheduled.length} hồ sơ)',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
                ),
                const SizedBox(height: 6),
                ...unscheduled.map(
                  (s) => Card(
                    child: ListTile(
                      title: Text(s.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        s.progressNote.isNotEmpty
                            ? 'Tiến độ: ${s.progressNote}'
                            : (s.courses.isNotEmpty ? s.courses.first.courseName : ''),
                      ),
                      trailing: OutlinedButton(
                        onPressed: () => _addOrEditStudent(s),
                        child: const Text('Xếp lịch'),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAttendanceCard(Student s) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.fullName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                if (s.scheduleSlot.isNotEmpty)
                  Chip(label: Text(s.scheduleSlot)),
              ],
            ),
            if (s.progressNote.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'Giáo trình: ${s.progressNote}',
                  style: TextStyle(fontSize: 12, color: Colors.indigo.shade700),
                ),
              ),
            if (s.owedMakeupCount > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Còn nợ ${s.owedMakeupCount} buổi học bù trong khóa',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.deepOrange,
                  ),
                ),
              ),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => _markAttendance(s, 'present'),
                  child: const Text('Có mặt'),
                ),
                OutlinedButton(
                  onPressed: () => _markAttendance(s, 'absent'),
                  child: const Text('Nghỉ'),
                ),
                OutlinedButton(
                  onPressed: () => _markAttendance(s, 'makeup'),
                  child: const Text('Đã học bù'),
                ),
              ],
            ),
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
          s.parentName.toLowerCase().contains(q) ||
          s.progressNote.toLowerCase().contains(q) ||
          s.courses.any((c) => c.courseName.toLowerCase().contains(q));
      if (!matchText) return false;
      if (_statusFilter == 'unpaid') return s.courses.any((c) => !c.isPaid);
      if (_statusFilter == 'preserved') {
        return s.courses.any((c) => c.status == CourseStatus.preserved);
      }
      if (_statusFilter == 'group') return s.isGroup;
      if (_statusFilter == 'makeup') return !s.isDropped && s.owedMakeupCount > 0;
      if (_statusFilter == 'dropped') return s.isDropped;
      if (_statusFilter == 'all') return !s.isDropped;
      return !s.isDropped;
    }).toList();

    filtered.sort((a, b) {
      final ga = a.isGroup ? 0 : 1;
      final gb = b.isGroup ? 0 : 1;
      if (ga != gb) return ga.compareTo(gb);
      return CustomExportService.compareVietnameseName(
        CustomExportService.studentSortName(a),
        CustomExportService.studentSortName(b),
      );
    });

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Tìm học viên, khóa học, giáo trình...',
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
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Nợ buổi bù'),
                selected: _statusFilter == 'makeup',
                onSelected: (_) => setState(() => _statusFilter = 'makeup'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Đã nghỉ học'),
                selected: _statusFilter == 'dropped',
                onSelected: (_) => setState(() => _statusFilter = 'dropped'),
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
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _showStudentDetailSheet(s),
                              child: Row(
                                children: [
                                  _buildAvatar(s),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${s.fullName}${s.isGroup ? ' [${s.groupName}]' : ''}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15.5,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            _buildStars(s.starRating),
                                            if (s.birthDate.isNotEmpty) ...[
                                              const SizedBox(width: 8),
                                              Text(
                                                'Sinh: ${s.birthDate.split('-').reversed.join('/')}',
                                                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Thêm khóa học mới',
                            onPressed: () => _openCourseFormDialog(s),
                            icon: const Icon(Icons.add_circle_outline, size: 20, color: Colors.indigo),
                          ),
                          IconButton(
                            tooltip: 'Sửa học viên',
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
                      if (s.isGroup && s.memberProfiles.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 6),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: s.memberProfiles.map((mp) {
                              return Container(
                                padding: const EdgeInsets.fromLTRB(3, 2, 8, 2),
                                decoration: BoxDecoration(
                                  color: Colors.deepPurple.shade50,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.deepPurple.shade100),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildMemberAvatar(mp, radius: 10),
                                    const SizedBox(width: 5),
                                    Text(
                                      mp.name,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.deepPurple.shade900,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      if (s.scheduleDays.isNotEmpty || s.progressNote.isNotEmpty || s.owedMakeupCount > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (s.scheduleDays.isNotEmpty)
                                Text(
                                  'Lịch: ${s.scheduleDays.join(", ")} ${s.scheduleSlot}',
                                  style: const TextStyle(fontSize: 12, color: Colors.indigo),
                                ),
                              if (s.progressNote.isNotEmpty)
                                Text(
                                  '• Bài học: ${s.progressNote}',
                                  style: const TextStyle(fontSize: 12, color: Colors.teal),
                                ),
                              if (s.owedMakeupCount > 0)
                                Text(
                                  '• Nợ ${s.owedMakeupCount} buổi bù',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.deepOrange,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ..._buildStudentCoursesCollapsible(s),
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

  bool _hasPaidFollowupCourse(Student s, CourseEnrollment c) {
    final endDay = CourseEnrollment.dateOnly(c.endDate);
    return s.courses.any((other) =>
        other.id != c.id &&
        other.status != CourseStatus.completed &&
        other.status != CourseStatus.preserved &&
        (other.isPaid || other.isExempt) &&
        (!CourseEnrollment.dateOnly(other.startDate).isBefore(endDay) ||
            CourseEnrollment.dateOnly(other.endDate).isAfter(endDay)));
  }

  Widget _buildCourseCard(
    Student s,
    CourseEnrollment c, {
    bool nested = false,
  }) {
    final period = '${_df.format(c.startDate)} - ${_df.format(c.endDate)}';
    final days = c.remainingDays();
    final supersededByPaid = _hasPaidFollowupCourse(s, c);
    final isEffectivelyCompleted =
        c.status == CourseStatus.completed || (days < 0 && supersededByPaid);
    final overdue = !supersededByPaid && c.isOverdue();
    final dueSoon = !supersededByPaid && c.isDueSoon();

    Color borderColor = Colors.grey.shade300;
    double borderWidth = 1.0;
    Color bgColor = isEffectivelyCompleted
        ? Colors.grey.shade100
        : Colors.white;
    Color badgeColor = Colors.green.shade700;
    String badgeText = 'Còn $days ngày';

    if (isEffectivelyCompleted) {
      badgeColor = Colors.grey.shade600;
      badgeText = 'Đã hoàn thành';
    } else if (c.status == CourseStatus.preserved) {
      badgeColor = Colors.indigo;
      badgeText = 'Bảo lưu • Còn ${c.preservedDays} ngày';
    } else if (c.status == CourseStatus.upcoming) {
      badgeColor = Colors.purple;
      badgeText = 'Khóa tiếp theo';
    } else if (overdue) {
      borderColor = Colors.red.shade600;
      borderWidth = 2.0;
      bgColor = Colors.red.shade50.withOpacity(0.45);
      badgeColor = Colors.red.shade700;
      badgeText = c.isPaid ? 'Quá hạn ${days.abs()} ngày' : 'Quá hạn đóng ${days.abs()} ngày';
    } else if (dueSoon) {
      borderColor = Colors.orange.shade400;
      borderWidth = 1.5;
      badgeColor = Colors.orange.shade800;
      badgeText = days == 0 ? (c.isPaid ? 'Hết hạn hôm nay' : 'Đóng HP hôm nay') : 'Còn $days ngày';
    }

    final card = Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!nested)
                      InkWell(
                        onTap: () => _showStudentDetailSheet(s),
                        child: Row(
                          children: [
                            _buildAvatar(s),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                s.fullName,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _buildStars(s.starRating),
                          ],
                        ),
                      ),
                    Text(
                      c.isExempt
                          ? '${c.courseName} • Miễn học phí'
                          : (c.discountPercent > 0
                              ? '${c.courseName} • ${_currency.format(c.finalFee)} (-${c.discountPercent}%)'
                              : '${c.courseName} • ${_currency.format(c.finalFee)}'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: badgeColor.withOpacity(0.5)),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Hạn học phí: $period${c.holidayBonusDays > 0 ? ' (+${c.holidayBonusDays} ngày bù)' : ''}',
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
                label: Text(c.isExempt ? 'Miễn học phí' : (c.isPaid ? 'Đã nộp HP' : 'Chưa nộp HP')),
                onPressed: c.isExempt ? null : () => _togglePaid(s, c),
              ),
              OutlinedButton.icon(
                onPressed: () => InvoicePdfService.showPrintSheet(
                  context: context,
                  settings: _settings,
                  student: s,
                  course: c,
                ),
                icon: const Icon(Icons.print_outlined, size: 16),
                label: const Text('In hóa đơn'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final res = await showZaloReminderDialog(
                    context: context,
                    settings: _settings,
                    student: s,
                    course: c,
                  );
                  if (res != null && (res.phone != s.phone || res.parentTitle != s.parentTitle)) {
                    setState(() {
                      final idx = _students.indexWhere((x) => x.id == s.id);
                      if (idx != -1) {
                        _students[idx] = _students[idx].copyWith(
                          phone: res.phone,
                          parentTitle: res.parentTitle,
                        );
                      }
                    });
                    await _persistAll();
                  }
                },
                icon: const Icon(Icons.chat_bubble_outline, size: 16),
                label: const Text('Nhắn Zalo'),
              ),
              if (c.status == CourseStatus.active) ...[
                OutlinedButton.icon(
                  onPressed: () => _handleStudentMakeupBonus(s, c),
                  icon: const Icon(Icons.add_alarm_outlined, size: 15),
                  label: const Text('+ Bù buổi'),
                ),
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
              OutlinedButton.icon(
                onPressed: () => _openCourseFormDialog(s, existingCourse: c),
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: const Text('Sửa khóa'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () => _deleteCourse(s, c),
                icon: const Icon(Icons.delete_outline, size: 15, color: Colors.red),
                label: const Text('Xóa khóa'),
              ),
            ],
          ),
        ],
      ),
    );
    return nested ? card : Card(margin: const EdgeInsets.only(bottom: 8), child: card);
  }

  Future<void> _toggleBirthdayGift(UpcomingBirthday item) async {
    final idx = _students.indexWhere((x) => x.id == item.student.id);
    if (idx == -1) return;
    final s = _students[idx];
    final newYear = item.isGifted ? 0 : item.targetYear;
    setState(() {
      if (item.memberIndex >= 0 && item.memberIndex < s.memberProfiles.length) {
        final updatedProfiles = [...s.memberProfiles];
        updatedProfiles[item.memberIndex] =
            updatedProfiles[item.memberIndex].copyWith(birthdayGiftedYear: newYear);
        _students[idx] = s.copyWith(memberProfiles: updatedProfiles);
      } else {
        _students[idx] = s.copyWith(birthdayGiftedYear: newYear);
      }
    });
    await _persistAll();
    _snack(newYear > 0
        ? '🎁 Đã đánh dấu chuẩn bị / tặng quà sinh nhật cho ${item.personName}!'
        : 'Đã bỏ đánh dấu tặng quà sinh nhật.');
  }

  Future<void> _sendBirthdayZalo(UpcomingBirthday item) async {
    final centerName =
        _settings.centerName.isNotEmpty ? _settings.centerName : 'Hùng Music Academy';
    final agePhrase = item.turningAge > 0
        ? ' bước sang tuổi ${item.turningAge}'
        : ' bước sang tuổi mới';
    final msg =
        '🎂 $centerName xin gửi lời chúc mừng sinh nhật thật vui vẻ và ấm áp đến em ${item.personName}! Chúc em$agePhrase luôn mạnh khỏe, chăm ngoan, học thật giỏi và ngày càng tỏa sáng cùng âm nhạc nhé! 🎹🎶🎉';
    await Clipboard.setData(ClipboardData(text: msg));
    final firstPhone = item.student.phone
        .split(RegExp(r'[,;/]+'))
        .first
        .replaceAll(RegExp(r'\D'), '');
    if (firstPhone.isNotEmpty) {
      _snack('Đã sao chép lời chúc sinh nhật! Đang mở Zalo...');
      final uri = Uri.parse('https://zalo.me/$firstPhone');
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _snack('Đã sao chép lời chúc sinh nhật! (Học viên chưa có SĐT)');
    }
  }

  Widget _buildBirthdayCard(UpcomingBirthday item) {
    final df = DateFormat('dd/MM/yyyy');
    final isToday = item.daysUntil == 0;
    final badgeText = isToday
        ? '🎉 Hôm nay!'
        : (item.daysUntil == 1 ? '🎂 Ngày mai' : 'Còn ${item.daysUntil} ngày');
    final badgeColor = isToday
        ? Colors.pink.shade600
        : (item.daysUntil == 1 ? Colors.orange.shade700 : Colors.pink.shade400);
    final ageText = item.turningAge > 0 ? ' • Tròn ${item.turningAge} tuổi' : '';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: isToday ? Colors.pink.shade50 : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isToday ? Colors.pink.shade300 : Colors.pink.shade100,
          width: isToday ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Builder(
                  builder: (_) {
                    final rawAv = (item.memberIndex >= 0 && item.memberIndex < item.student.memberProfiles.length)
                        ? item.student.memberProfiles[item.memberIndex].avatarData
                        : item.student.avatarData;
                    if (rawAv.isNotEmpty) {
                      try {
                        final b64 = rawAv.contains(',') ? rawAv.split(',').last : rawAv;
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            CircleAvatar(backgroundImage: MemoryImage(base64Decode(b64))),
                            Positioned(
                              right: -3,
                              bottom: -3,
                              child: Text(isToday ? '🎉' : '🎂', style: const TextStyle(fontSize: 13)),
                            ),
                          ],
                        );
                      } catch (_) {}
                    }
                    return CircleAvatar(
                      backgroundColor: Colors.pink.shade100,
                      child: Text(isToday ? '🎉' : '🎂', style: const TextStyle(fontSize: 18)),
                    );
                  },
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.personName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      Text(
                        '📅 ${df.format(item.nextDate)}$ageText${item.groupLabel.isNotEmpty ? ' • Nhóm: ${item.groupLabel}' : ''}',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badgeText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  avatar: Icon(
                    item.isGifted ? Icons.check_circle : Icons.card_giftcard,
                    size: 16,
                    color: item.isGifted ? Colors.green.shade700 : Colors.pink.shade700,
                  ),
                  backgroundColor: item.isGifted ? Colors.green.shade50 : Colors.pink.shade50,
                  label: Text(
                    item.isGifted ? 'Đã tặng quà (${item.targetYear})' : 'Đánh dấu đã tặng quà',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: item.isGifted ? Colors.green.shade800 : Colors.pink.shade800,
                    ),
                  ),
                  onPressed: () => _toggleBirthdayGift(item),
                ),
                OutlinedButton.icon(
                  onPressed: () => _sendBirthdayZalo(item),
                  icon: const Icon(Icons.chat_bubble_outline, size: 15),
                  label: const Text('Chúc Zalo'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemindersTab(
    List<(Student, CourseEnrollment)> reminderList,
    List<UpcomingBirthday> upcomingBirthdays,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_parentRequests.isNotEmpty) ...[
          Card(
            color: Colors.lightBlue.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Text('📩', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Yêu cầu & Phản hồi từ Phụ Huynh (${_parentRequests.where((r) => (r['status'] ?? 'pending') == 'pending').length} chờ duyệt)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.lightBlue.shade900,
                          ),
                        ),
                        Text(
                          'Tin nhắn xin nghỉ học, đổi lịch và phản hồi nhận xét từ Cổng Phụ Huynh.',
                          style: TextStyle(fontSize: 12, color: Colors.lightBlue.shade800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          ..._parentRequests.take(20).map((req) {
            final type = (req['type'] ?? 'leave').toString();
            final label = type == 'reschedule'
                ? '🔄 Xin đổi lịch'
                : (type == 'feedback' ? '💬 Phản hồi nhận xét' : '🏖️ Xin nghỉ học');
            final isDone = (req['status'] ?? 'pending') != 'pending';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.lightBlue.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.lightBlue.shade900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            (req['studentName'] ?? '').toString(),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                        Text(
                          (req['createdAt'] ?? '').toString(),
                          style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                        ),
                      ],
                    ),
                    if ((req['requestedDate'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '📅 Ngày dự kiến: ${req['requestedDate']}',
                        style: const TextStyle(fontSize: 12, color: Colors.indigo, fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text((req['content'] ?? '').toString(), style: const TextStyle(fontSize: 12.5)),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: isDone
                          ? const Chip(
                              avatar: Icon(Icons.check_circle, size: 15, color: Colors.green),
                              label: Text('Đã xác nhận', style: TextStyle(fontSize: 11)),
                            )
                          : FilledButton.tonalIcon(
                              onPressed: () async {
                                final r = await GoogleSyncService.updateParentRequestStatus(
                                  settings: _settings,
                                  requestId: (req['id'] ?? '').toString(),
                                );
                                if (!mounted) return;
                                if (r.ok) {
                                  setState(() {
                                    if (r.parentRequests != null) {
                                      _parentRequests = r.parentRequests!;
                                    } else {
                                      req['status'] = 'approved';
                                    }
                                  });
                                  await _storage.saveParentRequests(_parentRequests);
                                }
                                _snack(r.message);
                              },
                              icon: const Icon(Icons.check, size: 15),
                              label: const Text('Xác nhận', style: TextStyle(fontSize: 12)),
                            ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
        ],
        Card(
          color: Colors.pink.shade50,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Text('🎂', style: TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lịch nhắc sinh nhật sắp tới 14 ngày (${upcomingBirthdays.length})',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.pink.shade900,
                        ),
                      ),
                      Text(
                        'Tự động báo trên điện thoại trước 3 ngày & đúng 08:00 sáng ngày sinh nhật.',
                        style: TextStyle(fontSize: 12, color: Colors.pink.shade800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (upcomingBirthdays.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Chưa có học viên nào sinh nhật trong 14 ngày tới.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          )
        else
          ...upcomingBirthdays.map(_buildBirthdayCard),
        const SizedBox(height: 16),
        Text(
          'Học phí sắp hết hạn / Chưa nộp (${reminderList.length})',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (reminderList.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: Text('Không có khóa học nào cần nhắc.')),
          )
        else
          ...reminderList.map((e) => _buildCourseCard(e.$1, e.$2)),
      ],
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.storefront_outlined, color: Colors.indigo),
            title: Text(_settings.centerName),
            subtitle: Text(
              _settings.hasBankConfig
                  ? 'VietQR: ${_settings.bankCode} • ${_settings.bankAccount}'
                  : 'Chưa cấu hình tài khoản ngân hàng VietQR (bấm để nhập)',
            ),
            trailing: const Icon(Icons.edit),
            onTap: _editCenterAndBankDialog,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          color: Colors.green.shade50,
          child: ListTile(
            leading: Icon(Icons.cloud_done_outlined, color: Colors.green.shade700),
            title: const Text(
              'Sao lưu đầy đủ lên Google Drive',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              _hasPendingSync
                  ? '⏳ Có thay đổi chờ đồng bộ khi có mạng • Tự giữ 30 ngày trên Drive'
                  : 'Tự động lưu bản JSON đầy đủ (gồm ảnh) mỗi ngày, giữ 30 ngày',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: FilledButton.tonal(
              onPressed: () async {
                _snack('Đang sao lưu bản đầy đủ lên Google Drive...');
                final res = await GoogleSyncService.triggerDriveBackup(_settings);
                if (!mounted) return;
                _snack(res.message);
              },
              child: const Text('Lưu ngay'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          color: Colors.lightBlue.shade50,
          child: ListTile(
            leading: _settings.timetableImage.isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      base64Decode(
                        _settings.timetableImage.contains(',')
                            ? _settings.timetableImage.split(',').last
                            : _settings.timetableImage,
                      ),
                      width: 40,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.calendar_month, color: Colors.blue),
                    ),
                  )
                : Icon(Icons.calendar_month_outlined, color: Colors.blue.shade700),
            title: const Text(
              'Thời khóa biểu & Ca học (Cổng Phụ Huynh)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              '${_settings.timetableShift1Label}: ${_settings.timetableShift1Time}'
              '${_settings.timetableShift2Time.isNotEmpty ? ' • ${_settings.timetableShift2Time}' : ''}',
              style: const TextStyle(fontSize: 12),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: FilledButton.tonal(
              onPressed: _editTimetableDialog,
              child: const Text('Chỉnh sửa'),
            ),
            onTap: _editTimetableDialog,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          color: Colors.blue.shade50,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.cloud_sync, color: Colors.indigo),
                  title: const Text(
                    'Đồng bộ tự động Google Sheets (Web ↔ Android)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    _syncStatus == 'connected'
                        ? 'Đã kết nối thực tế (v$_syncVersion)'
                        : _syncStatus == 'error'
                            ? 'Lỗi kết nối / Sai mã bảo mật (bấm kiểm tra lại)'
                            : 'Chưa kết nối Google Sheets (bấm để nhập URL & Mã)',
                  ),
                  trailing: const Icon(Icons.settings),
                  onTap: _editGoogleSyncDialog,
                ),
                if (_settings.hasGoogleSync)
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => _pushToGoogle(),
                        icon: const Icon(Icons.cloud_upload, size: 16),
                        label: const Text('Đẩy lên Google'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pullFromGoogle(),
                        icon: const Icon(Icons.cloud_download, size: 16),
                        label: const Text('Tải từ Google'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.cloud_upload_outlined, color: Colors.blue),
            title: const Text('Sao lưu lên Google Drive'),
            subtitle: const Text('Xuất toàn bộ dữ liệu (.json) để lưu lên Google Drive'),
            trailing: const Icon(Icons.share),
            onTap: () async {
              await ReportBackupService.shareBackupToGoogleDrive(
                settings: _settings,
                students: _students,
                holidayLogs: _holidayLogs,
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.cloud_download_outlined, color: Colors.green),
            title: const Text('Khôi phục từ Google Drive / Máy'),
            subtitle: const Text('Chọn file sao lưu .json để khôi phục dữ liệu'),
            trailing: const Icon(Icons.folder_open),
            onTap: () async {
              final (s, list, logs) =
                  await ReportBackupService.restoreBackupFromDriveOrDevice();
              if (list == null) return;
              final prevById = {for (final x in _students) x.id: x};
              final prevByName = {for (final x in _students) x.fullName.trim().toLowerCase(): x};
              final mergedList = list.map((ns) {
                final old = prevById[ns.id] ?? prevByName[ns.fullName.trim().toLowerCase()];
                if (old == null) return ns;
                final mergedProfiles = ns.memberProfiles.map((mp) {
                  final omp = old.memberProfiles.where(
                    (x) => x.name.trim().toLowerCase() == mp.name.trim().toLowerCase(),
                  );
                  if (omp.isEmpty) return mp;
                  final prevMp = omp.first;
                  return mp.copyWith(
                    avatarData: mp.avatarData.isNotEmpty ? mp.avatarData : prevMp.avatarData,
                    birthDate: mp.birthDate.isNotEmpty ? mp.birthDate : prevMp.birthDate,
                    birthdayGiftedYear: mp.birthdayGiftedYear > 0 ? mp.birthdayGiftedYear : prevMp.birthdayGiftedYear,
                  );
                }).toList();
                return ns.copyWith(
                  avatarData: ns.avatarData.isNotEmpty ? ns.avatarData : old.avatarData,
                  birthDate: ns.birthDate.isNotEmpty ? ns.birthDate : old.birthDate,
                  birthdayGiftedYear: ns.birthdayGiftedYear > 0 ? ns.birthdayGiftedYear : old.birthdayGiftedYear,
                  memberProfiles: mergedProfiles,
                );
              }).toList();
              setState(() {
                if (s != null) {
                  _settings = s.copyWith(
                    googleSyncUrl: s.googleSyncUrl.isNotEmpty ? s.googleSyncUrl : _settings.googleSyncUrl,
                    googleSyncKey: s.googleSyncKey.isNotEmpty ? s.googleSyncKey : _settings.googleSyncKey,
                    parentPortalUrl: s.parentPortalUrl.isNotEmpty ? s.parentPortalUrl : _settings.parentPortalUrl,
                  );
                }
                _students = mergedList;
                if (logs != null) _holidayLogs = logs;
              });
              await _storage.saveSettings(_settings);
              await _persistAll();
              _snack('Đã khôi phục dữ liệu thành công!');
            },
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.upload_file, color: Colors.indigo),
            title: const Text('Nhập danh sách Word / Excel / TXT'),
            subtitle: const Text('Thêm nhanh học viên từ .docx, .xlsx, .txt'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _importFromFile,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.celebration, color: Colors.deepPurple),
            title: const Text('Sự kiện sắp tới & Đếm ngược (Cổng PH)'),
            subtitle: Text(
              _settings.eventEnabled && _settings.eventTitle.isNotEmpty
                  ? '${_settings.eventTitle} (${_settings.eventDate.replaceAll('T', ' ')})'
                  : 'Tạo sự kiện, ảnh đại diện & đồng hồ đếm ngược cho phụ huynh',
            ),
            trailing: const Icon(Icons.edit),
            onTap: _editEventDialog,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.description, color: Color(0xFF4338CA)),
            title: const Text('Xuất danh sách Word (.docx) / PDF tùy chọn'),
            subtitle: const Text('Tự chọn cột muốn xuất (Họ tên, Học phí, SĐT, Khóa học...)'),
            trailing: const Icon(Icons.tune),
            onTap: _openCustomExportSheet,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.table_view, color: Colors.teal),
            title: const Text('Xuất báo cáo doanh thu Excel (.xlsx)'),
            subtitle: const Text('Tổng hợp học phí, công nợ, nợ buổi bù và tiến độ học'),
            trailing: const Icon(Icons.download),
            onTap: () async {
              await ReportBackupService.exportRevenueExcel(
                settings: _settings,
                students: _students,
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Lịch sử phụ huynh đăng nhập Cổng PH (${_parentLoginLogs.length})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (_parentLoginLogs.isNotEmpty)
              TextButton(
                onPressed: _openAllParentLogsSheet,
                child: const Text('Xem tất cả'),
              ),
          ],
        ),
        if (_parentLoginLogs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Chưa có lượt đăng nhập nào từ Cổng Phụ Huynh.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          )
        else
          ..._parentLoginLogs.take(8).map(
                (l) => Card(
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.visibility, color: Color(0xFF2563EB), size: 20),
                    title: Text(
                      '${l['studentName'] ?? ''}${(l['parentName'] ?? '').toString().isNotEmpty ? ' (${l['parentName']})' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    subtitle: Text(
                      '📱 ${((l['phone'] ?? '').toString().length == 9 && !(l['phone'] ?? '').toString().startsWith('0')) ? '0${l['phone']}' : (l['phone'] ?? '')} • ${l['device'] ?? ''}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: Text(
                      '${l['at'] ?? ''}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ),
                ),
              ),
        const SizedBox(height: 12),
        Text(
          'Lịch sử giao dịch học phí (${_paymentHistory.length})',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        if (_paymentHistory.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text('Chưa có giao dịch thu học phí nào.', style: TextStyle(fontSize: 12, color: Colors.grey)),
          )
        else
          ..._paymentHistory.take(15).map(
            (tx) => ListTile(
              dense: true,
              leading: Icon(
                tx.type == 'paid' ? Icons.arrow_downward : Icons.undo,
                color: tx.type == 'paid' ? Colors.green : Colors.orange,
              ),
              title: Text('${tx.studentName} • ${_currency.format(tx.amount)}'),
              subtitle: Text('${tx.courseName} • ${tx.date.replaceAll("T", " ").substring(0, tx.date.length >= 16 ? 16 : tx.date.length)}'),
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
            title: Text('${l.name} (${l.days >= 0 ? '+${l.days}' : '${l.days}'} ngày)'),
            subtitle: Text('${_df.format(l.appliedDate)} • ${l.affectedCount} khóa học'),
          ),
        ),
      ],
    );
  }

  Future<void> _launchExternalUrl(String raw) async {
    var u = raw.trim();
    if (u.isEmpty) return;
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'https://$u';
    }
    final uri = Uri.tryParse(u);
    if (uri == null) {
      _snack('Đường dẫn không hợp lệ.');
      return;
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      _snack('Không thể mở liên kết: $u');
    }
  }

  Widget _buildMediaLinkRow(String videoUrl, String sheetUrl, {String studentVideoUrl = ''}) {
    final v = videoUrl.trim();
    final sh = sheetUrl.trim();
    final sv = studentVideoUrl.trim();
    if (v.isEmpty && sh.isEmpty && sv.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          if (sv.isNotEmpty)
            FilledButton.tonalIcon(
              onPressed: () => _launchExternalUrl(sv),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD1FAE5),
                foregroundColor: const Color(0xFF065F46),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.download_rounded, size: 16),
              label: const Text('Video của bé (Drive)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          if (v.isNotEmpty)
            FilledButton.tonalIcon(
              onPressed: () => _launchExternalUrl(v),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFE4E6),
                foregroundColor: const Color(0xFFBE123C),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 16),
              label: const Text('Xem Video bài mẫu', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          if (sh.isNotEmpty)
            FilledButton.tonalIcon(
              onPressed: () => _launchExternalUrl(sh),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE0E7FF),
                foregroundColor: const Color(0xFF3730A3),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.library_music_outlined, size: 15),
              label: const Text('Mở Sheet nhạc', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }

  String _readinessLabel(String code) {
    if (code == 'ready') return '✅ Đã sẵn sàng';
    if (code == 'almost') return '🔵 Gần xong';
    return '🟡 Đang tập';
  }

  String _nextReadiness(String code) {
    if (code == 'preparing') return 'almost';
    if (code == 'almost') return 'ready';
    return 'preparing';
  }

  Color _readinessColor(String code) {
    if (code == 'ready') return const Color(0xFF047857);
    if (code == 'almost') return const Color(0xFF0369A1);
    return const Color(0xFFB45309);
  }

  Future<void> _openRecitalItemDialog({RecitalItem? existing, VoidCallback? onChanged}) async {
    final performerCtrl = TextEditingController(text: existing?.performerName ?? '');
    final pieceCtrl = TextEditingController(text: existing?.pieceName ?? '');
    final instCtrl = TextEditingController(text: existing?.instrument ?? 'Piano');
    final durCtrl = TextEditingController(text: '${existing?.durationMin ?? 3}');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    String backing = existing?.backingTrack ?? 'Không cần';
    String readiness = existing?.readiness ?? 'preparing';
    String studentId = existing?.studentId ?? '';

    const backingOpts = ['Không cần', 'Có nhạc beat / MP3', 'Thầy đệm đàn', 'Song tấu / Hòa tấu'];
    if (!backingOpts.contains(backing)) backing = 'Không cần';

    final activeChoices = <Map<String, String>>[];
    for (final s in _students.where((x) => !x.isDropped)) {
      if (s.isGroup && s.memberProfiles.isNotEmpty) {
        for (final m in s.memberProfiles) {
          if (m.name.trim().isNotEmpty) {
            activeChoices.add({'sid': s.id, 'name': m.name.trim(), 'piece': m.recitalPiece.trim()});
          }
        }
      } else {
        activeChoices.add({'sid': s.id, 'name': s.fullName.trim(), 'piece': s.recitalPiece.trim()});
      }
    }

    final saved = await showDialog<RecitalItem>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing != null ? '✏️ Sửa tiết mục biểu diễn' : '🎤 Thêm tiết mục biểu diễn'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (activeChoices.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Chọn nhanh từ học viên (tùy chọn)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: List.generate(
                      activeChoices.length,
                      (i) => DropdownMenuItem(
                        value: i,
                        child: Text(
                          activeChoices[i]['piece']!.isNotEmpty
                              ? '${activeChoices[i]['name']} — ${activeChoices[i]['piece']}'
                              : activeChoices[i]['name']!,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    onChanged: (idx) {
                      if (idx == null) return;
                      final c = activeChoices[idx];
                      studentId = c['sid'] ?? '';
                      performerCtrl.text = c['name'] ?? '';
                      if ((c['piece'] ?? '').isNotEmpty) pieceCtrl.text = c['piece']!;
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: performerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Học viên / Nhóm biểu diễn *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pieceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên tác phẩm biểu diễn *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: instCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nhạc cụ',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: durCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Phút',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: readiness,
                  decoration: const InputDecoration(
                    labelText: 'Độ sẵn sàng',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'preparing', child: Text('🟡 Đang tập')),
                    DropdownMenuItem(value: 'almost', child: Text('🔵 Gần xong')),
                    DropdownMenuItem(value: 'ready', child: Text('✅ Đã sẵn sàng')),
                  ],
                  onChanged: (v) => setS(() => readiness = v ?? 'preparing'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: backing,
                  decoration: const InputDecoration(
                    labelText: 'Nhạc đệm',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: backingOpts.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                  onChanged: (v) => setS(() => backing = v ?? 'Không cần'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú sân khấu / MC',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(
              onPressed: () {
                final perf = performerCtrl.text.trim();
                final pc = pieceCtrl.text.trim();
                if (perf.isEmpty || pc.isEmpty) return;
                final item = RecitalItem(
                  id: existing?.id ?? 'rec_${DateTime.now().millisecondsSinceEpoch}',
                  order: existing?.order ?? (_recitalItems.length + 1),
                  studentId: studentId,
                  performerName: perf,
                  pieceName: pc,
                  instrument: instCtrl.text.trim().isEmpty ? 'Piano' : instCtrl.text.trim(),
                  backingTrack: backing,
                  readiness: readiness,
                  durationMin: (int.tryParse(durCtrl.text.trim()) ?? 3).clamp(1, 30),
                  note: noteCtrl.text.trim(),
                );
                Navigator.pop(ctx, item);
              },
              child: const Text('Tiếp tục'),
            ),
          ],
        ),
      ),
    );
    if (saved == null || !mounted) return;
    final ok = await _showConfirmDialog(
      title: existing != null ? 'Xác nhận lưu thay đổi tiết mục' : 'Xác nhận thêm tiết mục',
      message: '${existing != null ? 'Lưu thay đổi cho' : 'Thêm vào chương trình'} tiết mục "${saved.pieceName}" — ${saved.performerName}?',
      cancelText: 'Quay lại',
      confirmText: existing != null ? 'Lưu thay đổi' : 'Thêm tiết mục',
    );
    if (!ok || !mounted) return;
    setState(() {
      if (existing != null) {
        final idx = _recitalItems.indexWhere((x) => x.id == existing.id);
        if (idx != -1) _recitalItems[idx] = saved;
      } else {
        _recitalItems.add(saved);
      }
      for (int i = 0; i < _recitalItems.length; i++) {
        _recitalItems[i] = _recitalItems[i].copyWith(order: i + 1);
      }
    });
    await _persistAll();
    onChanged?.call();
    _snack(existing != null ? 'Đã cập nhật tiết mục!' : 'Đã thêm tiết mục biểu diễn!');
  }

  Future<void> _openRecitalCoordinatorSheet() async {
    String filter = 'all';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final readyCount = _recitalItems.where((x) => x.readiness == 'ready').length;
          final almostCount = _recitalItems.where((x) => x.readiness == 'almost').length;
          final prepCount = _recitalItems.where((x) => x.readiness != 'ready' && x.readiness != 'almost').length;
          final totalMin = _recitalItems.fold<int>(0, (s, x) => s + x.durationMin);
          final visible = <MapEntry<int, RecitalItem>>[];
          for (int i = 0; i < _recitalItems.length; i++) {
            final it = _recitalItems[i];
            if (filter == 'all' || it.readiness == filter) {
              visible.add(MapEntry(i, it));
            }
          }

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.9,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (ctx, scrollCtrl) => Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFEA580C)]),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '🎤 Điều phối Biểu diễn (Recital)',
                              style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                      Text(
                        'Tổng ${_recitalItems.length} tiết mục (~$totalMin phút) • ✅ $readyCount • 🔵 $almostCount • 🟡 $prepCount',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFFB45309)),
                            onPressed: () async {
                              final existingKeys = _recitalItems
                                  .map((x) => '${x.performerName.trim().toLowerCase()}|${x.pieceName.trim().toLowerCase()}')
                                  .toSet();
                              int added = 0;
                              void tryAdd(String name, String piece, String sid, String cName) {
                                final nm = name.trim();
                                final pc = piece.trim();
                                if (nm.isEmpty || pc.isEmpty) return;
                                final k = '${nm.toLowerCase()}|${pc.toLowerCase()}';
                                if (existingKeys.contains(k)) return;
                                existingKeys.add(k);
                                _recitalItems.add(RecitalItem(
                                  id: 'rec_${DateTime.now().millisecondsSinceEpoch}_$added',
                                  order: _recitalItems.length + 1,
                                  studentId: sid,
                                  performerName: nm,
                                  pieceName: pc,
                                  instrument: cName.toLowerCase().contains('organ') ? 'Organ' : 'Piano',
                                ));
                                added++;
                              }
                              for (final s in _students.where((x) => !x.isDropped)) {
                                final cName = s.courses.isNotEmpty ? s.courses.first.courseName : '';
                                if (s.isGroup && s.memberProfiles.isNotEmpty) {
                                  for (final m in s.memberProfiles) {
                                    tryAdd(m.name, m.recitalPiece, s.id, cName);
                                  }
                                } else {
                                  tryAdd(s.fullName, s.recitalPiece, s.id, cName);
                                }
                              }
                              if (added > 0) {
                                setState(() {});
                                setModalState(() {});
                                await _persistAll();
                                _snack('Đã gom thêm $added tiết mục từ hồ sơ học viên!');
                              } else {
                                _snack('Chưa có học viên nào mới có Bài dự thi cuối năm.');
                              }
                            },
                            icon: const Icon(Icons.auto_awesome, size: 16),
                            label: const Text('Gom từ học viên', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E293B), foregroundColor: Colors.white),
                            onPressed: () => _openRecitalItemDialog(onChanged: () => setModalState(() {})),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Thêm tiết mục', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in const [
                          ['all', 'Tất cả'],
                          ['ready', '✅ Sẵn sàng'],
                          ['almost', '🔵 Gần xong'],
                          ['preparing', '🟡 Đang tập'],
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(entry[1], style: const TextStyle(fontSize: 12)),
                              selected: filter == entry[0],
                              onSelected: (_) => setModalState(() => filter = entry[0]),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Chưa có tiết mục nào. Bấm "Gom từ học viên" hoặc "Thêm tiết mục" để bắt đầu sắp xếp chương trình.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.black54),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                          itemCount: visible.length,
                          itemBuilder: (ctx, vi) {
                            final realIdx = visible[vi].key;
                            final it = visible[vi].value;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 15,
                                          backgroundColor: const Color(0xFFFEF3C7),
                                          child: Text('#${realIdx + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF92400E))),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(it.performerName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                        ),
                                        InkWell(
                                          onTap: () async {
                                            setState(() {
                                              _recitalItems[realIdx] = it.copyWith(readiness: _nextReadiness(it.readiness));
                                            });
                                            setModalState(() {});
                                            await _persistAll();
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: _readinessColor(it.readiness).withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              _readinessLabel(it.readiness),
                                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _readinessColor(it.readiness)),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text('🎵 ${it.pieceName}', style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF92400E))),
                                    const SizedBox(height: 4),
                                    Text(
                                      '🎹 ${it.instrument} • 🎧 ${it.backingTrack} • ⏱ ${it.durationMin} phút',
                                      style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                                    ),
                                    if (it.note.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text('📝 ${it.note}', style: const TextStyle(fontSize: 11.5, color: Colors.black87)),
                                    ],
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        IconButton(
                                          tooltip: 'Đưa lên trên',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: realIdx == 0
                                              ? null
                                              : () async {
                                                  setState(() {
                                                    final tmp = _recitalItems[realIdx];
                                                    _recitalItems[realIdx] = _recitalItems[realIdx - 1];
                                                    _recitalItems[realIdx - 1] = tmp;
                                                  });
                                                  setModalState(() {});
                                                  await _persistAll();
                                                },
                                          icon: const Icon(Icons.arrow_upward, size: 18),
                                        ),
                                        IconButton(
                                          tooltip: 'Đưa xuống dưới',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: realIdx == _recitalItems.length - 1
                                              ? null
                                              : () async {
                                                  setState(() {
                                                    final tmp = _recitalItems[realIdx];
                                                    _recitalItems[realIdx] = _recitalItems[realIdx + 1];
                                                    _recitalItems[realIdx + 1] = tmp;
                                                  });
                                                  setModalState(() {});
                                                  await _persistAll();
                                                },
                                          icon: const Icon(Icons.arrow_downward, size: 18),
                                        ),
                                        TextButton.icon(
                                          onPressed: () => _openRecitalItemDialog(existing: it, onChanged: () => setModalState(() {})),
                                          icon: const Icon(Icons.edit_outlined, size: 16),
                                          label: const Text('Sửa', style: TextStyle(fontSize: 12)),
                                        ),
                                        TextButton.icon(
                                          style: TextButton.styleFrom(foregroundColor: Colors.red),
                                          onPressed: () async {
                                            final ok = await _showConfirmDialog(
                                              title: 'Xác nhận xóa tiết mục',
                                              message: 'Bạn có chắc muốn xóa tiết mục "${it.pieceName}" (${it.performerName}) không?',
                                              cancelText: 'Hủy',
                                              confirmText: 'Xác nhận xóa',
                                              danger: true,
                                            );
                                            if (!ok) return;
                                            setState(() {
                                              _recitalItems.removeWhere((x) => x.id == it.id);
                                            });
                                            setModalState(() {});
                                            await _persistAll();
                                            _snack('Đã xóa tiết mục.');
                                          },
                                          icon: const Icon(Icons.delete_outline, size: 16),
                                          label: const Text('Xóa', style: TextStyle(fontSize: 12)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// 0 = Khóa đang học (active/preserved & đã bắt đầu), 1 = Khóa tiếp theo (chưa bắt đầu), 2 = Đã hoàn thành
  int _coursePriority(CourseEnrollment c) {
    if (c.status == CourseStatus.completed) return 2;
    final today = CourseEnrollment.dateOnly(DateTime.now());
    final start = CourseEnrollment.dateOnly(c.startDate);
    if (start.isAfter(today)) return 1;
    return 0;
  }

  List<CourseEnrollment> _sortedCourses(List<CourseEnrollment> list, [Student? student]) {
    int effPrio(CourseEnrollment c) {
      if (student != null && c.remainingDays() < 0 && _hasPaidFollowupCourse(student, c)) {
        return 2;
      }
      return _coursePriority(c);
    }
    final copy = List<CourseEnrollment>.from(list);
    copy.sort((a, b) {
      final pa = effPrio(a);
      final pb = effPrio(b);
      if (pa != pb) return pa.compareTo(pb);
      if (pa == 1) {
        // Khóa tiếp theo: sắp xếp ngày bắt đầu gần nhất lên trước
        return a.startDate.compareTo(b.startDate);
      }
      // Đang học hoặc Đã hoàn thành: mới nhất lên trước
      return b.endDate.compareTo(a.endDate);
    });
    return copy;
  }

  List<Widget> _buildStudentCoursesCollapsible(Student s, {bool inDetailSheet = false}) {
    final sorted = _sortedCourses(s.courses, s);
    if (sorted.isEmpty) return const [];
    final primary = sorted.first;
    final rest = sorted.length > 1 ? sorted.sublist(1) : const <CourseEnrollment>[];
    if (rest.isEmpty) {
      return [_buildCourseCard(s, primary, nested: true)];
    }

    final upcomingCount = rest.where((c) => _coursePriority(c) == 1).length;
    final completedCount = rest.where((c) => _coursePriority(c) == 2).length;
    final otherActiveCount = rest.length - upcomingCount - completedCount;

    final parts = <String>[];
    if (upcomingCount > 0) parts.add('$upcomingCount khóa tiếp theo');
    if (otherActiveCount > 0) parts.add('$otherActiveCount khóa khác');
    if (completedCount > 0) parts.add('$completedCount đã hoàn thành');
    final summaryText = parts.join(' • ');

    if (inDetailSheet) {
      bool localExpanded = false;
      return [
        _buildCourseCard(s, primary, nested: true),
        StatefulBuilder(
          builder: (ctx, setLocal) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setLocal(() => localExpanded = !localExpanded),
                child: Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade50.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.indigo.shade100),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.history_rounded, size: 16, color: Color(0xFF3730A3)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          localExpanded
                              ? 'Thu gọn lịch sử khóa học ($summaryText)'
                              : 'Xem thêm & Lịch sử khóa học ($summaryText)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3730A3),
                          ),
                        ),
                      ),
                      Icon(
                        localExpanded ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                        color: const Color(0xFF3730A3),
                      ),
                    ],
                  ),
                ),
              ),
              if (localExpanded)
                ...rest.map((c) => _buildCourseCard(s, c, nested: true)),
            ],
          ),
        ),
      ];
    }

    final isExpanded = _expandedCourseHistoryIds.contains(s.id);
    return [
      _buildCourseCard(s, primary, nested: true),
      InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          setState(() {
            if (isExpanded) {
              _expandedCourseHistoryIds.remove(s.id);
            } else {
              _expandedCourseHistoryIds.add(s.id);
            }
          });
        },
        child: Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.indigo.shade50.withOpacity(0.65),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.indigo.shade100),
          ),
          child: Row(
            children: [
              const Icon(Icons.history_rounded, size: 15, color: Color(0xFF3730A3)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isExpanded
                      ? 'Thu gọn lịch sử ($summaryText)'
                      : 'Lịch sử & Khóa khác ($summaryText)',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3730A3),
                  ),
                ),
              ),
              Icon(
                isExpanded ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: const Color(0xFF3730A3),
              ),
            ],
          ),
        ),
      ),
      if (isExpanded) ...rest.map((c) => _buildCourseCard(s, c, nested: true)),
    ];
  }
}
