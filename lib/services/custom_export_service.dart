import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../models/student.dart';
import 'storage_service.dart';

class ExportColumnDef {
  final String key;
  final String label;
  final double pdfWeight;

  const ExportColumnDef(this.key, this.label, {this.pdfWeight = 1.0});
}

class CustomExportService {
  static const List<ExportColumnDef> allColumns = [
    ExportColumnDef('stt', 'STT', pdfWeight: 0.45),
    ExportColumnDef('name', 'Họ và tên', pdfWeight: 1.8),
    ExportColumnDef('course', 'Khóa học', pdfWeight: 1.4),
    ExportColumnDef('fee', 'Học phí', pdfWeight: 1.35),
    ExportColumnDef('parentName', 'Tên phụ huynh', pdfWeight: 1.2),
    ExportColumnDef('phone', 'Số điện thoại', pdfWeight: 1.1),
    ExportColumnDef('dates', 'Thời gian khóa', pdfWeight: 1.4),
    ExportColumnDef('status', 'Trạng thái', pdfWeight: 1.0),
    ExportColumnDef('schedule', 'Lịch học', pdfWeight: 1.15),
    ExportColumnDef('birthDate', 'Ngày sinh', pdfWeight: 0.9),
    ExportColumnDef('gender', 'Giới tính', pdfWeight: 0.65),
    ExportColumnDef('level', 'Trình độ', pdfWeight: 0.9),
    ExportColumnDef('progress', 'Bài học hiện tại', pdfWeight: 1.3),
    ExportColumnDef('recitalPiece', 'Bài dự thi cuối năm', pdfWeight: 1.35),
    ExportColumnDef('teacherComment', 'Nhận xét giáo viên', pdfWeight: 1.4),
    ExportColumnDef('notes', 'Ghi chú', pdfWeight: 1.3),
  ];

  static const Map<String, String> _vnCharMap = {
    'a': 'a0', 'à': 'a1', 'á': 'a2', 'ả': 'a3', 'ã': 'a4', 'ạ': 'a5',
    'ă': 'a6', 'ằ': 'a7', 'ắ': 'a8', 'ẳ': 'a9', 'ẵ': 'aa', 'ặ': 'ab',
    'â': 'ac', 'ầ': 'ad', 'ấ': 'ae', 'ẩ': 'af', 'ẫ': 'ag', 'ậ': 'ah',
    'b': 'b0', 'c': 'c0', 'd': 'd0', 'đ': 'd1',
    'e': 'e0', 'è': 'e1', 'é': 'e2', 'ẻ': 'e3', 'ẽ': 'e4', 'ẹ': 'e5',
    'ê': 'e6', 'ề': 'e7', 'ế': 'e8', 'ể': 'e9', 'ễ': 'ea', 'ệ': 'eb',
    'f': 'f0', 'g': 'g0', 'h': 'h0',
    'i': 'i0', 'ì': 'i1', 'í': 'i2', 'ỉ': 'i3', 'ĩ': 'i4', 'ị': 'i5',
    'j': 'j0', 'k': 'k0', 'l': 'l0', 'm': 'm0', 'n': 'n0',
    'o': 'o0', 'ò': 'o1', 'ó': 'o2', 'ỏ': 'o3', 'õ': 'o4', 'ọ': 'o5',
    'ô': 'o6', 'ồ': 'o7', 'ố': 'o8', 'ổ': 'o9', 'ỗ': 'oa', 'ộ': 'ob',
    'ơ': 'oc', 'ờ': 'od', 'ớ': 'oe', 'ở': 'of', 'ỡ': 'og', 'ợ': 'oh',
    'p': 'p0', 'q': 'q0', 'r': 'r0', 's': 's0', 't': 't0',
    'u': 'u0', 'ù': 'u1', 'ú': 'u2', 'ủ': 'u3', 'ũ': 'u4', 'ụ': 'u5',
    'ư': 'u6', 'ừ': 'u7', 'ứ': 'u8', 'ử': 'u9', 'ữ': 'ua', 'ự': 'ub',
    'v': 'v0', 'w': 'w0', 'x': 'x0',
    'y': 'y0', 'ỳ': 'y1', 'ý': 'y2', 'ỷ': 'y3', 'ỹ': 'y4', 'ỵ': 'y5',
    'z': 'z0',
  };

  static String _vnKey(String text) {
    final lower = text.trim().toLowerCase();
    final sb = StringBuffer();
    for (int i = 0; i < lower.length; i++) {
      final ch = lower[i];
      sb.write(_vnCharMap[ch] ?? ch);
    }
    return sb.toString();
  }

  static String _givenName(String fullName) {
    final clean = fullName.split(RegExp(r'[•,(]')).first.trim();
    if (clean.isEmpty) return '';
    final parts = clean.split(RegExp(r'\s+'));
    return parts.last;
  }

  static int compareVietnameseName(String a, String b) {
    final cmpGiven = _vnKey(_givenName(a)).compareTo(_vnKey(_givenName(b)));
    if (cmpGiven != 0) return cmpGiven;
    return _vnKey(a).compareTo(_vnKey(b));
  }

  static String studentSortName(Student s) {
    if (s.isGroup) {
      if (s.memberProfiles.isNotEmpty && s.memberProfiles.first.name.trim().isNotEmpty) {
        return s.memberProfiles.first.name;
      }
      if (s.members.isNotEmpty && s.members.first.trim().isNotEmpty) {
        return s.members.first;
      }
    }
    return s.fullName;
  }

  static final NumberFormat _vndFmt = NumberFormat('#,###', 'vi_VN');
  static final DateFormat _dateFmt = DateFormat('dd/MM/yyyy');

  static String _fmtVnd(double v) => '${_vndFmt.format(v.round())} đ';

  static String _fmtBirth(String iso) {
    if (iso.trim().isEmpty) return '';
    final parts = iso.trim().split('-');
    if (parts.length == 3) {
      return '${parts[2].padLeft(2, '0')}/${parts[1].padLeft(2, '0')}/${parts[0]}';
    }
    return iso;
  }

  static String _fmtGender(String g) => g == 'male' ? 'Nam' : 'Nữ';

  static CourseEnrollment? _primaryCourse(Student s) {
    if (s.courses.isEmpty) return null;
    return s.courses.last;
  }

  static List<Student> filterStudents(List<Student> students, String scope) {
    return students.where((s) {
      if (scope == 'dropped') return s.isDropped;
      if (scope == 'all') return true;
      if (s.isDropped) return false;
      final c = _primaryCourse(s);
      if (scope == 'active') return true;
      if (scope == 'unpaid') {
        return c != null && !c.isPaid && !c.isExempt && c.status != CourseStatus.preserved;
      }
      if (scope == 'paid') {
        return c != null && (c.isPaid || c.isExempt);
      }
      if (scope == 'paused') {
        return c != null && c.status == CourseStatus.preserved;
      }
      return true;
    }).toList();
  }

  static String _statusLabel(Student s, CourseEnrollment? c) {
    if (s.isDropped) return 'Đã nghỉ học';
    if (c == null) return 'Chưa có khóa';
    if (c.status == CourseStatus.preserved) return 'Bảo lưu (${c.preservedDays} ngày)';
    if (c.isExempt) return 'Miễn học phí';
    if (c.isPaid) return 'Đã đóng HP';
    final rem = c.remainingDays();
    if (rem < 0) return 'Chưa đóng (trễ ${rem.abs()} ngày)';
    return 'Chưa đóng HP';
  }

  static ({
    List<String> headers,
    List<List<String>> rows,
    double totalFee,
    int totalHeadcount,
    List<ExportColumnDef> activeCols,
  }) buildTableData({
    required List<Student> students,
    required List<String> selectedKeys,
    required String scope,
    required bool splitFamilyMembers,
  }) {
    final filtered = filterStudents(students, scope);
    final activeCols = allColumns.where((c) => selectedKeys.contains(c.key)).toList();
    final headers = activeCols.map((c) => c.label).toList();
    final entries = <({
      String sortName,
      String? groupKey,
      String feeStr,
      Map<String, String> map,
    })>[];
    double totalFee = 0;
    int totalHeadcount = 0;

    for (final s in filtered) {
      final c = _primaryCourse(s);
      final feeVal = c?.finalFee ?? 0;
      final feeStr = c == null
          ? ''
          : (c.isExempt
              ? 'Miễn HP'
              : (c.discountPercent > 0
                  ? '${_fmtVnd(c.finalFee)} (-${c.discountPercent}%)'
                  : _fmtVnd(c.finalFee)));
      final courseStr = c?.courseName ?? '';
      final datesStr =
          c == null ? '' : '${_dateFmt.format(c.startDate)} - ${_dateFmt.format(c.endDate)}';
      final statusStr = _statusLabel(s, c);
      final schedStr = [
        if (s.scheduleDays.isNotEmpty) s.scheduleDays.join(', '),
        if (s.scheduleSlot.trim().isNotEmpty) s.scheduleSlot.trim(),
      ].join(' • ');

      totalFee += feeVal;

      final groupProfiles = (s.isGroup && s.memberProfiles.isNotEmpty)
          ? s.memberProfiles
          : ((s.isGroup && s.members.isNotEmpty)
              ? s.members.map((n) => MemberProfile(name: n, gender: s.gender)).toList()
              : <MemberProfile>[]);

      if (splitFamilyMembers && groupProfiles.isNotEmpty) {
        totalHeadcount += groupProfiles.length;
        for (final m in groupProfiles) {
          final memberName = m.name.trim();
          entries.add((
            sortName: memberName,
            groupKey: s.id,
            feeStr: feeStr,
            map: <String, String>{
              'name': memberName,
              'course': courseStr,
              'parentName': s.parentName,
              'parentName': s.parentName,
            'phone': s.phone,
              'dates': datesStr,
              'status': statusStr,
              'schedule': schedStr,
              'birthDate': _fmtBirth(m.birthDate),
              'gender': _fmtGender(m.gender),
              'level': m.level.isNotEmpty ? m.level : s.level,
              'progress': m.progressNote.isNotEmpty ? m.progressNote : s.progressNote,
              'recitalPiece': m.recitalPiece.isNotEmpty ? m.recitalPiece : s.recitalPiece,
              'teacherComment': m.teacherComment.isNotEmpty ? m.teacherComment : s.teacherComment,
              'notes': s.notes,
            },
          ));
        }
      } else {
        final memberCount = groupProfiles.isNotEmpty ? groupProfiles.length : 1;
        totalHeadcount += memberCount;
        final displayName = s.fullName.isNotEmpty
            ? s.fullName
            : groupProfiles.map((m) => m.name).join(' • ');
        final birthStr = (s.isGroup && s.memberProfiles.isNotEmpty)
            ? s.memberProfiles
                .where((m) => m.birthDate.isNotEmpty)
                .map((m) => '${m.name}: ${_fmtBirth(m.birthDate)}')
                .join('; ')
            : _fmtBirth(s.birthDate);
        final genderStr = s.isGroup ? 'Nhóm ($memberCount HV)' : _fmtGender(s.gender);
        entries.add((
          sortName: studentSortName(s),
          groupKey: null,
          feeStr: feeStr,
          map: <String, String>{
            'name': displayName,
            'course': courseStr,
            'fee': feeStr,
            'parentName': s.parentName,
            'phone': s.phone,
            'dates': datesStr,
            'status': statusStr,
            'schedule': schedStr,
            'birthDate': birthStr,
            'gender': genderStr,
            'level': s.level,
            'progress': s.progressNote,
            'recitalPiece': s.recitalPiece,
            'teacherComment': s.teacherComment,
            'notes': s.notes,
          },
        ));
      }
    }

    entries.sort((a, b) => compareVietnameseName(a.sortName, b.sortName));

    final seenGroups = <String>{};
    final rows = <List<String>>[];
    for (int i = 0; i < entries.length; i++) {
      final e = entries[i];
      final map = Map<String, String>.from(e.map);
      map['stt'] = '${i + 1}';
      if (e.groupKey != null) {
        if (seenGroups.add(e.groupKey!)) {
          map['fee'] = e.feeStr;
        } else {
          map['fee'] = '(Chung nhóm)';
        }
      }
      rows.add(activeCols.map((col) => map[col.key] ?? '').toList());
    }

    return (
      headers: headers,
      rows: rows,
      totalFee: totalFee,
      totalHeadcount: totalHeadcount,
      activeCols: activeCols,
    );
  }

  static Future<File> _saveToDownloads(String fileName, List<int> bytes) async {
    try {
      final dlDir = Directory('/storage/emulated/0/Download');
      if (await dlDir.exists()) {
        final f = File('${dlDir.path}/$fileName');
        await f.writeAsBytes(bytes, flush: true);
        return f;
      }
    } catch (_) {
      // Fallback below
    }
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/$fileName');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  static String _xmlEsc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static Future<String> exportDocx({
    required AppSettings settings,
    required List<Student> students,
    required List<String> selectedKeys,
    required String scope,
    required String reportTitle,
    required bool showTotals,
    required bool splitFamilyMembers,
  }) async {
    final data = buildTableData(
      students: students,
      selectedKeys: selectedKeys,
      scope: scope,
      splitFamilyMembers: splitFamilyMembers,
    );

    final isLandscape = data.activeCols.length > 6;
    final pageW = isLandscape ? 16838 : 11906;
    final pageH = isLandscape ? 11906 : 16838;
    final usableW = pageW - 1440; // 0.5 inch margin each side
    final totalWeight = data.activeCols.fold<double>(0, (sum, c) => sum + c.pdfWeight);
    final colWidths = data.activeCols
        .map((c) => ((c.pdfWeight / (totalWeight > 0 ? totalWeight : 1)) * usableW).round())
        .toList();

    final dateStr = _dateFmt.format(DateTime.now());
    final titleText = reportTitle.trim().isEmpty ? 'DANH SÁCH HỌC VIÊN' : reportTitle.trim();

    String cellXml(String text, int width,
        {bool bold = false, String? fill, String color = '1E293B', String align = 'left'}) {
      final shd = fill != null ? '<w:shd w:val="clear" w:color="auto" w:fill="$fill"/>' : '';
      return '''
        <w:tc>
          <w:tcPr>
            <w:tcW w:w="$width" w:type="dxa"/>
            $shd
            <w:tcMar>
              <w:top w:w="90" w:type="dxa"/><w:bottom w:w="90" w:type="dxa"/>
              <w:left w:w="110" w:type="dxa"/><w:right w:w="110" w:type="dxa"/>
            </w:tcMar>
            <w:vAlign w:val="center"/>
          </w:tcPr>
          <w:p>
            <w:pPr><w:jc w:val="$align"/><w:spacing w:before="0" w:after="0"/></w:pPr>
            <w:r>
              <w:rPr>
                <w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial"/>
                ${bold ? '<w:b/>' : ''}
                <w:color w:val="$color"/>
                <w:sz w:val="19"/><w:szCs w:val="19"/>
              </w:rPr>
              <w:t xml:space="preserve">${_xmlEsc(text)}</w:t>
            </w:r>
          </w:p>
        </w:tc>''';
    }

    final headerCells = StringBuffer();
    for (int i = 0; i < data.headers.length; i++) {
      final k = data.activeCols[i].key;
      final align = k == 'stt' ? 'center' : (k == 'fee' ? 'right' : 'left');
      headerCells.write(cellXml(data.headers[i], colWidths[i],
          bold: true, fill: '1E293B', color: 'FFFFFF', align: align));
    }

    final bodyRows = StringBuffer();
    for (int r = 0; r < data.rows.length; r++) {
      final fill = r.isOdd ? 'F8FAFC' : 'FFFFFF';
      bodyRows.write('<w:tr>');
      for (int c = 0; c < data.rows[r].length; c++) {
        final k = data.activeCols[c].key;
        final align = k == 'stt' ? 'center' : (k == 'fee' ? 'right' : 'left');
        bodyRows.write(cellXml(data.rows[r][c], colWidths[c],
            bold: k == 'name', fill: fill, align: align));
      }
      bodyRows.write('</w:tr>');
    }

    String totalXml = '';
    if (showTotals) {
      final hasFee = selectedKeys.contains('fee');
      final summary =
          'Tổng cộng: ${data.rows.length} dòng (${data.totalHeadcount} học viên)${hasFee ? '   •   Tổng học phí: ${_fmtVnd(data.totalFee)}' : ''}';
      totalXml = '''
      <w:p>
        <w:pPr><w:spacing w:before="180" w:after="60"/></w:pPr>
        <w:r>
          <w:rPr>
            <w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial"/>
            <w:b/><w:color w:val="0F172A"/><w:sz w:val="21"/><w:szCs w:val="21"/>
          </w:rPr>
          <w:t xml:space="preserve">${_xmlEsc(summary)}</w:t>
        </w:r>
      </w:p>''';
    }

    final documentXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p>
      <w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="40"/></w:pPr>
      <w:r>
        <w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial"/><w:b/><w:color w:val="4338CA"/><w:sz w:val="22"/><w:szCs w:val="22"/></w:rPr>
        <w:t>${_xmlEsc(settings.centerName.toUpperCase())}</w:t>
      </w:r>
    </w:p>
    <w:p>
      <w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="60"/></w:pPr>
      <w:r>
        <w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial"/><w:b/><w:color w:val="0F172A"/><w:sz w:val="30"/><w:szCs w:val="30"/></w:rPr>
        <w:t>${_xmlEsc(titleText)}</w:t>
      </w:r>
    </w:p>
    <w:p>
      <w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="180"/></w:pPr>
      <w:r>
        <w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial"/><w:i/><w:color w:val="64748B"/><w:sz w:val="18"/><w:szCs w:val="18"/></w:rPr>
        <w:t>${_xmlEsc('Ngày xuất: $dateStr • Tổng số: ${data.totalHeadcount} học viên')}</w:t>
      </w:r>
    </w:p>
    <w:tbl>
      <w:tblPr>
        <w:tblW w:w="$usableW" w:type="dxa"/>
        <w:tblBorders>
          <w:top w:val="single" w:sz="6" w:space="0" w:color="CBD5E1"/>
          <w:left w:val="single" w:sz="6" w:space="0" w:color="CBD5E1"/>
          <w:bottom w:val="single" w:sz="6" w:space="0" w:color="CBD5E1"/>
          <w:right w:val="single" w:sz="6" w:space="0" w:color="CBD5E1"/>
          <w:insideH w:val="single" w:sz="4" w:space="0" w:color="E2E8F0"/>
          <w:insideV w:val="single" w:sz="4" w:space="0" w:color="E2E8F0"/>
        </w:tblBorders>
      </w:tblPr>
      <w:tr><w:trPr><w:tblHeader/></w:trPr>${headerCells.toString()}</w:tr>
      ${bodyRows.toString()}
    </w:tbl>
    $totalXml
    <w:sectPr>
      <w:pgSz w:w="$pageW" w:h="$pageH"${isLandscape ? ' w:orient="landscape"' : ''}/>
      <w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="720" w:header="450" w:footer="450" w:gutter="0"/>
    </w:sectPr>
  </w:body>
</w:document>''';

    const contentTypesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''';

    const relsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''';

    final archive = Archive();
    void addStr(String name, String content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    addStr('[Content_Types].xml', contentTypesXml);
    addStr('_rels/.rels', relsXml);
    addStr('word/document.xml', documentXml);

    final encoded = ZipEncoder().encode(archive)!;
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = 'Danh_Sach_Hoc_Vien_$stamp.docx';
    final file = await _saveToDownloads(fileName, encoded);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: '$titleText - ${settings.centerName}',
    );
    return file.path;
  }

  static Future<pw.Document> _buildPdfDoc({
    required AppSettings settings,
    required List<Student> students,
    required List<String> selectedKeys,
    required String scope,
    required String reportTitle,
    required bool showTotals,
    required bool splitFamilyMembers,
  }) async {
    final data = buildTableData(
      students: students,
      selectedKeys: selectedKeys,
      scope: scope,
      splitFamilyMembers: splitFamilyMembers,
    );

    final fontRegular = pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
    final fontBold = pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'));
    final fontItalic = pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Oblique.ttf'));

    final isLandscape = data.activeCols.length > 6;
    final pageFormat = isLandscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
    final dateStr = _dateFmt.format(DateTime.now());
    final titleText = reportTitle.trim().isEmpty ? 'DANH SÁCH HỌC VIÊN' : reportTitle.trim();

    final colWidths = <int, pw.TableColumnWidth>{};
    for (int i = 0; i < data.activeCols.length; i++) {
      colWidths[i] = pw.FlexColumnWidth(data.activeCols[i].pdfWeight);
    }

    final cellAlignments = <int, pw.Alignment>{};
    for (int i = 0; i < data.activeCols.length; i++) {
      final k = data.activeCols[i].key;
      cellAlignments[i] = k == 'stt'
          ? pw.Alignment.center
          : (k == 'fee' ? pw.Alignment.centerRight : pw.Alignment.centerLeft);
    }

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: fontRegular, bold: fontBold, italic: fontItalic),
    );

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: pageFormat,
          margin: const pw.EdgeInsets.all(24),
          buildBackground: (_) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Container(color: PdfColors.white),
          ),
        ),
        header: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (ctx.pageNumber == 1) ...[
              pw.Text(
                settings.centerName.toUpperCase(),
                style: pw.TextStyle(
                  font: fontBold,
                  fontSize: 10,
                  color: PdfColor.fromHex('#4338CA'),
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                titleText,
                style: pw.TextStyle(
                  font: fontBold,
                  fontSize: 16,
                  color: PdfColor.fromHex('#0F172A'),
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                'Ngày xuất: $dateStr  •  Tổng số: ${data.totalHeadcount} học viên',
                style: pw.TextStyle(
                  font: fontItalic,
                  fontSize: 9,
                  color: PdfColor.fromHex('#64748B'),
                ),
              ),
              pw.SizedBox(height: 12),
            ],
          ],
        ),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Trang ${ctx.pageNumber}/${ctx.pagesCount} — ${settings.centerName}',
            style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey600),
          ),
        ),
        build: (_) => [
          pw.TableHelper.fromTextArray(
            headers: data.headers,
            data: data.rows,
            columnWidths: colWidths,
            cellAlignments: cellAlignments,
            headerStyle: pw.TextStyle(font: fontBold, fontSize: 9, color: PdfColors.white),
            headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#1E293B')),
            cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8.5, color: PdfColor.fromHex('#1E293B')),
            oddRowDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F8FAFC')),
            border: pw.TableBorder.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.5),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          ),
          if (showTotals) ...[
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#EEF2FF'),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Tổng cộng: ${data.rows.length} dòng (${data.totalHeadcount} học viên)',
                    style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: PdfColor.fromHex('#1E293B')),
                  ),
                  if (selectedKeys.contains('fee'))
                    pw.Text(
                      'Tổng học phí: ${_fmtVnd(data.totalFee)}',
                      style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: PdfColor.fromHex('#4338CA')),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
    return doc;
  }

  static Future<String> exportPdf({
    required AppSettings settings,
    required List<Student> students,
    required List<String> selectedKeys,
    required String scope,
    required String reportTitle,
    required bool showTotals,
    required bool splitFamilyMembers,
    bool previewAndPrint = false,
  }) async {
    final doc = await _buildPdfDoc(
      settings: settings,
      students: students,
      selectedKeys: selectedKeys,
      scope: scope,
      reportTitle: reportTitle,
      showTotals: showTotals,
      splitFamilyMembers: splitFamilyMembers,
    );
    final bytes = await doc.save();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = 'Danh_Sach_Hoc_Vien_$stamp.pdf';
    final file = await _saveToDownloads(fileName, bytes);

    if (previewAndPrint) {
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
    } else {
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: '${reportTitle.trim().isEmpty ? 'Danh sách học viên' : reportTitle.trim()} - ${settings.centerName}',
      );
    }
    return file.path;
  }
}
