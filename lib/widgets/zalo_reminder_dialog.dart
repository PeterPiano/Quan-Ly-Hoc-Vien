import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/student.dart';
import '../services/storage_service.dart';
import '../services/vietqr_service.dart';

class ZaloDialogResult {
  final String phone;
  final String parentTitle;
  ZaloDialogResult({required this.phone, required this.parentTitle});
}

String buildZaloTuitionMessage({
  required AppSettings settings,
  required Student student,
  required CourseEnrollment course,
  required String parentTitle,
}) {
  final df = DateFormat('dd/MM/yyyy');
  final currency = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: '₫',
    decimalDigits: 0,
  );
  final dur = course.endDate.difference(course.startDate).inDays.clamp(30, 365);
  final nextStart = course.isPaid ? course.endDate : course.startDate;
  final nextEnd = course.isPaid ? nextStart.add(Duration(days: dur)) : course.endDate;
  final nextPeriod = '${df.format(nextStart)} - ${df.format(nextEnd)}';

  final bankBlock = settings.hasBankConfig
      ? '\nThông tin chuyển khoản (${settings.bankCode}):\n'
          '- STK: ${settings.bankAccount} (${settings.bankOwner})\n'
      : '\n';

  if (parentTitle == 'anh_em') {
    return 'Chào em, anh gửi thông báo học phí khóa mới nhé!\n'
        '- Khóa học 3 tháng: $nextPeriod\n'
        '- Học phí: ${currency.format(course.finalFee)}'
        '$bankBlock'
        'Em sắp xếp đóng giúp anh nhé. Cảm ơn em nhiều!';
  }

  if (parentTitle == 'em') {
    return 'Chào em, thầy gửi thông báo học phí khóa mới nhé!\n'
        '- Khóa học 3 tháng: $nextPeriod\n'
        '- Học phí: ${currency.format(course.finalFee)}'
        '$bankBlock'
        'Em sắp xếp đóng giúp thầy nhé. Cảm ơn em nhiều!';
  }

  final cap = parentTitle == 'quý phụ huynh'
      ? 'Quý phụ huynh'
      : parentTitle[0].toUpperCase() + parentTitle.substring(1);

  return 'Chào $parentTitle, em xin gửi thông báo học phí khóa mới cho cháu nhé!\n'
      '- Khóa học 3 tháng: $nextPeriod\n'
      '- Học phí: ${currency.format(course.finalFee)}'
      '$bankBlock'
      '$cap sắp xếp đóng giúp em nhé. Cảm ơn $parentTitle nhiều!';
}

Future<ZaloDialogResult?> showZaloReminderDialog({
  required BuildContext context,
  required AppSettings settings,
  required Student student,
  required CourseEnrollment course,
}) async {
  const options = [
    ('chị', 'Chị'),
    ('anh', 'Anh'),
    ('anh/chị', 'Anh/Chị'),
    ('quý phụ huynh', 'Phụ huynh'),
    ('anh_em', 'Anh – Em'),
    ('em', 'Em (HV lớn)'),
  ];

  String selectedTitle = student.parentTitle.isNotEmpty ? student.parentTitle : 'chị';
  final phoneCtrl = TextEditingController(text: student.phone);
  final msgCtrl = TextEditingController(
    text: buildZaloTuitionMessage(
      settings: settings,
      student: student,
      course: course,
      parentTitle: selectedTitle,
    ),
  );

  final qrUrl = settings.hasBankConfig
      ? VietQrService.buildQuickLink(
          bankCode: settings.bankCode,
          accountNo: settings.bankAccount,
          amount: course.finalFee.toInt(),
          description: 'HP ${student.fullName}',
          accountName: settings.bankOwner,
        )
      : '';

  return showDialog<ZaloDialogResult>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlgState) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.chat_bubble_outline, color: Colors.blue),
            SizedBox(width: 8),
            Expanded(child: Text('Nhắn nhắc học phí qua Zalo')),
          ],
        ),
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
                  'Chọn cách xưng hô (tự lưu cho học viên này):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: options.map((opt) {
                    return ChoiceChip(
                      label: Text(opt.$2, style: const TextStyle(fontSize: 12)),
                      selected: selectedTitle == opt.$1,
                      onSelected: (_) {
                        setDlgState(() {
                          selectedTitle = opt.$1;
                          msgCtrl.text = buildZaloTuitionMessage(
                            settings: settings,
                            student: student,
                            course: course,
                            parentTitle: selectedTitle,
                          );
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Số điện thoại Zalo',
                    hintText: '0912345678',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: msgCtrl,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Tin nhắn soạn sẵn',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (qrUrl.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        qrUrl,
                        height: 170,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Text(
                          'Không tải được xem trước ảnh QR',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (qrUrl.isNotEmpty)
            FilledButton.tonalIcon(
              onPressed: () async {
                final msg = msgCtrl.text.trim();
                await Clipboard.setData(ClipboardData(text: msg));
                try {
                  final res = await http
                      .get(Uri.parse(qrUrl))
                      .timeout(const Duration(seconds: 12));
                  if (res.statusCode == 200) {
                    final dir = await getTemporaryDirectory();
                    final safeName = VietQrService.stripDiacritics(student.fullName)
                        .replaceAll(' ', '_');
                    final file = File('${dir.path}/VietQR_$safeName.png');
                    await file.writeAsBytes(res.bodyBytes, flush: true);
                    await Share.shareXFiles([XFile(file.path)], text: msg);
                    if (ctx.mounted) {
                      Navigator.pop(
                        ctx,
                        ZaloDialogResult(
                          phone: phoneCtrl.text.trim(),
                          parentTitle: selectedTitle,
                        ),
                      );
                    }
                    return;
                  }
                } catch (_) {}
                await Share.share(msg);
                if (ctx.mounted) {
                  Navigator.pop(
                    ctx,
                    ZaloDialogResult(
                      phone: phoneCtrl.text.trim(),
                      parentTitle: selectedTitle,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.qr_code_2, size: 16),
              label: const Text('Gửi ảnh QR qua Zalo'),
            ),
          FilledButton.icon(
            onPressed: () async {
              final phone = phoneCtrl.text.trim();
              final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
              await Clipboard.setData(ClipboardData(text: msgCtrl.text.trim()));
              final uri = Uri.parse(
                cleanPhone.isNotEmpty
                    ? 'https://zalo.me/$cleanPhone'
                    : 'https://chat.zalo.me/',
              );
              try {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } catch (_) {}
              if (ctx.mounted) {
                Navigator.pop(
                  ctx,
                  ZaloDialogResult(phone: phone, parentTitle: selectedTitle),
                );
              }
            },
            icon: const Icon(Icons.send, size: 16),
            label: const Text('Mở chat Zalo'),
          ),
        ],
      ),
    ),
  );
}
