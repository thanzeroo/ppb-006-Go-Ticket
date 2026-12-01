import 'package:flutter/services.dart';

/// Layanan ringan native Android untuk membuka Google Maps dan membaca lokasi GPS terkini
/// tanpa dependensi tambahan agar ukuran aplikasi tetap ringan.
class DeviceMapsService {
  DeviceMapsService._();
  static final DeviceMapsService instance = DeviceMapsService._();

  static const MethodChannel _channel = MethodChannel('com.goticket.user/device');

  /// Membuka Google Maps dengan koordinat [latitude]/[longitude] atau kueri alamat [query].
  Future<bool> openGoogleMaps({
    required String query,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openMaps', {
        'query': query,
        if (latitude != null && latitude != 0.0) 'lat': latitude,
        if (longitude != null && longitude != 0.0) 'lng': longitude,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Mengambil koordinat GPS terkini beserta alamat hasil reverse-geocoding perangkat.
  Future<({double latitude, double longitude, String address})?> getCurrentLocation() async {
    final res = await _channel.invokeMapMethod<String, dynamic>('getCurrentLocation');
    if (res == null) return null;
    final lat = (res['latitude'] as num?)?.toDouble();
    final lng = (res['longitude'] as num?)?.toDouble();
    final address = res['address']?.toString().trim() ?? '';
    if (lat == null || lng == null || address.isEmpty) return null;
    return (latitude: lat, longitude: lng, address: address);
  }
}
