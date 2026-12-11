import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/student.dart';
import 'storage_service.dart';
import 'vietqr_service.dart';

class InvoicePdfService {
  static Future<Uint8List> buildInvoicePdf({
    required AppSettings settings,
    required Student student,
    required CourseEnrollment course,
    required PdfPageFormat format,
  }) async {
    final centerName = settings.centerName;
    final centerSubtitle = settings.centerSubtitle;
    final qrPayload = settings.hasBankConfig
        ? VietQrService.buildEmvPayload(
            bankCode: settings.bankCode,
            accountNo: settings.bankAccount,
            amount: course.finalFee.toInt(),
            description: 'HP ${student.fullName} ${course.courseName}',
          )
        : '';
    final fontRegular =
        pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
    final fontBold =
        pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'));
    final fontItalic = pw.Font.ttf(
        await rootBundle.load('assets/fonts/DejaVuSans-Oblique.ttf'));

    final df = DateFormat('dd/MM/yyyy');
    final currency = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );
    final start = course.startDate;
    final vnFullDate =
        'Ngày ${start.day.toString().padLeft(2, '0')} tháng ${start.month.toString().padLeft(2, '0')} năm ${start.year}';
    final isA6 = format == PdfPageFormat.a6;
    final baseSize = isA6 ? 9.0 : 11.0;

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageTheme: pw.PageTheme(
          pageFormat: format,
          margin: pw.EdgeInsets.all(isA6 ? 14 : 20),
          buildBackground: (_) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Container(color: PdfColors.white),
          ),
        ),
        build: (ctx) => pw.Container(
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: PdfColors.grey800, width: 1.5),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          padding: pw.EdgeInsets.all(isA6 ? 12 : 16),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Center(
                child: pw.Text(
                  centerName.toUpperCase(),
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: isA6 ? 13 : 16,
                    color: PdfColors.indigo900,
                  ),
                ),
              ),
              pw.Center(
                child: pw.Text(
                  centerSubtitle,
                  style: pw.TextStyle(
                    font: fontRegular,
                    fontSize: baseSize - 1,
                    color: PdfColors.grey700,
                  ),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.indigo900,
                    borderRadius: pw.BorderRadius.circular(12),
                  ),
                  child: pw.Text(
                    'HÓA ĐƠN THU HỌC PHÍ',
                    style: pw.TextStyle(
                      font: fontBold,
                      fontSize: baseSize,
                      color: PdfColors.white,
                    ),
                  ),
                ),
              ),
              pw.Divider(height: 18, borderStyle: pw.BorderStyle.dashed),
              _row('Họ tên học viên:', student.fullName, fontRegular, fontBold, baseSize),
              if (student.isGroup && student.groupName.isNotEmpty)
                _row('Nhóm / Gia đình:', student.groupName, fontRegular, fontBold, baseSize),
              _row('Khóa học:', course.courseName, fontRegular, fontBold, baseSize),
              _row(
                'Thời gian khóa:',
                '${df.format(course.startDate)} - ${df.format(course.endDate)}',
                fontRegular,
                fontBold,
                baseSize,
              ),
              _row(
                'Số điện thoại:',
                student.phone.isEmpty ? '........................' : student.phone,
                fontRegular,
                fontBold,
                baseSize,
              ),
              pw.SizedBox(height: 6),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.indigo50,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Học phí:',
                      style: pw.TextStyle(font: fontBold, fontSize: baseSize),
                    ),
                    pw.Text(
                      course.isExempt ? 'MIỄN HỌC PHÍ (0 ₫)' : (course.discountPercent > 0 ? '${currency.format(course.finalFee)} (Đã giảm ${course.discountPercent}%)' : currency.format(course.finalFee)),
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: baseSize + 2,
                        color: PdfColors.indigo900,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Row(
                    children: [
                      pw.Container(
                        width: 14,
                        height: 14,
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(
                            color: course.isPaid
                                ? PdfColors.green700
                                : PdfColors.grey600,
                            width: 1.5,
                          ),
                        ),
                        child: pw.Text(
                          course.isPaid ? 'X' : '',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 9,
                            color: PdfColors.green700,
                          ),
                        ),
                      ),
                      pw.SizedBox(width: 6),
                      pw.Text(
                        'Đã thu tiền',
                        style: pw.TextStyle(font: fontBold, fontSize: baseSize),
                      ),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: course.isPaid
                            ? PdfColors.green700
                            : PdfColors.red700,
                        width: 1.5,
                      ),
                    ),
                    child: pw.Text(
                      course.isPaid ? 'ĐÃ THU TIỀN' : 'CHƯA THU TIỀN',
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: baseSize - 1,
                        color: course.isPaid
                            ? PdfColors.green700
                            : PdfColors.red700,
                      ),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: isA6 ? 6 : 10),
              pw.Container(
                padding: pw.EdgeInsets.all(isA6 ? 6 : 8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.amber50,
                  border: pw.Border.all(color: PdfColors.amber300, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'LƯU Ý QUAN TRỌNG:',
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: baseSize - 1.5,
                        color: PdfColors.amber900,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '- Chính sách nghỉ phép & học bù: Phụ huynh báo nghỉ trước 2-4 tiếng (nghỉ không báo trước tính như đã học). Ưu tiên học bù sang ca khác trong tuần; nếu không xếp được ca bù, khóa học được cộng bù tối đa 4 buổi/khóa (2 tuần = 14 ngày). Nghỉ Lễ/Tết hoặc do trung tâm có việc đột xuất được cộng bù đầy đủ, không tính vào 4 buổi nghỉ cá nhân.',
                      style: pw.TextStyle(font: fontRegular, fontSize: baseSize - 2),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '- Chính sách bảo lưu: Học viên nghỉ liên tục từ 02 tuần trở lên vui lòng báo trước để được hỗ trợ bảo lưu khóa học (thời hạn bảo lưu tối đa 03 tháng).',
                      style: pw.TextStyle(font: fontRegular, fontSize: baseSize - 2),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '- Chính sách đóng học phí: Phụ huynh vui lòng hoàn tất học phí vào ngày bắt đầu khóa học hoặc trong 02 tuần đầu tiên của khóa học. Ví dụ: Khóa học từ ngày 10/01 đến 10/04, học phí cần được hoàn tất trong 02 tuần đầu tiên, kể từ ngày 10/01.',
                      style: pw.TextStyle(font: fontRegular, fontSize: baseSize - 2),
                    ),
                  ],
                ),
              ),
              pw.Spacer(),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              pw.Row(
                mainAxisAlignment: qrPayload.isNotEmpty
                    ? pw.MainAxisAlignment.spaceBetween
                    : pw.MainAxisAlignment.end,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  if (qrPayload.isNotEmpty)
                    pw.Column(
                      children: [
                        pw.BarcodeWidget(
                          barcode: pw.Barcode.qrCode(),
                          data: qrPayload,
                          width: isA6 ? 54 : 70,
                          height: isA6 ? 54 : 70,
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Quét VietQR (${settings.bankCode})',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: baseSize - 2.5,
                            color: PdfColors.indigo900,
                          ),
                        ),
                        pw.Text(
                          settings.bankAccount,
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: baseSize - 2.5,
                          ),
                        ),
                      ],
                    ),
                  pw.Column(
                    children: [
                      pw.Text(
                        vnFullDate,
                        style: pw.TextStyle(font: fontItalic, fontSize: baseSize - 1),
                      ),

                      pw.SizedBox(height: isA6 ? 18 : 26),
                      pw.Text(
                        centerName,
                        style: pw.TextStyle(
                          font: fontItalic,
                          fontSize: baseSize + 1,
                          color: PdfColors.indigo900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }

  static pw.Widget _row(
    String label,
    String value,
    pw.Font regular,
    pw.Font bold,
    double size,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(font: regular, fontSize: size)),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Text(
              value,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(font: bold, fontSize: size),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> showPrintSheet({
    required BuildContext context,
    required AppSettings settings,
    required Student student,
    required CourseEnrollment course,
  }) async {
    PdfPageFormat selectedFormat = PdfPageFormat.a5;

    Future<File?> saveInvoicePngToPhone(PdfPageFormat fmt) async {
      final pdfBytes = await buildInvoicePdf(
        settings: settings,
        student: student,
        course: course,
        format: fmt,
      );
      await for (final page in Printing.raster(pdfBytes, dpi: 220)) {
        final pngBytes = await page.toPng();
        final safeName = VietQrService.stripDiacritics(student.fullName)
            .replaceAll(' ', '_');
        final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
        final fileName = 'HoaDon_${safeName}_$stamp.png';

        // Ưu tiên lưu trực tiếp vào thư mục Download của điện thoại
        try {
          final downloadDir = Directory('/storage/emulated/0/Download');
          if (await downloadDir.exists()) {
            final f = File('${downloadDir.path}/$fileName');
            await f.writeAsBytes(pngBytes, flush: true);
            return f;
          }
        } catch (_) {}

        // Dự phòng: lưu vào thư mục ngoài của ứng dụng hoặc bộ nhớ tạm
        final extDir = await getExternalStorageDirectory() ??
            await getTemporaryDirectory();
        final f = File('${extDir.path}/$fileName');
        await f.writeAsBytes(pngBytes, flush: true);
        return f;
      }
      return null;
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('In / Xuất ảnh hóa đơn'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${student.fullName} • ${course.courseName}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text('Chọn khổ giấy:'),
              const SizedBox(height: 8),
              SegmentedButton<PdfPageFormat>(
                segments: const [
                  ButtonSegment(value: PdfPageFormat.a5, label: Text('Khổ A5')),
                  ButtonSegment(value: PdfPageFormat.a6, label: Text('Khổ A6')),
                ],
                selected: {selectedFormat},
                onSelectionChanged: (set) =>
                    setState(() => selectedFormat = set.first),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    final saved = await saveInvoicePngToPhone(selectedFormat);
                    if (saved != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 6),
                          content: Text('Đã tải ảnh về máy: ${saved.path}'),
                          action: SnackBarAction(
                            label: 'Gửi Zalo',
                            onPressed: () {
                              Share.shareXFiles(
                                [XFile(saved.path)],
                                text:
                                    'Hóa đơn học phí ${student.fullName} - ${settings.centerName}',
                              );
                            },
                          ),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Lỗi lưu ảnh PNG: $e')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.download),
                label: const Text('Tải ảnh hóa đơn (.PNG) về máy'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    final saved = await saveInvoicePngToPhone(selectedFormat);
                    if (saved != null) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Đã lưu về máy & mở chia sẻ: ${saved.path}'),
                          ),
                        );
                      }
                      await Share.shareXFiles(
                        [XFile(saved.path)],
                        text:
                            'Hóa đơn học phí ${student.fullName} - ${settings.centerName}',
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Lỗi xuất ảnh PNG: $e')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.share),
                label: const Text('Lưu về máy & Gửi ngay qua Zalo'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await Printing.layoutPdf(
                    name: 'HoaDon_${student.fullName}.pdf',
                    format: selectedFormat,
                    onLayout: (_) => buildInvoicePdf(
                      settings: settings,
                      student: student,
                      course: course,
                      format: selectedFormat,
                    ),
                  );
                },
                icon: const Icon(Icons.print),
                label: const Text('In trực tiếp / Lưu PDF'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
          ],
        ),
      ),
    );
  }
}
