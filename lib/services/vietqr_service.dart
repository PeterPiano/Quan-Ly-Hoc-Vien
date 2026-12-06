class BankInfo {
  final String code;
  final String bin;
  final String name;

  const BankInfo(this.code, this.bin, this.name);
}

class VietQrService {
  static const List<BankInfo> banks = [
    BankInfo('MB', '970422', 'MBBank'),
    BankInfo('VCB', '970436', 'Vietcombank'),
    BankInfo('TCB', '970407', 'Techcombank'),
    BankInfo('ACB', '970416', 'ACB'),
    BankInfo('BIDV', '970418', 'BIDV'),
    BankInfo('ICB', '970415', 'VietinBank'),
    BankInfo('VPB', '970432', 'VPBank'),
    BankInfo('TPB', '970423', 'TPBank'),
    BankInfo('STB', '970403', 'Sacombank'),
    BankInfo('VBA', '970405', 'Agribank'),
  ];

  static String _tlv(String id, String value) {
    final len = value.length.toString().padLeft(2, '0');
    return '$id$len$value';
  }

  static String _crc16(String input) {
    int crc = 0xFFFF;
    for (int i = 0; i < input.length; i++) {
      crc ^= (input.codeUnitAt(i) << 8);
      for (int j = 0; j < 8; j++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  static String stripDiacritics(String str) {
    const map = {
      'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ẳ': 'a', 'ẵ': 'a', 'ặ': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ẩ': 'a', 'ẫ': 'a', 'ậ': 'a',
      'đ': 'd', 'Đ': 'D',
      'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ể': 'e', 'ễ': 'e', 'ệ': 'e',
      'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
      'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ổ': 'o', 'ỗ': 'o', 'ộ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ở': 'o', 'ỡ': 'o', 'ợ': 'o',
      'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ử': 'u', 'ữ': 'u', 'ự': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y',
    };
    final sb = StringBuffer();
    for (final ch in str.split('')) {
      final lower = ch.toLowerCase();
      if (map.containsKey(ch)) {
        sb.write(map[ch]);
      } else if (map.containsKey(lower)) {
        sb.write(map[lower]!.toUpperCase());
      } else {
        sb.write(ch);
      }
    }
    return sb.toString().replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Tạo chuỗi EMVCo VietQR chuẩn Napas 247 hoạt động 100% offline trên PDF
  static String buildEmvPayload({
    required String bankCode,
    required String accountNo,
    required int amount,
    required String description,
  }) {
    final bank = banks.firstWhere(
      (b) => b.code == bankCode,
      orElse: () => banks.first,
    );
    final acc = accountNo.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
    if (acc.isEmpty) return '';

    final consumer = _tlv('00', bank.bin) + _tlv('01', acc);
    final merchantInfo = _tlv('00', 'A000000727') +
        _tlv('01', consumer) +
        _tlv('02', 'QRIBFTTA');

    final cleanDesc = stripDiacritics(description);
    final shortDesc = cleanDesc.length > 40 ? cleanDesc.substring(0, 40) : cleanDesc;

    final body = _tlv('00', '01') +
        _tlv('01', amount > 0 ? '12' : '11') +
        _tlv('38', merchantInfo) +
        _tlv('53', '704') +
        (amount > 0 ? _tlv('54', amount.toString()) : '') +
        _tlv('58', 'VN') +
        (shortDesc.isNotEmpty ? _tlv('62', _tlv('08', shortDesc)) : '') +
        '6304';

    return body + _crc16(body);
  }

  static String buildQuickLink({
    required String bankCode,
    required String accountNo,
    required int amount,
    required String description,
    String accountName = '',
  }) {
    final acc = accountNo.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
    if (acc.isEmpty) return '';
    final info = Uri.encodeComponent(stripDiacritics(description));
    final name = Uri.encodeComponent(stripDiacritics(accountName));
    return 'https://img.vietqr.io/image/$bankCode-$acc-compact2.png?amount=$amount&addInfo=$info&accountName=$name';
  }
}
