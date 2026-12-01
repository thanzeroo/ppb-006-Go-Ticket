import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_ticket_user/core/services/qris_service.dart';

void main() {
  group('QrisService DANA Bisnis Dynamic QRIS', () {
    const sampleDanaStatic =
        '00020101021126570011ID.DANA.WWW011893600915300000000102091234567890303UMI51440014ID.CO.QRIS.WWW0215ID10200000000010303UMI5204581253033605802ID5912WARUNG MAJU 6007BANDUNG61054011163041234';

    test('converts static QRIS into valid dynamic QRIS with exact amount', () {
      final dynamicQris = QrisService.convertToDynamicFrom(sampleDanaStatic, 450000);

      // Must switch initiation point Tag 01 from 11 (static) to 12 (dynamic)
      expect(dynamicQris.contains('010212'), isTrue);
      // Must embed Tag 54 with length 06 and exact IDR amount 450000
      expect(dynamicQris.contains('5406450000'), isTrue);
      // CRC16-CCITT must validate cleanly
      expect(QrisService.isValidCrc(dynamicQris), isTrue);
    });

    test('parses DANA merchant metadata cleanly', () {
      final info = QrisService.getMerchantInfo(sampleDanaStatic);

      expect(info.provider, 'DANA Bisnis');
      expect(info.name, 'WARUNG MAJU');
      expect(info.city, 'BANDUNG');
      expect(info.isDynamic, isFalse);

      final dynamicQris = QrisService.convertToDynamicFrom(sampleDanaStatic, 125000);
      final dynInfo = QrisService.getMerchantInfo(dynamicQris);
      expect(dynInfo.isDynamic, isTrue);
      expect(dynInfo.provider, 'DANA Bisnis');
    });

    test('default fallback QRIS generates valid dynamic CRC for any amount', () {
      final dynamicQris = QrisService.convertToDynamic(325000);

      expect(dynamicQris.contains('010212'), isTrue);
      expect(dynamicQris.contains('5406325000'), isTrue);
      expect(QrisService.isValidCrc(dynamicQris), isTrue);
    });

    test('local .env QRIS_MERCHANT_STATIC (when present) converts to dynamic QRIS', () {
      final envFile = File('.env');
      if (!envFile.existsSync()) return;

      dotenv.testLoad(fileInput: envFile.readAsStringSync());
      final configured = dotenv.env['QRIS_MERCHANT_STATIC']?.trim() ?? '';
      if (configured.isEmpty) return;

      expect(QrisService.isValidCrc(configured), isTrue);
      expect(QrisService.isMerchantConfigured, isTrue);

      final info = QrisService.getMerchantInfo();
      expect(info.provider, 'DANA Bisnis');
      expect(info.name, isNotEmpty);

      final dynamicQris = QrisService.convertToDynamic(500000);
      expect(dynamicQris.contains('010212'), isTrue);
      expect(dynamicQris.contains('5406500000'), isTrue);
      expect(QrisService.isValidCrc(dynamicQris), isTrue);
    });
  });
}
