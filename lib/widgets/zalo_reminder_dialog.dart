import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/student.dart';
import '../services/storage_service.dart';
import '../services/vietqr_service.dart';

String buildZaloTuitionMessage({
  required AppSettings settings,
  required Student student,
  required CourseEnrollment course,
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
          '• STK: ${settings.bankAccount} (${settings.bankOwner})\n'
          '• Mã QR: ${VietQrService.buildQuickLink(bankCode: settings.bankCode, accountNo: settings.bankAccount, amount: course.tuitionFee.toInt(), description: 'HP ${student.fullName}', accountName: settings.bankOwner)}\n'
      : '\n';
  return 'Chào chị, em xin gửi thông báo học phí khóa mới cho cháu nhé!\n'
      '- Khóa học 3 tháng: $nextPeriod\n'
      '- Học phí: ${currency.format(course.tuitionFee)}'
      '$bankBlock'
      'Chị sắp xếp đóng giúp em nhé. Cảm ơn chị nhiều!';
}

Future<String?> showZaloReminderDialog({
  required BuildContext context,
  required AppSettings settings,
  required Student student,
  required CourseEnrollment course,
}) async {
  final phoneCtrl = TextEditingController(text: student.phone);
  final msgCtrl = TextEditingController(
    text: buildZaloTuitionMessage(
      settings: settings,
      student: student,
      course: course,
    ),
  );

  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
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
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Tin nhắn soạn sẵn (kèm khóa học mới)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: msgCtrl.text.trim()));
            if (ctx.mounted) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('Đã sao chép tin nhắn!')),
              );
            }
          },
          child: const Text('Sao chép'),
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
            if (ctx.mounted) Navigator.pop(ctx, phone);
          },
          icon: const Icon(Icons.send, size: 16),
          label: const Text('Sao chép & Mở Zalo'),
        ),
      ],
    ),
  );
}
