import 'package:flutter/material.dart';
import '../models/student.dart';
import '../services/custom_export_service.dart';
import '../services/storage_service.dart';

class CustomExportSheet extends StatefulWidget {
  final AppSettings settings;
  final List<Student> students;

  const CustomExportSheet({
    super.key,
    required this.settings,
    required this.students,
  });

  @override
  State<CustomExportSheet> createState() => _CustomExportSheetState();
}

class _CustomExportSheetState extends State<CustomExportSheet> {
  late final TextEditingController _titleCtrl;
  String _scope = 'active';
  bool _showTotals = true;
  bool _splitFamily = true;
  bool _busy = false;

  final Set<String> _selectedKeys = {
    'stt',
    'name',
    'fee',
    'phone',
  };

  static const _scopes = [
    ('active', 'Đang học'),
    ('unpaid', 'Chưa đóng HP'),
    ('paid', 'Đã đóng HP'),
    ('paused', 'Bảo lưu'),
    ('dropped', 'Đã nghỉ học'),
    ('all', 'Tất cả'),
  ];

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: 'DANH SÁCH HỌC VIÊN');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(List<String> keys) {
    setState(() {
      _selectedKeys
        ..clear()
        ..addAll(keys);
    });
  }

  Future<void> _runExport(String mode) async {
    if (_selectedKeys.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn ít nhất 1 cột để xuất.')),
      );
      return;
    }
    final filtered = CustomExportService.filterStudents(widget.students, _scope);
    if (filtered.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không có học viên nào khớp với bộ lọc đã chọn.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final orderedKeys = CustomExportService.allColumns
          .where((c) => _selectedKeys.contains(c.key))
          .map((c) => c.key)
          .toList();
      String savedPath;
      if (mode == 'docx') {
        savedPath = await CustomExportService.exportDocx(
          settings: widget.settings,
          students: widget.students,
          selectedKeys: orderedKeys,
          scope: _scope,
          reportTitle: _titleCtrl.text.trim(),
          showTotals: _showTotals,
          splitFamilyMembers: _splitFamily,
        );
      } else {
        savedPath = await CustomExportService.exportPdf(
          settings: widget.settings,
          students: widget.students,
          selectedKeys: orderedKeys,
          scope: _scope,
          reportTitle: _titleCtrl.text.trim(),
          showTotals: _showTotals,
          splitFamilyMembers: _splitFamily,
          previewAndPrint: mode == 'print',
        );
      }
      if (!mounted) return;
      final fileName = savedPath.split('/').last;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xuất file: $fileName')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi xuất file: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matched = CustomExportService.filterStudents(widget.students, _scope);
    final headcount = matched.fold<int>(
      0,
      (sum, s) => sum + ((s.isGroup && s.members.isNotEmpty) ? s.members.length : 1),
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.description_outlined, color: Color(0xFF4338CA)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Xuất danh sách Word / PDF tùy chọn',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tiêu đề tài liệu',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Lọc học viên xuất:', style: TextStyle(fontWeight: FontWeight.w600)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${matched.length} hồ sơ ($headcount HV)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4338CA),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: _scopes.map((sc) {
                  final selected = _scope == sc.$1;
                  return ChoiceChip(
                    label: Text(sc.$2, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    onSelected: (_) => setState(() => _scope = sc.$1),
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Chọn các cột muốn xuất:', style: TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    'Đã chọn ${_selectedKeys.length} cột',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  ActionChip(
                    label: const Text('Tên + HP + SĐT', style: TextStyle(fontSize: 11.5)),
                    onPressed: () => _applyPreset(['stt', 'name', 'fee', 'phone']),
                    visualDensity: VisualDensity.compact,
                  ),
                  ActionChip(
                    label: const Text('Cơ bản (6 cột)', style: TextStyle(fontSize: 11.5)),
                    onPressed: () =>
                        _applyPreset(['stt', 'name', 'course', 'fee', 'phone', 'status']),
                    visualDensity: VisualDensity.compact,
                  ),
                  ActionChip(
                    label: const Text('Chọn tất cả', style: TextStyle(fontSize: 11.5)),
                    onPressed: () => _applyPreset(
                        CustomExportService.allColumns.map((e) => e.key).toList()),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: CustomExportService.allColumns.map((col) {
                  final isOn = _selectedKeys.contains(col.key);
                  return FilterChip(
                    label: Text(col.label, style: const TextStyle(fontSize: 12.5)),
                    selected: isOn,
                    onSelected: (v) => setState(() {
                      if (v) {
                        _selectedKeys.add(col.key);
                      } else {
                        _selectedKeys.remove(col.key);
                      }
                    }),
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Hiển thị dòng Tổng cộng cuối bảng', style: TextStyle(fontSize: 13)),
                value: _showTotals,
                onChanged: (v) => setState(() => _showTotals = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Tách từng thành viên nhóm gia đình ra dòng riêng',
                    style: TextStyle(fontSize: 13)),
                value: _splitFamily,
                onChanged: (v) => setState(() => _splitFamily = v),
              ),
              const SizedBox(height: 12),
              if (_busy)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1D4ED8),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => _runExport('docx'),
                        icon: const Icon(Icons.description, size: 18),
                        label: const Text('Xuất Word (.docx)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => _runExport('pdf'),
                        icon: const Icon(Icons.picture_as_pdf, size: 18),
                        label: const Text('Xuất PDF'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filledTonal(
                      tooltip: 'Xem & In PDF',
                      onPressed: () => _runExport('print'),
                      icon: const Icon(Icons.print),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
