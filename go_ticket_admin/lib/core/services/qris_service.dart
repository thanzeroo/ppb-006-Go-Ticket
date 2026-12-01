// =============================================================================
// FILE: lib/core/services/qris_service.dart
// Mengkonversi QRIS statis merchant (DANA Bisnis / ASPI) menjadi QRIS dinamis
// sehingga nominal pembayaran otomatis terisi ("spill") saat discan oleh
// DANA, GoPay, OVO, ShopeePay, dan m-Banking.
// Algoritma: EMVCo TLV parser + Tag 01=12 + Tag 54=nominal + CRC16-CCITT.
// =============================================================================

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Informasi merchant yang diekstrak dari payload QRIS EMVCo.
class QrisMerchantInfo {
  final String name;
  final String city;
  final String provider;
  final bool isDynamic;
  final bool isConfigured;

  const QrisMerchantInfo({
    required this.name,
    required this.city,
    required this.provider,
    required this.isDynamic,
    required this.isConfigured,
  });
}

/// Utilitas pengonversi payload QRIS statis merchant (mis. DANA Bisnis)
/// menjadi QRIS dinamis sesuai nominal transaksi aplikasi.
class QrisService {
  QrisService._();

  static const String _defineStaticQris =
      String.fromEnvironment('QRIS_MERCHANT_STATIC');

  static const String _placeholderQris =
      '00020101021126670016ID.CO.BNI.WWW011893600009150234523038930303UBE52045499530336054031005802ID5912GO TICKET6013JAKARTA PUSAT63046BF2';

  // ---------------------------------------------------------------------------
  // QRIS Statis Merchant DANA Bisnis
  // Setelah gambar QR DANA Bisnis diterima, tempel payload string QRIS hasil
  // decode di konstanta [merchantStaticQris] ini (atau di .env QRIS_MERCHANT_STATIC).
  // ---------------------------------------------------------------------------
  static const String merchantStaticQris = '';

  /// Mengambil payload QRIS statis aktif: `--dart-define` -> `.env` -> [merchantStaticQris] -> fallback.
  static String get activeStaticQris {
    if (_defineStaticQris.trim().isNotEmpty) {
      return _defineStaticQris.trim();
    }
    try {
      final envQris = dotenv.env['QRIS_MERCHANT_STATIC']?.trim() ?? '';
      if (envQris.isNotEmpty) return envQris;
    } catch (_) {}
    if (merchantStaticQris.trim().isNotEmpty) {
      return merchantStaticQris.trim();
    }
    return _placeholderQris;
  }

  /// Bernilai `true` jika payload QRIS merchant asli (mis. DANA Bisnis) sudah diisi.
  static bool get isMerchantConfigured =>
      activeStaticQris != _placeholderQris && activeStaticQris.isNotEmpty;

  /// Mengambil informasi merchant (nama, kota, penyedia DANA Bisnis/QRIS).
  static QrisMerchantInfo getMerchantInfo([String? qrisPayload]) {
    final payload = (qrisPayload ?? activeStaticQris).trim();
    final elements = _parseTLV(_stripCrc(payload));

    String name = 'Go Ticket';
    String city = 'Indonesia';
    String provider = 'DANA Bisnis';
    bool isDynamic = false;
    bool detectedProvider = false;

    for (final e in elements) {
      final tag = e['tag'] as String;
      final value = e['value'] as String;
      if (tag == '01') {
        isDynamic = value == '12';
      } else if (tag == '59' && value.trim().isNotEmpty) {
        name = value.trim();
      } else if (tag == '60' && value.trim().isNotEmpty) {
        city = value.trim();
      } else if (!detectedProvider &&
          int.tryParse(tag) != null &&
          int.parse(tag) >= 26 &&
          int.parse(tag) <= 51) {
        final upper = value.toUpperCase();
        if (upper.contains('DANA')) {
          provider = 'DANA Bisnis';
          detectedProvider = true;
        } else if (upper.contains('GOPAY')) {
          provider = 'GoPay';
          detectedProvider = true;
        } else if (upper.contains('OVO')) {
          provider = 'OVO';
          detectedProvider = true;
        } else if (upper.contains('SHOPEE')) {
          provider = 'ShopeePay';
          detectedProvider = true;
        } else if (upper.contains('ID.CO.') || upper.contains('COM.')) {
          provider = 'QRIS';
          detectedProvider = true;
        }
      }
    }

    return QrisMerchantInfo(
      name: name,
      city: city,
      provider: provider,
      isDynamic: isDynamic,
      isConfigured: isMerchantConfigured,
    );
  }

  /// Konversi QRIS statis aktif -> QRIS dinamis dengan nominal [amountIDR].
  /// Mengembalikan string QRIS dinamis yang siap di-render oleh QrImageView.
  static String convertToDynamic(int amountIDR) {
    return convertToDynamicFrom(activeStaticQris, amountIDR);
  }

  /// Konversi payload [staticQris] tertentu -> QRIS dinamis dengan nominal [amountIDR].
  static String convertToDynamicFrom(String staticQris, int amountIDR) {
    final cleaned = staticQris.trim();
    if (cleaned.isEmpty || amountIDR <= 0) {
      return cleaned.isNotEmpty ? cleaned : 'GOTICKET-PAY-$amountIDR';
    }
    try {
      return _convert(cleaned, amountIDR);
    } catch (_) {
      return 'GOTICKET-PAY-$amountIDR';
    }
  }

  /// Memvalidasi checksum CRC16-CCITT pada payload QRIS EMVCo.
  static bool isValidCrc(String qrisPayload) {
    final trimmed = qrisPayload.trim();
    if (trimmed.length < 12) return false;
    final match = RegExp(r'6304([0-9A-Fa-f]{4})$').firstMatch(trimmed);
    if (match == null) return false;
    final dataWithoutCrcValue = trimmed.substring(0, trimmed.length - 4);
    final expectedCrc = _crc16(dataWithoutCrcValue);
    return match.group(1)!.toUpperCase() == expectedCrc;
  }

  // ---------------------------------------------------------------------------
  // Internal implementation
  // ---------------------------------------------------------------------------

  static String _stripCrc(String qris) {
    final match = RegExp(r'6304[0-9A-Fa-f]{4}$').firstMatch(qris);
    if (match != null) {
      return qris.substring(0, match.start);
    }
    return qris;
  }

  static String _convert(String staticQris, int amount) {
    final raw = _stripCrc(staticQris);
    final elements = _parseTLV(raw);
    if (elements.isEmpty) {
      throw const FormatException('Payload QRIS tidak valid');
    }

    final amountStr = amount.toString();
    final out = StringBuffer();
    bool amountInserted = false;
    bool hasPointOfInitiation = false;

    for (final e in elements) {
      final tag = e['tag'] as String;
      final value = e['value'] as String;

      // Tag 01: ubah dari "11" (statis) ke "12" (dinamis agar nominal otomatis terisi)
      if (tag == '01') {
        out.write(_buildTLVElement(tag, '12'));
        hasPointOfInitiation = true;
        continue;
      }

      // Skip tag nominal/tip/CRC lama agar diganti nominal baru
      if (tag == '54' ||
          tag == '55' ||
          tag == '56' ||
          tag == '57' ||
          tag == '63') {
        continue;
      }

      // Sisipkan Tag 54 (Transaction Amount) sebelum Tag 58 (Country Code)
      if (tag == '58' && !amountInserted) {
        out.write(_buildTLVElement('54', amountStr));
        amountInserted = true;
      }

      out.write(_buildTLVElement(tag, value));
    }

    if (!amountInserted) {
      out.write(_buildTLVElement('54', amountStr));
    }

    var body = out.toString();
    if (!hasPointOfInitiation && body.startsWith('000201')) {
      body = '000201010212${body.substring(6)}';
    }

    final withCrcTag = '${body}6304';
    final crc = _crc16(withCrcTag);
    return '$withCrcTag$crc';
  }

  // ---------------------------------------------------------------------------
  // TLV Parser — format: 2-digit tag + 2-digit length + value
  // ---------------------------------------------------------------------------
  static List<Map<String, dynamic>> _parseTLV(String data) {
    final result = <Map<String, dynamic>>[];
    int i = 0;
    while (i + 4 <= data.length) {
      final tag = data.substring(i, i + 2);
      final lenStr = data.substring(i + 2, i + 4);
      final len = int.tryParse(lenStr);
      if (len == null || len < 0) break;
      i += 4;
      if (i + len > data.length) break;
      final value = data.substring(i, i + len);
      result.add({'tag': tag, 'length': len, 'value': value});
      i += len;
    }
    return result;
  }

  static String _buildTLVElement(String tag, String value) {
    final len = value.length.toString().padLeft(2, '0');
    return '$tag$len$value';
  }

  // ---------------------------------------------------------------------------
  // CRC16-CCITT (XModem) — poly 0x1021, init 0xFFFF
  // ---------------------------------------------------------------------------
  static String _crc16(String data) {
    int crc = 0xFFFF;
    for (final char in data.codeUnits) {
      crc ^= (char << 8);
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
}
