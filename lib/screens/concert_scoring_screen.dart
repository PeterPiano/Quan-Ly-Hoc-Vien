import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/google_sync_service.dart';
import '../services/storage_service.dart';

const List<String> kConcertBrackets = [
  'Piano Cơ Bản',
  'Piano Nâng Cao',
  'Organ Cơ Bản',
  'Organ Nâng Cao',
];

const List<Map<String, dynamic>> kConcertSeed48 = [
  {'id': 'cs_1', 'bracket': 'Piano Cơ Bản', 'order': 1, 'name': 'Nguyễn Hải Miên', 'piece': 'Forever', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_2', 'bracket': 'Piano Cơ Bản', 'order': 2, 'name': 'Nguyễn Đức Khôi', 'piece': 'Women In Love', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_3', 'bracket': 'Piano Cơ Bản', 'order': 3, 'name': 'Nguyễn Tân An Khang', 'piece': 'Twinkle Twinkle Little Star', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_4', 'bracket': 'Piano Cơ Bản', 'order': 4, 'name': 'Vũ Ngọc Ân', 'piece': 'We Wish You A Merry Christmast', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_5', 'bracket': 'Piano Cơ Bản', 'order': 5, 'name': 'Trần Lê Bảo Ngọc', 'piece': 'Over And Over', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_6', 'bracket': 'Piano Cơ Bản', 'order': 6, 'name': 'Trần Phước Tiến', 'piece': 'Bụi Phấn', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_7', 'bracket': 'Piano Cơ Bản', 'order': 7, 'name': 'Cao Nguyễn Khánh My', 'piece': 'Romance', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_8', 'bracket': 'Piano Cơ Bản', 'order': 8, 'name': 'Lê Xuân Quyển', 'piece': 'Always With Me', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_9', 'bracket': 'Piano Cơ Bản', 'order': 9, 'name': 'Nguyễn Gia Hân', 'piece': 'Big Big World', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_10', 'bracket': 'Piano Cơ Bản', 'order': 10, 'name': 'Nguyễn Ngọc Anh', 'piece': 'Mary Had A Little Lamb', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_11', 'bracket': 'Piano Cơ Bản', 'order': 11, 'name': 'Lê Bảo Ngọc', 'piece': 'Happy Birthday', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_12', 'bracket': 'Piano Nâng Cao', 'order': 1, 'name': 'Tất Yến Phi', 'piece': 'La Maritza – Dòng Sông Tuổi Thơ', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_13', 'bracket': 'Piano Nâng Cao', 'order': 2, 'name': 'Tất Yên Khuê', 'piece': 'Merry go round Of Life', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_14', 'bracket': 'Piano Nâng Cao', 'order': 3, 'name': 'Trần Quang Minh', 'piece': 'Đã Lỡ Yêu Em Nhiều', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_15', 'bracket': 'Piano Nâng Cao', 'order': 4, 'name': 'Nguyễn Viên Thiên Kim', 'piece': 'Song From Secret Garden', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_16', 'bracket': 'Piano Nâng Cao', 'order': 5, 'name': 'Lê Ngọc Linh Đan', 'piece': 'Gặp Mẹ Trong Mơ', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_17', 'bracket': 'Piano Nâng Cao', 'order': 6, 'name': 'Nguyễn Trần Bảo Ngọc', 'piece': 'Love Story', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_18', 'bracket': 'Piano Nâng Cao', 'order': 7, 'name': 'Nguyễn Vũ Gia Hân', 'piece': 'Canon In C', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_19', 'bracket': 'Piano Nâng Cao', 'order': 8, 'name': 'Nguyễn Hoàng Phúc Khang', 'piece': 'Mariage D’amour', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_20', 'bracket': 'Piano Nâng Cao', 'order': 9, 'name': 'Ngô Thảo Vân', 'piece': 'Beautiful In White', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_21', 'bracket': 'Piano Nâng Cao', 'order': 10, 'name': 'Đỗ Anh Tài', 'piece': 'Kiss The Rain', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_22', 'bracket': 'Organ Cơ Bản', 'order': 1, 'name': 'Lê Ngọc Nhã Uyên', 'piece': 'Năm Ngón Tay Ngoan', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_23', 'bracket': 'Organ Cơ Bản', 'order': 2, 'name': 'Nguyễn Trần Hải Thịnh', 'piece': 'Silent Night', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_24', 'bracket': 'Organ Cơ Bản', 'order': 3, 'name': 'Nguyễn Cát Quỳnh Anh', 'piece': 'Tiếng Hát Thiên Thần', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_25', 'bracket': 'Organ Cơ Bản', 'order': 4, 'name': 'Đặng Quỳnh Châu', 'piece': 'Mẹ Yêu Không Nào', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_26', 'bracket': 'Organ Cơ Bản', 'order': 5, 'name': 'Nguyễn Ngọc Đan Vy', 'piece': 'Jingle Bell', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_27', 'bracket': 'Organ Cơ Bản', 'order': 6, 'name': 'Phan Linh Đinh Đan', 'piece': 'Ode To Joy', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_28', 'bracket': 'Organ Cơ Bản', 'order': 7, 'name': 'Phạm Minh Khôi', 'piece': 'Rain Rain Go Away', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_29', 'bracket': 'Organ Cơ Bản', 'order': 8, 'name': 'Nguyễn Dương An Nhiên', 'piece': 'Sắp Đến Tết Rồi', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_30', 'bracket': 'Organ Cơ Bản', 'order': 9, 'name': 'Lê Khánh Vy', 'piece': 'Chú ong tí hon', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_31', 'bracket': 'Organ Cơ Bản', 'order': 10, 'name': 'Nguyễn Ngọc Quỳnh Trâm', 'piece': 'Đàn Gà Trong Sân', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_32', 'bracket': 'Organ Cơ Bản', 'order': 11, 'name': 'Nguyễn Thị Thùy Nhung', 'piece': 'Độ Ta Không Độ Nàng', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_33', 'bracket': 'Organ Cơ Bản', 'order': 12, 'name': 'Nguyễn Thị Hà My', 'piece': 'Donna Donna', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_34', 'bracket': 'Organ Cơ Bản', 'order': 13, 'name': 'Trần Ngọc Huỳnh', 'piece': 'Đàn Gà Con', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_35', 'bracket': 'Organ Nâng Cao', 'order': 1, 'name': 'Trần Quang Anh', 'piece': 'Nhật Kí Của Mẹ', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_36', 'bracket': 'Organ Nâng Cao', 'order': 2, 'name': 'Lê Ngọc Linh Như', 'piece': 'Feliz Navedad', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_37', 'bracket': 'Organ Nâng Cao', 'order': 3, 'name': 'Đỗ Ngọc Minh Anh', 'piece': 'Cause I Love You', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_38', 'bracket': 'Organ Nâng Cao', 'order': 4, 'name': 'Nguyễn Trần Hải Thuận', 'piece': 'Cherry Cherry Lady', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_39', 'bracket': 'Organ Nâng Cao', 'order': 5, 'name': 'Nguyễn Trung Hiếu', 'piece': 'Besame Mucho', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_40', 'bracket': 'Organ Nâng Cao', 'order': 6, 'name': 'Trần Văn Quân', 'piece': 'Người Ấy', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_41', 'bracket': 'Organ Nâng Cao', 'order': 7, 'name': 'Gịp Nhật Phát', 'piece': 'Cánh Hồng Phai', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_42', 'bracket': 'Organ Nâng Cao', 'order': 8, 'name': 'Nguyễn Ngọc Trâm Anh', 'piece': 'Nữ Nhi Tình', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_43', 'bracket': 'Organ Nâng Cao', 'order': 9, 'name': 'Mã Hoàng Tiểu My', 'piece': 'Trail Of The Angles', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_44', 'bracket': 'Organ Nâng Cao', 'order': 10, 'name': 'Đặng Ngọc Khánh Ngân', 'piece': 'The Moon Represents My Heart', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_45', 'bracket': 'Organ Nâng Cao', 'order': 11, 'name': 'Trần Thị Trúc Vy', 'piece': 'Nơi Này Có Anh', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_46', 'bracket': 'Organ Nâng Cao', 'order': 12, 'name': 'Lê Đình Tuấn', 'piece': 'Giá Như', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_47', 'bracket': 'Organ Nâng Cao', 'order': 13, 'name': 'Trần Thị Ngọc Thùy', 'piece': 'Ngày Chưa Giông Bão', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
  {'id': 'cs_48', 'bracket': 'Organ Nâng Cao', 'order': 14, 'name': 'Nguyễn Ngọc Quỳnh Nhi', 'piece': 'Romeo and Juliet', 'tech': '', 'rhythm': '', 'expr': '', 'stage': '', 'note': ''},
];

Map<String, dynamic> createDefaultConcertScores() {
  return {
    'title': 'SPRING TIME – MINI CONCERT 2027',
    'enabled': true,
    'publishAwards': false,
    'ratingEnabled': true,
    'votingEnabled': true,
    'showVoteCounts': false,
    'votingDeadline': '',
    'judgeName': '',
    'currentStageId': '',
    'updatedAt': DateTime.now().toIso8601String(),
    'contestants': kConcertSeed48.map((e) => Map<String, dynamic>.from(e)).toList(),
  };
}

class _RankedContestant {
  final Map<String, dynamic> raw;
  final int order;
  final double? t;
  final double? r;
  final double? e;
  final double? s;
  final double? total;
  final double tieScore;
  int? rank;
  String award;

  _RankedContestant({
    required this.raw,
    required this.order,
    required this.t,
    required this.r,
    required this.e,
    required this.s,
    required this.total,
    required this.tieScore,
    this.rank,
    this.award = '',
  });
}

class ConcertScoringScreen extends StatefulWidget {
  final AppSettings settings;
  final Map<String, dynamic>? initialConcertScores;
  final Future<void> Function(Map<String, dynamic> scores, {bool pushCloud}) onSave;

  const ConcertScoringScreen({
    super.key,
    required this.settings,
    required this.initialConcertScores,
    required this.onSave,
  });

  @override
  State<ConcertScoringScreen> createState() => _ConcertScoringScreenState();
}

class _ConcertScoringScreenState extends State<ConcertScoringScreen>
    with SingleTickerProviderStateMixin {
  late Map<String, dynamic> _cs;
  late TabController _tabController;
  final TextEditingController _judgeCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  Timer? _pushTimer;
  Timer? _countdownTimer;
  Map<String, dynamic>? _votes;
  bool _loadingVotes = false;
  bool _exportingPng = false;
  bool _pushing = false;

  @override
  void initState() {
    super.initState();
    _cs = _normalizeScores(widget.initialConcertScores);
    _judgeCtrl.text = (_cs['judgeName'] as String?) ?? '';
    _tabController = TabController(length: 6, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 5 && _votes == null && !_loadingVotes) {
        _loadVotes(silent: true);
      }
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _pushTimer?.cancel();
    _countdownTimer?.cancel();
    _tabController.dispose();
    _judgeCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic> _normalizeScores(Map<String, dynamic>? input) {
    if (input == null || input['contestants'] is! List || (input['contestants'] as List).isEmpty) {
      return createDefaultConcertScores();
    }
    final copy = Map<String, dynamic>.from(input);
    copy['title'] = (copy['title'] as String?) ?? 'SPRING TIME – MINI CONCERT 2027';
    copy['enabled'] = copy['enabled'] != false;
    copy['publishAwards'] = copy['publishAwards'] == true;
    copy['ratingEnabled'] = copy['ratingEnabled'] != false;
    copy['votingEnabled'] = copy['votingEnabled'] != false;
    copy['showVoteCounts'] = copy['showVoteCounts'] == true;
    copy['votingDeadline'] = (copy['votingDeadline'] as String?) ?? '';
    copy['judgeName'] = (copy['judgeName'] as String?) ?? '';
    copy['currentStageId'] = (copy['currentStageId'] as String?) ?? '';
    copy['contestants'] = (copy['contestants'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return copy;
  }

  List<Map<String, dynamic>> get _contestants =>
      (_cs['contestants'] as List).cast<Map<String, dynamic>>();

  double? _parseScore(dynamic v) {
    if (v == null) return null;
    final str = v.toString().trim().replaceAll(',', '.');
    if (str.isEmpty) return null;
    final n = double.tryParse(str);
    if (n == null) return null;
    final clamped = n.clamp(0.0, 10.0);
    return (clamped * 100).round() / 100.0;
  }

  List<_RankedContestant> _computeBracket(String bracket) {
    final filtered = _contestants
        .where((c) => (c['bracket'] ?? '').toString() == bracket)
        .toList();
    filtered.sort((a, b) =>
        ((num.tryParse(a['order'].toString()) ?? 0))
            .compareTo(num.tryParse(b['order'].toString()) ?? 0));

    final list = <_RankedContestant>[];
    for (int i = 0; i < filtered.length; i++) {
      final c = filtered[i];
      final t = _parseScore(c['tech']);
      final r = _parseScore(c['rhythm']);
      final ex = _parseScore(c['expr']);
      final st = _parseScore(c['stage']);
      final hasAny = t != null || r != null || ex != null || st != null;
      final total = hasAny
          ? (((t ?? 0) + (r ?? 0) + (ex ?? 0) + (st ?? 0)) * 100).round() / 100.0
          : null;
      final orderNum = int.tryParse(c['order'].toString()) ?? (i + 1);
      final tieScore = total != null
          ? total +
              (t ?? 0) * 0.001 +
              (r ?? 0) * 0.00001 +
              (ex ?? 0) * 0.0000001 -
              orderNum * 0.000000001
          : -1.0;
      list.add(_RankedContestant(
        raw: c,
        order: orderNum,
        t: t,
        r: r,
        e: ex,
        s: st,
        total: total,
        tieScore: tieScore,
      ));
    }

    final scored = list.where((x) => x.total != null).toList()
      ..sort((a, b) => b.tieScore.compareTo(a.tieScore));
    for (int i = 0; i < scored.length; i++) {
      scored[i].rank = i + 1;
      scored[i].award = i == 0
          ? 'Giải Nhất'
          : i == 1
              ? 'Giải Nhì'
              : i == 2
                  ? 'Giải Ba'
                  : 'Khuyến Khích';
    }
    return list;
  }

  String _fmtNum(double? v) {
    if (v == null) return '—';
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toString();
  }

  void _scheduleSave({bool immediateCloud = false}) {
    _cs['updatedAt'] = DateTime.now().toIso8601String();
    widget.onSave(_cs, pushCloud: immediateCloud);
    if (!immediateCloud) {
      _pushTimer?.cancel();
      _pushTimer = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) widget.onSave(_cs, pushCloud: true);
      });
    }
  }

  Future<void> _pushNow() async {
    setState(() => _pushing = true);
    _cs['updatedAt'] = DateTime.now().toIso8601String();
    await widget.onSave(_cs, pushCloud: true);
    if (!mounted) return;
    setState(() => _pushing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('☁️ Đã đẩy bảng điểm & cấu hình bình chọn lên Cổng PH!')),
    );
  }

  Future<void> _loadVotes({bool silent = false}) async {
    if (!widget.settings.hasGoogleSync) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chưa cấu hình URL Google Apps Script trong Cài đặt.')),
        );
      }
      return;
    }
    setState(() => _loadingVotes = true);
    final v = await GoogleSyncService.fetchConcertVotesAdmin(widget.settings);
    if (!mounted) return;
    setState(() {
      _loadingVotes = false;
      if (v != null) _votes = v;
    });
    if (!silent) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(v != null
              ? '❤️ Đã tải kết quả bình chọn (${v['totalVotes'] ?? 0} phiếu).'
              : 'Không tải được bình chọn — kiểm tra Apps Script V6.9.'),
        ),
      );
    }
  }

  Future<void> _resetVotes() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa phiếu bình chọn thử?'),
        content: const Text('Toàn bộ phiếu bình chọn trên sheet BinhChonConcert sẽ bị xóa sạch.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa sạch'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _loadingVotes = true);
    final v = await GoogleSyncService.resetConcertVotesAdmin(widget.settings);
    if (!mounted) return;
    setState(() {
      _loadingVotes = false;
      if (v != null) _votes = v;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('🗑️ Đã xóa sạch toàn bộ phiếu bình chọn!')),
    );
  }

  Future<void> _fillSampleScores() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Điền điểm mẫu (Test)?'),
        content: const Text('Điền điểm ngẫu nhiên (7.5 – 10.0) cho cả 48 thí sinh để xem thử xếp hạng & xuất ảnh PNG cho MC.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Điền mẫu')),
        ],
      ),
    );
    if (ok != true) return;
    final rng = Random();
    const pool = [7.5, 8, 8, 8.5, 8.5, 9, 9, 9.5, 9.5, 10];
    setState(() {
      for (final c in _contestants) {
        c['tech'] = pool[rng.nextInt(pool.length)];
        c['rhythm'] = pool[rng.nextInt(pool.length)];
        c['expr'] = pool[rng.nextInt(pool.length)];
        c['stage'] = pool[rng.nextInt(pool.length)];
      }
    });
    _scheduleSave(immediateCloud: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('🎲 Đã điền điểm mẫu cho cả 48 thí sinh & đồng bộ!')),
      );
    }
  }

  Future<void> _clearAllScores() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa trắng toàn bộ điểm?'),
        content: const Text('Tất cả điểm số và ghi chú của cả 48 thí sinh sẽ được đưa về trống để chấm thật.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa trắng'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      for (final c in _contestants) {
        c['tech'] = '';
        c['rhythm'] = '';
        c['expr'] = '';
        c['stage'] = '';
        c['note'] = '';
      }
      _cs['currentStageId'] = '';
      _cs['publishAwards'] = false;
    });
    _scheduleSave(immediateCloud: true);
    if (widget.settings.hasGoogleSync) {
      final clearedV = await GoogleSyncService.resetConcertVotesAdmin(widget.settings);
      final clearedR = await GoogleSyncService.resetConcertRatingsAdmin(widget.settings);
      if (mounted) {
        setState(() {
          if (clearedV != null) _votes = clearedV;
          if (_votes != null && clearedR != null) _votes!['_ratings'] = clearedR;
        });
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('🧹 Đã xóa trắng toàn bộ điểm của 48 thí sinh!')),
      );
    }
  }

  Future<void> _resetSeed48() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cập nhật 48 thí sinh?'),
        content: const Text('Nạp lại danh sách 48 thí sinh mới nhất (giữ nguyên điểm số đã chấm cho các em trùng tên).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cập nhật')),
        ],
      ),
    );
    if (ok != true) return;
    final oldByName = <String, Map<String, dynamic>>{};
    for (final c in _contestants) {
      final k = (c['name'] ?? '').toString().trim().toLowerCase();
      if (k.isNotEmpty) oldByName[k] = c;
    }
    final merged = kConcertSeed48.map((seed) {
      final k = (seed['name'] ?? '').toString().trim().toLowerCase();
      final prev = oldByName[k] ?? (k == 'tất yên khuê' ? oldByName['tất yến khuê'] : null);
      final m = Map<String, dynamic>.from(seed);
      if (prev != null) {
        m['tech'] = prev['tech'] ?? '';
        m['rhythm'] = prev['rhythm'] ?? '';
        m['expr'] = prev['expr'] ?? '';
        m['stage'] = prev['stage'] ?? '';
        m['note'] = prev['note'] ?? '';
      }
      return m;
    }).toList();
    setState(() => _cs['contestants'] = merged);
    _scheduleSave(immediateCloud: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Đã cập nhật đủ 48 thí sinh (4 bảng)!')),
      );
    }
  }

  Future<void> _addContestantDialog() async {
    String bracket = _tabController.index < 4 ? kConcertBrackets[_tabController.index] : kConcertBrackets.first;
    final nameCtrl = TextEditingController();
    final pieceCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Thêm thí sinh mới'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: bracket,
                decoration: const InputDecoration(labelText: 'Bảng thi', border: OutlineInputBorder()),
                items: kConcertBrackets
                    .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                    .toList(),
                onChanged: (v) => setDlg(() => bracket = v ?? bracket),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Họ và tên', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pieceCtrl,
                decoration: const InputDecoration(labelText: 'Tác phẩm dự thi', border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Thêm')),
          ],
        ),
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    final maxOrder = _contestants
        .where((c) => c['bracket'] == bracket)
        .fold<int>(0, (m, c) => max(m, int.tryParse(c['order'].toString()) ?? 0));
    setState(() {
      _contestants.add({
        'id': 'cs_${DateTime.now().millisecondsSinceEpoch}',
        'bracket': bracket,
        'order': maxOrder + 1,
        'name': nameCtrl.text.trim(),
        'piece': pieceCtrl.text.trim(),
        'tech': '',
        'rhythm': '',
        'expr': '',
        'stage': '',
        'note': '',
      });
    });
    _scheduleSave(immediateCloud: true);
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final curStr = (_cs['votingDeadline'] as String?) ?? '';
    final cur = DateTime.tryParse(curStr)?.toLocal() ?? now.add(const Duration(minutes: 10));
    final date = await showDatePicker(
      context: context,
      initialDate: cur,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(cur),
    );
    if (time == null || !mounted) return;
    final chosen = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      _cs['votingEnabled'] = true;
      _cs['votingDeadline'] = chosen.toUtc().toIso8601String();
    });
    _scheduleSave(immediateCloud: true);
  }

  void _setQuickDeadline(int minutes) {
    setState(() {
      _cs['votingEnabled'] = true;
      _cs['votingDeadline'] =
          DateTime.now().add(Duration(minutes: minutes)).toUtc().toIso8601String();
    });
    _scheduleSave(immediateCloud: true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('⏰ Đã mở bình chọn trong $minutes phút & đồng bộ!')),
    );
  }

  String _deadlineStatusText() {
    if (_cs['votingEnabled'] != true) return '🔒 Đang đóng';
    final dl = (_cs['votingDeadline'] as String?) ?? '';
    if (dl.isEmpty) return '∞ Đang mở (chưa đặt giờ đóng)';
    final dt = DateTime.tryParse(dl);
    if (dt == null) return '';
    final diff = dt.difference(DateTime.now());
    if (diff.isNegative) return '⛔ Đã hết giờ bình chọn';
    return '⏳ Còn ${diff.inMinutes + 1} phút';
  }

  Future<void> _exportAwardsPngAndShare() async {
    setState(() => _exportingPng = true);
    try {
      if (_votes == null && widget.settings.hasGoogleSync) {
        _votes = await GoogleSyncService.fetchConcertVotesAdmin(widget.settings);
      }

      const double w = 1240;
      const double pad = 48;
      const double innerW = w - pad * 2;

      final bracketsData = kConcertBrackets.map((b) {
        final ranked = _computeBracket(b).where((x) => x.rank != null).toList()
          ..sort((a, b2) => a.rank!.compareTo(b2.rank!));
        final first = ranked.where((x) => x.rank == 1).firstOrNull;
        final second = ranked.where((x) => x.rank == 2).firstOrNull;
        final third = ranked.where((x) => x.rank == 3).firstOrNull;
        final cons = ranked.where((x) => (x.rank ?? 0) >= 4).toList();
        return (bracket: b, first: first, second: second, third: third, cons: cons);
      }).toList();

      final topVotes = (_votes?['topList'] is List)
          ? _sortVotesWithTieBreaker(_votes!['topList'] as List).take(3).toList()
          : <Map<String, dynamic>>[];
      final totalVotes = (_votes?['totalVotes'] as num?)?.toInt() ?? 0;
      final totalVoters = (_votes?['totalVoters'] as num?)?.toInt() ?? 0;
      final rMapPng = _votes?['_ratings'] is Map ? Map<String, dynamic>.from(_votes!['_ratings'] as Map) : null;
      final rTopPng = (rMapPng?['topList'] is List)
          ? (rMapPng!['topList'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      final Map<String, dynamic>? topRating = rTopPng.isNotEmpty ? rTopPng.first : null;
      final double starExtraH = topRating != null ? 74 : 0;

      // Helper to layout text cleanly
      TextPainter makeTp(String text, TextStyle style, {double maxW = innerW - 60, TextAlign align = TextAlign.left}) {
        final tp = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
          textAlign: align,
        );
        tp.layout(maxWidth: maxW);
        return tp;
      }

      // Measure consolation card height dynamically
      double consContentH = 0;
      final consPainters = <Map<String, dynamic>>[];
      for (final d in bracketsData) {
        final line = d.cons.isNotEmpty
            ? d.cons.map((x) => '${x.raw['name']} (${_fmtNum(x.total)}đ)').join('  •  ')
            : '—';
        final tp = makeTp(line, const TextStyle(fontSize: 21, color: Color(0xFF1E293B), fontWeight: FontWeight.w600), maxW: innerW - 68);
        consPainters.add({'bracket': d.bracket, 'count': d.cons.length, 'tp': tp});
        consContentH += 34 + tp.height + 16;
      }
      final double consCardH = 82 + consContentH + 16;
      const double tierCardH = 82 + 4 * 66 + 22;
      final double favCardH = (topVotes.isNotEmpty ? (90 + topVotes.length * 68 + 30) : 138) + starExtraH;
      const double headerH = 215;
      const double footerH = 86;
      const double gap = 26;
      final double totalH = headerH + gap + consCardH + gap + (tierCardH + gap) * 3 + favCardH + footerH;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, totalH));

      // Background gradient
      final bgPaint = Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          Offset(w, totalH),
          const [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF311042)],
          const [0.0, 0.5, 1.0],
        );
      canvas.drawRect(Rect.fromLTWH(0, 0, w, totalH), bgPaint);

      // Top gold accent bar
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, w, 14),
        Paint()..color = const Color(0xFFF59E0B),
      );

      // Header
      final h1 = makeTp(
        'HÙNG MUSIC ACADEMY  •  HỌC HÔM NAY TỎA SÁNG NGÀY MAI',
        const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFFFDE047)),
        maxW: w - 80,
        align: TextAlign.center,
      );
      h1.paint(canvas, Offset((w - h1.width) / 2, 46));

      final h2 = makeTp(
        'DANH SÁCH GIẢI THƯỞNG CONCERT 2027',
        const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: Colors.white),
        maxW: w - 80,
        align: TextAlign.center,
      );
      h2.paint(canvas, Offset((w - h2.width) / 2, 90));

      final now = DateTime.now();
      final nowStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} ${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
      final h3 = makeTp(
        'Thứ tự MC đọc: Khuyến Khích → 4 Giải Ba → 4 Giải Nhì → 4 Giải Nhất → Yêu Thích Nhất  •  $nowStr',
        const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Color(0xFFCBD5E1)),
        maxW: w - 80,
        align: TextAlign.center,
      );
      h3.paint(canvas, Offset((w - h3.width) / 2, 152));

      double y = headerH + gap;

      // 1. GIẢI KHUYẾN KHÍCH
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(pad, y, innerW, consCardH), const Radius.circular(24)),
        Paint()..color = Colors.white,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(pad, y, innerW, 64), const Radius.circular(24)),
        Paint()..color = const Color(0xFF047857),
      );
      canvas.drawRect(Rect.fromLTWH(pad, y + 36, innerW, 28), Paint()..color = const Color(0xFF047857));
      final totalCons = bracketsData.fold<int>(0, (s, d) => s + d.cons.length);
      final cTitle = makeTp(
        '1.  GIẢI KHUYẾN KHÍCH  ($totalCons thí sinh)',
        const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: Colors.white),
      );
      cTitle.paint(canvas, Offset(pad + 28, y + 16));

      double cy = y + 84;
      for (final cp in consPainters) {
        final bt = makeTp(
          '• ${cp['bracket']} (${cp['count']}):',
          const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF065F46)),
        );
        bt.paint(canvas, Offset(pad + 28, cy));
        cy += 32;
        final tp = cp['tp'] as TextPainter;
        tp.paint(canvas, Offset(pad + 36, cy));
        cy += tp.height + 16;
      }
      y += consCardH + gap;

      // Helper for Tiers 2, 3, 4
      void drawTier(String title, Color hdr, Color rowBg, Color border, Color tagCol, _RankedContestant? Function(dynamic d) pick) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(pad, y, innerW, tierCardH), const Radius.circular(24)),
          Paint()..color = Colors.white,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(pad, y, innerW, 64), const Radius.circular(24)),
          Paint()..color = hdr,
        );
        canvas.drawRect(Rect.fromLTWH(pad, y + 36, innerW, 28), Paint()..color = hdr);
        final tt = makeTp(title, const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: Colors.white));
        tt.paint(canvas, Offset(pad + 28, y + 16));

        double ry = y + 80;
        for (final d in bracketsData) {
          final item = pick(d);
          final rr = RRect.fromRectAndRadius(Rect.fromLTWH(pad + 22, ry, innerW - 44, 56), const Radius.circular(14));
          canvas.drawRRect(rr, Paint()..color = rowBg);
          canvas.drawRRect(
            rr,
            Paint()
              ..color = border
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          final btp = makeTp(d.bracket, TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: tagCol), maxW: 210);
          btp.paint(canvas, Offset(pad + 40, ry + 16));

          if (item != null) {
            final ntp = makeTp(item.raw['name'].toString(), const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)), maxW: 310);
            ntp.paint(canvas, Offset(pad + 255, ry + 15));

            final pieceStr = (item.raw['piece'] ?? '').toString();
            final ptp = makeTp(
              pieceStr.isNotEmpty ? '— $pieceStr' : '',
              const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
              maxW: 350,
            );
            ptp.paint(canvas, Offset(pad + 575, ry + 17));

            final stp = makeTp(
              '${_fmtNum(item.total)} / 40đ',
              const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Color(0xFF3730A3)),
              maxW: 160,
              align: TextAlign.right,
            );
            stp.paint(canvas, Offset(pad + innerW - 40 - stp.width, ry + 15));
          } else {
            final etp = makeTp('(Chưa chấm điểm)', const TextStyle(fontSize: 20, fontStyle: FontStyle.italic, color: Color(0xFF94A3B8)));
            etp.paint(canvas, Offset(pad + 255, ry + 16));
          }
          ry += 66;
        }
        y += tierCardH + gap;
      }

      drawTier('2.  4 GIẢI BA (TOÀN CHƯƠNG TRÌNH)', const Color(0xFFC2410C), const Color(0xFFFFEDD5), const Color(0xFFF97316), const Color(0xFF9A3412), (d) => d.third);
      drawTier('3.  4 GIẢI NHÌ (TOÀN CHƯƠNG TRÌNH)', const Color(0xFF334155), const Color(0xFFF1F5F9), const Color(0xFF94A3B8), const Color(0xFF334155), (d) => d.second);
      drawTier('4.  4 GIẢI NHẤT (TOÀN CHƯƠNG TRÌNH)', const Color(0xFFB45309), const Color(0xFFFEF3C7), const Color(0xFFF59E0B), const Color(0xFF92400E), (d) => d.first);

      // 5. FAVORITE PERFORMANCE
      final favRR = RRect.fromRectAndRadius(Rect.fromLTWH(pad, y, innerW, favCardH), const Radius.circular(24));
      canvas.drawRRect(favRR, Paint()..color = const Color(0xFFFFF1F2));
      canvas.drawRRect(favRR, Paint()..color = const Color(0xFFFB7185)..style = PaintingStyle.stroke..strokeWidth = 3);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(pad, y, innerW, 64), const Radius.circular(24)), Paint()..color = const Color(0xFFE11D48));
      canvas.drawRect(Rect.fromLTWH(pad, y + 36, innerW, 28), Paint()..color = const Color(0xFFE11D48));
      final fTitle = makeTp(
        '5.  TIẾT MỤC ĐƯỢC YÊU THÍCH NHẤT (PHỤ HUYNH BÌNH CHỌN)',
        const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: Colors.white),
      );
      fTitle.paint(canvas, Offset(pad + 28, y + 17));

      if (topVotes.isNotEmpty) {
        double vy = y + 84;
        for (int i = 0; i < topVotes.length; i++) {
          final tv = topVotes[i];
          final vrr = RRect.fromRectAndRadius(Rect.fromLTWH(pad + 22, vy, innerW - 44, 58), const Radius.circular(14));
          canvas.drawRRect(vrr, Paint()..color = i == 0 ? const Color(0xFFFFE4E6) : Colors.white);
          canvas.drawRRect(vrr, Paint()..color = i == 0 ? const Color(0xFFE11D48) : const Color(0xFFFDA4AF)..style = PaintingStyle.stroke..strokeWidth = 2);
          final rtp = makeTp('HẠNG ${i + 1}', const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Color(0xFFBE123C)));
          rtp.paint(canvas, Offset(pad + 40, vy + 17));
          final ntp = makeTp('${tv['name'] ?? ''}', const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)), maxW: 320);
          ntp.paint(canvas, Offset(pad + 165, vy + 16));
          final btp = makeTp('${tv['bracket'] ?? ''} • ${tv['piece'] ?? ''}', const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Color(0xFF475569)), maxW: 380);
          btp.paint(canvas, Offset(pad + 495, vy + 18));
          final ctp = makeTp('${tv['count'] ?? 0} phiếu', const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Color(0xFFBE123C)), align: TextAlign.right, maxW: 160);
          ctp.paint(canvas, Offset(pad + innerW - 40 - ctp.width, vy + 16));
          vy += 68;
        }
        final stp = makeTp(
          'Tổng cộng: $totalVotes phiếu từ $totalVoters gia đình (tối đa 3 phiếu/GĐ • đã chặn tự bầu con mình)',
          const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Color(0xFF9F1239)),
          maxW: innerW - 40,
          align: TextAlign.center,
        );
        stp.paint(canvas, Offset(pad + (innerW - stp.width) / 2, vy + 4));
      } else {
        final emp = makeTp(
          'Chưa có dữ liệu bình chọn — mở tab "Bình chọn PH" tải kết quả trước khi xuất ảnh.',
          const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: Color(0xFF9F1239)),
          maxW: innerW - 60,
          align: TextAlign.center,
        );
        emp.paint(canvas, Offset(pad + (innerW - emp.width) / 2, y + 86));
      }

      if (topRating != null) {
        final double pillY = y + favCardH - 70;
        final pillRR = RRect.fromRectAndRadius(Rect.fromLTWH(pad + 22, pillY, innerW - 44, 54), const Radius.circular(14));
        canvas.drawRRect(pillRR, Paint()..color = const Color(0xFFFEF3C7));
        canvas.drawRRect(
          pillRR,
          Paint()
            ..color = const Color(0xFFF59E0B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        final avgStr = ((topRating['avg'] as num?)?.toDouble() ?? 0).toStringAsFixed(2);
        final starTp = makeTp(
          '⭐ CẢM XÚC CAO NHẤT (CHẤM SAO): ${topRating['name'] ?? ''} (${topRating['bracket'] ?? ''})  —  ⭐ $avgStr/5 (${topRating['count'] ?? 0} lượt)',
          const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF92400E)),
          maxW: innerW - 76,
          align: TextAlign.center,
        );
        starTp.paint(canvas, Offset(pad + (innerW - starTp.width) / 2, pillY + (54 - starTp.height) / 2));
      }

      final ftp = makeTp(
        'Hùng Music Academy  •  Hotline: 0964 927 464 (Thầy Hùng)  •  BGK: ${(_cs['judgeName'] as String?)?.isNotEmpty == true ? _cs['judgeName'] : 'Ban Giám Khảo'}',
        const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Color(0xFF94A3B8)),
        maxW: w - 80,
        align: TextAlign.center,
      );
      ftp.paint(canvas, Offset((w - ftp.width) / 2, totalH - 52));

      final picture = recorder.endRecording();
      final img = await picture.toImage(w.toInt(), totalH.toInt());
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('Không tạo được dữ liệu ảnh PNG');

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/Ket_Qua_Giai_Concert_2027_MC.png');
      await file.writeAsBytes(byteData.buffer.asUint8List());

      await Share.shareXFiles(
        [XFile(file.path)],
        text: '🏆 Danh sách Giải thưởng Concert 2027 (Khuyến Khích → 4 Giải Ba → 4 Giải Nhì → 4 Giải Nhất → Yêu Thích Nhất) — Hùng Music Academy',
      );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi xuất ảnh PNG: $err')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingPng = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalTs = _contestants.length;
    int scoredTs = 0;
    double highest = 0;
    for (final b in kConcertBrackets) {
      for (final x in _computeBracket(b)) {
        if (x.total != null) {
          scoredTs++;
          if (x.total! > highest) highest = x.total!;
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('🏆 Chấm điểm Live Concert 2027', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF3730A3),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Xuất ảnh PNG gửi Zalo cho MC',
            onPressed: _exportingPng ? null : _exportAwardsPngAndShare,
            icon: _exportingPng
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.image_outlined),
          ),
          IconButton(
            tooltip: 'Đẩy điểm Live ngay',
            onPressed: _pushing ? null : _pushNow,
            icon: _pushing
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.cloud_upload_outlined),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: const Color(0xFFFDE047),
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            ...kConcertBrackets.map((b) {
              final rows = _computeBracket(b);
              final done = rows.where((x) => x.total != null).length;
              return Tab(text: '$b ($done/${rows.length})');
            }),
            const Tab(text: '🏆 Tổng Kết'),
            Tab(text: '❤️ Bình chọn${_votes != null ? ' (${_votes!['totalVotes'] ?? 0})' : ''}'),
          ],
        ),
      ),
      body: Column(
        children: [
          _buildControlPanel(totalTs, scoredTs, highest),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                ...kConcertBrackets.map((b) => _buildBracketTab(b)),
                _buildSummaryTab(),
                _buildVotesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _stageOrderedList() {
    final list = (_cs['contestants'] as List?) ?? [];
    final ordered = <Map<String, dynamic>>[];
    for (final b in kConcertBrackets) {
      final group = list
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((c) => c['bracket'] == b)
          .toList()
        ..sort((a, b2) => ((a['order'] as num?)?.toInt() ?? 0).compareTo((b2['order'] as num?)?.toInt() ?? 0));
      ordered.addAll(group);
    }
    return ordered;
  }

  void _setStageId(String id) {
    setState(() => _cs['currentStageId'] = id);
    _scheduleSave(immediateCloud: true);
  }

  void _stepStage(int delta) {
    final ordered = _stageOrderedList();
    if (ordered.isEmpty) return;
    final curId = (_cs['currentStageId'] ?? '').toString();
    final idx = ordered.indexWhere((x) => (x['id'] ?? '').toString() == curId);
    int nextIdx;
    if (idx == -1) {
      nextIdx = delta >= 0 ? 0 : ordered.length - 1;
    } else {
      nextIdx = idx + delta;
    }
    if (nextIdx < 0) nextIdx = 0;
    if (nextIdx >= ordered.length) {
      _setStageId('');
      return;
    }
    final target = ordered[nextIdx];
    final bIdx = kConcertBrackets.indexOf((target['bracket'] ?? '').toString());
    if (bIdx >= 0 && _tabController.index < 4) {
      _tabController.animateTo(bIdx);
    }
    _setStageId((target['id'] ?? '').toString());
  }

  Widget _buildStageLiveCard() {
    final ordered = _stageOrderedList();
    final curId = (_cs['currentStageId'] ?? '').toString();
    final idx = curId.isEmpty ? -1 : ordered.indexWhere((x) => (x['id'] ?? '').toString() == curId);
    final cur = idx >= 0 ? ordered[idx] : null;
    final next1 = (idx >= 0 && idx + 1 < ordered.length)
        ? ordered[idx + 1]
        : (idx == -1 && ordered.isNotEmpty ? ordered[0] : null);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDA4AF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('🎬 Điều khiển Sân khấu Live (Báo lên Cổng PH)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF9F1239))),
          const SizedBox(height: 3),
          Text(
            cur != null
                ? '🔴 ĐANG DIỄN (#${idx + 1}/${ordered.length}): ${cur['name']} (${cur['bracket']})'
                : 'Chưa bật thí sinh đang diễn — bấm ▶ Bắt đầu #1 hoặc nút 🎤 ở từng thí sinh.',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF881337)),
          ),
          if (next1 != null)
            Text(
              '⏭️ Chuẩn bị: #${idx >= 0 ? idx + 2 : 1} ${next1['name']} (${next1['bracket']})',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(
                onPressed: () => _stepStage(-1),
                icon: const Icon(Icons.skip_previous, size: 15),
                label: const Text('Lùi', style: TextStyle(fontSize: 11)),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                onPressed: () => _stepStage(1),
                icon: const Icon(Icons.play_arrow, size: 16),
                label: Text(cur != null ? 'Mời tiết mục kế tiếp' : 'Bắt đầu #1', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
              ),
              if (cur != null)
                OutlinedButton.icon(
                  onPressed: () => _setStageId(''),
                  icon: const Icon(Icons.stop, size: 15, color: Colors.red),
                  label: const Text('Tắt Live', style: TextStyle(fontSize: 11, color: Colors.red)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildControlPanel(int totalTs, int scoredTs, double highest) {
    return Container(
      color: const Color(0xFFEEF2FF),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStageLiveCard(),
          ExpansionTile(
        tilePadding: EdgeInsets.zero,
        initiallyExpanded: false,
        title: Text(
          'Đã chấm: $scoredTs/$totalTs • Cao nhất: ${highest > 0 ? '${_fmtNum(highest)}/40' : '—'} • ${_deadlineStatusText()}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF1E1B4B)),
        ),
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              FilterChip(
                selected: _cs['enabled'] == true,
                label: const Text('📡 Hiện Live Cổng PH', style: TextStyle(fontSize: 11)),
                onSelected: (v) {
                  setState(() => _cs['enabled'] = v);
                  _scheduleSave(immediateCloud: true);
                },
              ),
              FilterChip(
                selected: _cs['publishAwards'] == true,
                label: const Text('🥇 Công bố Giải', style: TextStyle(fontSize: 11)),
                onSelected: (v) {
                  setState(() {
                    _cs['publishAwards'] = v;
                    if (v) _cs['currentStageId'] = '';
                  });
                  _scheduleSave(immediateCloud: true);
                },
              ),
              FilterChip(
                selected: _cs['ratingEnabled'] != false,
                label: const Text('⭐ Chấm sao trực tiếp (1–5★)', style: TextStyle(fontSize: 11)),
                onSelected: (v) {
                  setState(() => _cs['ratingEnabled'] = v);
                  _scheduleSave(immediateCloud: true);
                },
              ),
              FilterChip(
                selected: _cs['votingEnabled'] == true,
                label: const Text('❤️ Mở bình chọn (3 phiếu)', style: TextStyle(fontSize: 11)),
                onSelected: (v) {
                  setState(() => _cs['votingEnabled'] = v);
                  _scheduleSave(immediateCloud: true);
                },
              ),
              FilterChip(
                selected: _cs['showVoteCounts'] == true,
                label: const Text('📊 Hiện số phiếu', style: TextStyle(fontSize: 11)),
                onSelected: (v) {
                  setState(() => _cs['showVoteCounts'] = v);
                  _scheduleSave(immediateCloud: true);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _judgeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên Ban Giám Khảo',
                    isDense: true,
                    border: OutlineInputBorder(),
                    fillColor: Colors.white,
                    filled: true,
                  ),
                  onChanged: (v) {
                    _cs['judgeName'] = v;
                    _scheduleSave();
                  },
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: Colors.black87,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                onPressed: _exportingPng ? null : _exportAwardsPngAndShare,
                icon: const Icon(Icons.share, size: 16),
                label: const Text('PNG MC', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('⏰ Hạn bình chọn:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              ActionChip(label: const Text('Chọn giờ', style: TextStyle(fontSize: 11)), onPressed: _pickDeadline),
              ActionChip(label: const Text('+5p', style: TextStyle(fontSize: 11)), onPressed: () => _setQuickDeadline(5)),
              ActionChip(label: const Text('+10p', style: TextStyle(fontSize: 11)), onPressed: () => _setQuickDeadline(10)),
              ActionChip(label: const Text('+15p', style: TextStyle(fontSize: 11)), onPressed: () => _setQuickDeadline(15)),
              ActionChip(
                label: const Text('Không giới hạn', style: TextStyle(fontSize: 11)),
                onPressed: () {
                  setState(() => _cs['votingDeadline'] = '');
                  _scheduleSave(immediateCloud: true);
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(onPressed: _addContestantDialog, icon: const Icon(Icons.person_add, size: 15), label: const Text('+ Thêm TS', style: TextStyle(fontSize: 11))),
              OutlinedButton.icon(onPressed: _fillSampleScores, icon: const Icon(Icons.casino, size: 15), label: const Text('Điểm mẫu', style: TextStyle(fontSize: 11))),
              OutlinedButton.icon(onPressed: _clearAllScores, icon: const Icon(Icons.cleaning_services, size: 15), label: const Text('Xóa trắng', style: TextStyle(fontSize: 11, color: Colors.red))),
              OutlinedButton.icon(onPressed: _resetSeed48, icon: const Icon(Icons.refresh, size: 15), label: const Text('Cập nhật 48 TS', style: TextStyle(fontSize: 11))),
            ],
          ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBracketTab(String bracket) {
    final q = _searchQuery.trim().toLowerCase();
    final list = _computeBracket(bracket).where((x) {
      if (q.isEmpty) return true;
      return x.raw['name'].toString().toLowerCase().contains(q) ||
          x.raw['piece'].toString().toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Tìm nhanh thí sinh / tác phẩm...',
              prefixIcon: const Icon(Icons.search, size: 18),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: list.length,
            itemBuilder: (ctx, i) => _buildContestantCard(list[i]),
          ),
        ),
      ],
    );
  }

  Widget _buildScoreField(String label, Map<String, dynamic> raw, String field) {
    final val = (raw[field] ?? '').toString();
    return Expanded(
      child: TextFormField(
        key: ValueKey('${raw['id']}_${field}_${val}'),
        initialValue: val,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF3730A3)),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontSize: 11),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onChanged: (txt) {
          final trimmed = txt.trim().replaceAll(',', '.');
          if (trimmed.isEmpty) {
            raw[field] = '';
          } else {
            final n = double.tryParse(trimmed);
            if (n != null) raw[field] = n.clamp(0.0, 10.0);
          }
          _scheduleSave();
        },
        onEditingComplete: () {
          FocusScope.of(context).unfocus();
          setState(() {});
        },
      ),
    );
  }

  Widget _buildContestantCard(_RankedContestant item) {
    final raw = item.raw;
    final awardColor = item.award == 'Giải Nhất'
        ? const Color(0xFFF59E0B)
        : item.award == 'Giải Nhì'
            ? const Color(0xFF64748B)
            : item.award == 'Giải Ba'
                ? const Color(0xFFEA580C)
                : const Color(0xFF059669);

    final cid = (raw['id'] ?? '').toString();
    final isOnStage = (_cs['currentStageId'] ?? '').toString() == cid && cid.isNotEmpty;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: isOnStage ? const Color(0xFFFFF1F2) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: isOnStage ? const BorderSide(color: Color(0xFFE11D48), width: 1.8) : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: const Color(0xFFEEF2FF),
                  child: Text('${item.order}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF3730A3))),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          InkWell(
                            onTap: () => _setStageId(isOnStage ? '' : cid),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: isOnStage ? const Color(0xFFE11D48) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isOnStage ? '🔴 ĐANG DIỄN' : '🎤',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: isOnStage ? Colors.white : Colors.black87),
                              ),
                            ),
                          ),
                          Expanded(child: Text(raw['name'].toString(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
                        ],
                      ),
                      Text('🎵 ${raw['piece'] ?? '—'}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      item.total != null ? '${_fmtNum(item.total)} / 40' : 'Chờ chấm',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: item.total != null ? const Color(0xFF3730A3) : Colors.grey,
                      ),
                    ),
                    if (item.rank != null)
                      Container(
                        margin: const EdgeInsets.only(top: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: awardColor.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '#${item.rank} • ${item.award}',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: awardColor),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _buildScoreField('KT', raw, 'tech'),
                const SizedBox(width: 6),
                _buildScoreField('NĐ', raw, 'rhythm'),
                const SizedBox(width: 6),
                _buildScoreField('BC', raw, 'expr'),
                const SizedBox(width: 6),
                _buildScoreField('PT', raw, 'stage'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFF59E0B),
            foregroundColor: Colors.black87,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          onPressed: _exportingPng ? null : _exportAwardsPngAndShare,
          icon: const Icon(Icons.image),
          label: const Text('🖼️ Xuất ảnh PNG theo thứ tự MC (KK → Ba → Nhì → Nhất)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        ),
        const SizedBox(height: 12),
        ...kConcertBrackets.map((b) {
          final ranked = _computeBracket(b).where((x) => x.rank != null).toList()
            ..sort((a, b2) => a.rank!.compareTo(b2.rank!));
          final top3 = ranked.take(3).toList();
          final cons = ranked.skip(3).toList();
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('🏆 $b (${ranked.length} thí sinh đã chấm)', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                  const Divider(),
                  if (top3.isEmpty)
                    const Text('Chưa có điểm.', style: TextStyle(fontSize: 12, color: Colors.grey))
                  else
                    ...top3.map((x) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              SizedBox(width: 96, child: Text(x.award, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                              Expanded(child: Text('${x.raw['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                              Text('${_fmtNum(x.total)}đ', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF3730A3))),
                            ],
                          ),
                        )),
                  if (cons.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '🎖️ Khuyến Khích (${cons.length}): ${cons.map((e) => '${e.raw['name']} (${_fmtNum(e.total)}đ)').join(', ')}',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF065F46)),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  List<Map<String, dynamic>> _sortVotesWithTieBreaker(List<dynamic> rawList) {
    final contestants = (_cs['contestants'] as List?) ?? [];
    final byId = <String, Map<String, num>>{};
    final byName = <String, Map<String, num>>{};
    for (final raw in contestants) {
      if (raw is! Map) continue;
      final t = _parseScore(raw['tech']);
      final r = _parseScore(raw['rhythm']);
      final e = _parseScore(raw['expr']);
      final s = _parseScore(raw['stage']);
      final hasAny = t != null || r != null || e != null || s != null;
      final total = hasAny ? (t ?? 0) + (r ?? 0) + (e ?? 0) + (s ?? 0) : -1;
      final meta = <String, num>{
        'total': total,
        'expr': e ?? -1,
        'tech': t ?? -1,
        'order': (raw['order'] as num?)?.toInt() ?? 999,
      };
      final id = (raw['id'] ?? '').toString();
      if (id.isNotEmpty) byId[id] = meta;
      final nk = (raw['name'] ?? '').toString().trim().toLowerCase();
      if (nk.isNotEmpty) byName[nk] = meta;
    }

    final enriched = rawList.map((raw) {
      final m = Map<String, dynamic>.from(raw as Map);
      final id = (m['contestantId'] ?? m['id'] ?? '').toString();
      final nk = (m['name'] ?? '').toString().trim().toLowerCase();
      final meta = byId[id] ?? byName[nk] ?? const {'total': -1, 'expr': -1, 'tech': -1, 'order': 999};
      m['_bgkTotal'] = meta['total']!.toDouble();
      m['_bgkExpr'] = meta['expr']!.toDouble();
      m['_bgkTech'] = meta['tech']!.toDouble();
      m['_bgkOrder'] = meta['order']!.toInt();
      return m;
    }).toList();

    enriched.sort((a, b) {
      final cb = (b['count'] as num?)?.toInt() ?? 0;
      final ca = (a['count'] as num?)?.toInt() ?? 0;
      if (cb != ca) return cb.compareTo(ca);
      final tb = (b['_bgkTotal'] as double);
      final ta = (a['_bgkTotal'] as double);
      if (tb != ta) return tb.compareTo(ta);
      final eb = (b['_bgkExpr'] as double);
      final ea = (a['_bgkExpr'] as double);
      if (eb != ea) return eb.compareTo(ea);
      final kb = (b['_bgkTech'] as double);
      final ka = (a['_bgkTech'] as double);
      if (kb != ka) return kb.compareTo(ka);
      return (a['_bgkOrder'] as int).compareTo(b['_bgkOrder'] as int);
    });

    for (var i = 0; i < enriched.length; i++) {
      final cnt = (enriched[i]['count'] as num?)?.toInt() ?? 0;
      final prevTie = i > 0 && ((enriched[i - 1]['count'] as num?)?.toInt() ?? 0) == cnt;
      final nextTie = i < enriched.length - 1 && ((enriched[i + 1]['count'] as num?)?.toInt() ?? 0) == cnt;
      enriched[i]['_isVoteTie'] = prevTie || nextTie;
    }
    return enriched;
  }

  Widget _buildVotesTab() {
    final top = (_votes?['topList'] is List)
        ? _sortVotesWithTieBreaker(_votes!['topList'] as List)
        : <Map<String, dynamic>>[];
    final total = (_votes?['totalVotes'] as num?)?.toInt() ?? 0;
    final voters = (_votes?['totalVoters'] as num?)?.toInt() ?? 0;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          color: const Color(0xFFFFF1F2),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('❤️ Bình chọn "Tiết mục được yêu thích nhất"', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Color(0xFF881337))),
                const SizedBox(height: 4),
                Text('Tổng: $total phiếu từ $voters gia đình (tối đa 3 phiếu/GĐ • chặn tự bầu con mình).\nKhi bằng phiếu: xét Tổng điểm BGK → Biểu cảm → Kỹ thuật.', style: const TextStyle(fontSize: 12, color: Color(0xFF9F1239))),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _loadingVotes ? null : () => _loadVotes(silent: false),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Tải kết quả mới nhất', style: TextStyle(fontSize: 12)),
                    ),
                    OutlinedButton.icon(
                      onPressed: _loadingVotes ? null : _resetVotes,
                      icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                      label: const Text('Xóa phiếu thử', style: TextStyle(fontSize: 12, color: Colors.red)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (_loadingVotes)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
        else if (top.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Chưa có phiếu bình chọn nào.')))
        else
          ...top.asMap().entries.map((entry) {
            final i = entry.key;
            final tv = entry.value;
            final cnt = (tv['count'] as num?)?.toInt() ?? 0;
            final pct = total > 0 ? ((cnt / total) * 100).round() : 0;
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: i == 0 ? const Color(0xFFE11D48) : const Color(0xFFFFE4E6),
                  foregroundColor: i == 0 ? Colors.white : const Color(0xFF9F1239),
                  child: Text('#${i + 1}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                ),
                title: Text('${tv['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                subtitle: Text('${tv['bracket'] ?? ''} • ${tv['piece'] ?? ''}', style: const TextStyle(fontSize: 11)),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('❤️ $cnt ($pct%)', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFBE123C))),
                    if (tv['_isVoteTie'] == true && ((tv['_bgkTotal'] as double?) ?? -1) >= 0)
                      Text('⚖️ BGK: ${(tv['_bgkTotal'] as double).toStringAsFixed((tv['_bgkTotal'] as double) % 1 == 0 ? 0 : 1)}đ', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 16),
        Builder(builder: (context) {
          final rMap = _votes?['_ratings'] is Map ? Map<String, dynamic>.from(_votes!['_ratings'] as Map) : null;
          final rTop = (rMap?['topList'] is List)
              ? (rMap!['topList'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList()
              : <Map<String, dynamic>>[];
          final rTotal = (rMap?['totalRatings'] as num?)?.toInt() ?? 0;
          final rRaters = (rMap?['totalRaters'] as num?)?.toInt() ?? 0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                color: const Color(0xFFFFFBEB),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('⭐ Điểm cảm xúc Phụ huynh (1–5 sao)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Color(0xFF78350F))),
                      const SizedBox(height: 4),
                      Text('Tổng: $rTotal lượt chấm từ $rRaters gia đình • Giữ nguyên 100% điểm BGK (sao cảm xúc chỉ hiển thị khen tặng/tham khảo & in trên ảnh PNG MC).', style: const TextStyle(fontSize: 12, color: Color(0xFF92400E))),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _loadingVotes ? null : () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Xóa sao thử nghiệm?'),
                              content: const Text('Xóa toàn bộ lượt chấm 1–5 sao trên Google Sheets (sheet ChamSaoConcert)?'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
                                FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Xóa hết')),
                              ],
                            ),
                          );
                          if (ok != true) return;
                          setState(() => _loadingVotes = true);
                          final cleared = await GoogleSyncService.resetConcertRatingsAdmin(widget.settings);
                          if (!mounted) return;
                          setState(() {
                            _loadingVotes = false;
                            if (_votes != null && cleared != null) _votes!['_ratings'] = cleared;
                          });
                        },
                        icon: const Icon(Icons.delete_outline, size: 16, color: Colors.orange),
                        label: const Text('Xóa sao thử', style: TextStyle(fontSize: 12, color: Color(0xFF92400E))),
                      ),
                    ],
                  ),
                ),
              ),
              if (rTop.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Chưa có lượt chấm sao nào.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
                )
              else
                ...rTop.asMap().entries.map((entry) {
                  final i = entry.key;
                  final rv = entry.value;
                  final avg = (rv['avg'] as num?)?.toDouble() ?? 0;
                  final cnt = (rv['count'] as num?)?.toInt() ?? 0;
                  final ratingLabel = avg >= 4.5 ? 'Rất hay' : (avg >= 3.5 ? 'Ấn tượng' : (avg >= 2.5 ? 'Hay' : 'Khá tốt'));
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFFEF3C7),
                        foregroundColor: const Color(0xFF92400E),
                        child: Text('#${i + 1}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                      title: Text('${rv['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      subtitle: Text('${rv['bracket'] ?? ''} • $cnt lượt chấm', style: const TextStyle(fontSize: 11)),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('⭐ ${avg.toStringAsFixed(2)}/5', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB45309))),
                          Text(ratingLabel, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF047857))),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          );
        }),
      ],
    );
  }
}
