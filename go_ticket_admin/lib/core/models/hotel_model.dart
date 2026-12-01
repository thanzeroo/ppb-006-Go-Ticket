// =============================================================================
// FILE: lib/models/hotel_model.dart
// RESPONSIBILITY: Model data untuk Hotel Mitra di platform Go Ticket.
// Mencakup:
// - Informasi dasar hotel (nama, alamat, kota, deskripsi, foto)
// - Fasilitas / amenities hotel
// - Status hotel (pending approval, active, suspended)
// - Informasi kontak dan koordinat lokasi
// - Rating dan jumlah review
// =============================================================================

import '../config/supabase_config.dart';
import '../constants/app_constants.dart';

/// Enum status hotel di platform Go Ticket
enum HotelStatus {
  /// Hotel baru mendaftar, menunggu persetujuan Super Admin
  pending,

  /// Hotel aktif dan bisa dipesan oleh Customer
  active,

  /// Hotel ditangguhkan oleh Super Admin (sementara tidak bisa dipesan)
  suspended,

  /// Hotel ditolak oleh Super Admin
  rejected,
}

/// Extension untuk HotelStatus
extension HotelStatusExtension on HotelStatus {
  String get apiValue {
    switch (this) {
      case HotelStatus.pending:
        return 'pending';
      case HotelStatus.active:
        return 'active';
      case HotelStatus.suspended:
        return 'suspended';
      case HotelStatus.rejected:
        return 'rejected';
    }
  }

  static HotelStatus fromString(String value) {
    switch (value) {
      case 'active':
        return HotelStatus.active;
      case 'suspended':
        return HotelStatus.suspended;
      case 'rejected':
        return HotelStatus.rejected;
      default:
        return HotelStatus.pending;
    }
  }

  String get displayName {
    switch (this) {
      case HotelStatus.pending:
        return 'Menunggu Persetujuan';
      case HotelStatus.active:
        return 'Aktif';
      case HotelStatus.suspended:
        return 'Ditangguhkan';
      case HotelStatus.rejected:
        return 'Ditolak';
    }
  }
}

// =============================================================================
// HOTEL MODEL
// =============================================================================

/// Model data lengkap untuk Hotel Mitra Go Ticket.
class HotelModel {
  /// ID unik hotel dari database
  final String id;

  /// Nama hotel
  final String name;

  /// Deskripsi singkat hotel (untuk tampilan list)
  final String? shortDescription;

  /// Deskripsi lengkap hotel (untuk halaman detail)
  final String? fullDescription;

  /// Alamat lengkap hotel
  final String address;

  /// Kota lokasi hotel
  final String city;

  /// Provinsi lokasi hotel
  final String province;

  /// Kode pos hotel
  final String? postalCode;

  /// Latitude koordinat GPS hotel
  final double? latitude;

  /// Longitude koordinat GPS hotel
  final double? longitude;

  /// Nomor telepon hotel
  final String? phoneNumber;

  /// Email hotel
  final String? email;

  /// Website hotel (opsional)
  final String? website;

  /// URL foto utama hotel (thumbnail)
  final String? mainImageUrl;

  /// Daftar URL foto hotel (galeri)
  final List<String> imageUrls;

  /// Daftar fasilitas hotel (misalnya: 'WiFi', 'Kolam Renang', 'Parkir')
  final List<String> amenities;

  /// Rating rata-rata hotel (1.0 - 5.0)
  final double rating;

  /// Total jumlah review
  final int reviewCount;

  /// Status hotel di platform
  final HotelStatus status;

  /// ID Admin Hotel (owner) yang mengelola hotel ini
  final String? adminUserId;

  /// Harga kamar termurah (untuk display 'Mulai dari...')
  final int? startingPrice;

  /// Total jumlah kamar
  final int? totalRooms;

  /// Tanggal hotel didaftarkan di platform
  final DateTime? registeredAt;

  /// Tanggal disetujui oleh Super Admin
  final DateTime? approvedAt;

  final int? _starRating;
  final int? _originalPrice;
  final bool? _isRecommended;
  final bool? _isPopular;
  final String? _whatsapp;
  final String? _checkInTime;
  final String? _checkOutTime;
  final String? _cancellationPolicy;

  /// Kredensial akun Administrator otomatis saat hotel baru didaftarkan
  final String? generatedAdminEmail;
  final String? generatedAdminPassword;
  final String? generatedAdminStaffId;

  const HotelModel({
    required this.id,
    required this.name,
    required this.address,
    required this.city,
    required this.province,
    this.shortDescription,
    this.fullDescription,
    this.postalCode,
    this.latitude,
    this.longitude,
    this.phoneNumber,
    this.email,
    this.website,
    String? mainImageUrl,
    String? thumbnailUrl,
    List<String> imageUrls = const [],
    List<String>? photoUrls,
    this.amenities = const [],
    this.rating = 0.0,
    this.reviewCount = 0,
    this.status = HotelStatus.pending,
    this.adminUserId,
    int? startingPrice,
    int? pricePerNight,
    this._originalPrice,
    this._starRating,
    this._isRecommended,
    this._isPopular,
    this._whatsapp,
    this._checkInTime,
    this._checkOutTime,
    this._cancellationPolicy,
    this.generatedAdminEmail,
    this.generatedAdminPassword,
    this.generatedAdminStaffId,
    this.totalRooms,
    this.registeredAt,
    this.approvedAt,
  })  : mainImageUrl = mainImageUrl ?? thumbnailUrl,
        imageUrls = photoUrls ?? imageUrls,
        startingPrice = startingPrice ?? pricePerNight;

  // ---------------------------------------------------------------------------
  // CONVENIENCE GETTERS
  // ---------------------------------------------------------------------------

  /// Mengembalikan lokasi ringkas: 'Kota, Provinsi'
  String get location => '$city, $province';

  /// Mengecek apakah hotel bisa dipesan (status active)
  bool get isBookable => status == HotelStatus.active;

  /// Mendapatkan gambar utama (string kosong jika belum ada, ditangani widget placeholder)
  String get displayImage => mainImageUrl ?? '';

  int get pricePerNight {
    final price = startingPrice;
    return price == null || price <= 0 ? AppConstants.defaultHotelFallbackPrice : price;
  }
  int? get originalPrice => _originalPrice;
  String? get thumbnailUrl => mainImageUrl;
  List<String> get photoUrls => imageUrls;
  int get starRating => _starRating ?? 4;
  bool get isRecommended => _isRecommended ?? true;
  bool get isPopular => _isPopular ?? (rating >= 4.5);

  /// Getter alias untuk kontak & kebijakan
  String? get phone => phoneNumber;
  String? get whatsapp => _whatsapp ?? phoneNumber;
  String? get checkInTime => _checkInTime;
  String? get checkOutTime => _checkOutTime;
  String? get cancellationPolicy => _cancellationPolicy;

  // ---------------------------------------------------------------------------
  // STATIC UTILS UNTUK RESOLVE FOTO & PENYIMPANAN CLOUD
  // ---------------------------------------------------------------------------

  static String extractStorageName(String urlOrPath) {
    if (urlOrPath.contains('/storage/v1/object/public/avatars/')) {
      return urlOrPath
          .split('/storage/v1/object/public/avatars/')
          .last
          .split('?')
          .first;
    }
    if (urlOrPath.contains('/avatars/')) {
      return urlOrPath.split('/avatars/').last.split('?').first;
    }
    if (urlOrPath.length > 90) {
      final uri = Uri.tryParse(urlOrPath);
      if (uri != null && uri.pathSegments.isNotEmpty) {
        final last = uri.pathSegments.last;
        if (last.length <= 90) return last;
      }
      return urlOrPath.substring(0, 90);
    }
    return urlOrPath;
  }

  static String resolvePhotoUrl(String? nameOrUrl) {
    if (nameOrUrl == null || nameOrUrl.trim().isEmpty) {
      return '';
    }
    final trimmed = nameOrUrl.trim();
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('file://') ||
        trimmed.startsWith('/')) {
      return trimmed;
    }
    return SupabaseConfig.storagePublicUrl(
          AppConstants.defaultAvatarBucket,
          trimmed,
        ) ??
        '';
  }

  // ---------------------------------------------------------------------------
  // SERIALIZATION
  // ---------------------------------------------------------------------------

  factory HotelModel.fromJson(Map<String, dynamic> json) {
    double? lat = (json['latitude'] as num?)?.toDouble();
    double? lng = (json['longitude'] as num?)?.toDouble();
    if ((lat == null || lng == null) && json['koordinat_gps'] != null) {
      final parts = json['koordinat_gps'].toString().split(',');
      if (parts.length >= 2) {
        lat = double.tryParse(parts[0].trim());
        lng = double.tryParse(parts[1].trim());
      }
    }

    // Resolusi 1 foto utama hotel & fasilitas dari relasi fasilitas_properti
    String? resolvedMainImage = json['main_image_url']?.toString() ??
        json['thumbnail_url']?.toString() ??
        json['image']?.toString() ??
        json['foto_utama']?.toString();
    String? fallbackFirstGallery;
    final List<String> resolvedAmenities = [];

    if (json['fasilitas_properti'] is List) {
      final facList = json['fasilitas_properti'] as List;
      for (final item in facList) {
        if (item is Map) {
          final cat = (item['kategori_fasilitas'] ?? '')
              .toString()
              .toLowerCase()
              .trim();
          final name = (item['nama_fasilitas'] ?? '').toString().trim();
          if (name.isEmpty) continue;

          if (cat == 'foto_utama') {
            resolvedMainImage = resolvePhotoUrl(name);
          } else if (cat == 'foto_galeri') {
            fallbackFirstGallery ??= resolvePhotoUrl(name);
          } else {
            resolvedAmenities.add(name);
          }
        }
      }
    }

    // Fallback ke foto pertama dari image_urls/photo_urls jika foto utama belum ada
    if (resolvedMainImage == null || resolvedMainImage.trim().isEmpty) {
      if (fallbackFirstGallery != null && fallbackFirstGallery.isNotEmpty) {
        resolvedMainImage = fallbackFirstGallery;
      } else if (json['image_urls'] is List &&
          (json['image_urls'] as List).isNotEmpty) {
        resolvedMainImage =
            resolvePhotoUrl((json['image_urls'] as List).first.toString());
      } else if (json['photo_urls'] is List &&
          (json['photo_urls'] as List).isNotEmpty) {
        resolvedMainImage =
            resolvePhotoUrl((json['photo_urls'] as List).first.toString());
      } else {
        resolvedMainImage = '';
      }
    } else {
      resolvedMainImage = resolvePhotoUrl(resolvedMainImage);
    }

    // Setiap hotel hanya menggunakan 1 foto utama
    final List<String> resolvedGallery =
        resolvedMainImage.isNotEmpty ? [resolvedMainImage] : const [];

    // Hitung startingPrice & totalRooms dari tipe_kamar jika di-join
    int? resolvedStartingPrice = (json['starting_price'] as num?)?.toInt() ??
        (json['deposit_nominal'] as num?)?.toInt() ??
        (json['harga_dasar'] as num?)?.toInt();
    int? resolvedTotalRooms =
        json['total_rooms'] != null ? (json['total_rooms'] as num).toInt() : null;

    if (json['tipe_kamar'] is List && (json['tipe_kamar'] as List).isNotEmpty) {
      final rooms = json['tipe_kamar'] as List;
      int minPrice = 999999999;
      int sumRooms = 0;
      for (final r in rooms) {
        if (r is Map) {
          final price = (r['harga_dasar'] as num?)?.toInt() ??
              (r['weekdayPrice'] as num?)?.toInt();
          if (price != null && price > 0 && price < minPrice) {
            minPrice = price;
          }
          final units = (r['total_unit'] as num?)?.toInt() ??
              (r['totalUnit'] as num?)?.toInt() ??
              1;
          sumRooms += units;
        }
      }
      if (minPrice < 999999999) {
        resolvedStartingPrice = minPrice;
      }
      if (sumRooms > 0) {
        resolvedTotalRooms = sumRooms;
      }
    }

    // Fasilitas
    List<String> finalAmenities = resolvedAmenities.isNotEmpty
        ? resolvedAmenities
        : (json['amenities'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const ['WiFi Cepat', 'Kolam Renang', 'Parkir Gratis', 'AC'];

    double? computedRating;
    int? computedReviewCount;
    if (json['ulasan'] is List) {
      final reviews = json['ulasan'] as List;
      computedReviewCount = reviews.length;
      if (reviews.isNotEmpty) {
        double sum = 0;
        int validCount = 0;
        for (final rev in reviews) {
          if (rev is Map) {
            final score = (rev['rating_bintang'] ??
                    rev['overall_rating'] ??
                    rev['rating']) as num?;
            if (score != null && score > 0) {
              sum += score.toDouble();
              validCount++;
            }
          }
        }
        if (validCount > 0) {
          computedRating = sum / validCount;
        }
      }
    }

    return HotelModel(
      id: json['id']?.toString() ?? json['id_penginapan']?.toString() ?? '',
      name: json['name'] ?? json['nama_properti'] ?? '',
      address: json['address'] ?? json['alamat_lengkap'] ?? '',
      city: json['city'] ?? json['kota_wilayah'] ?? '',
      province: json['province'] ?? json['kota_wilayah'] ?? 'Indonesia',
      shortDescription: json['short_description'] ??
          (json['kota_wilayah'] != null
              ? '${json['kota_wilayah']} • ${json['alamat_lengkap'] ?? ''}'
              : null),
      fullDescription: json['full_description'] ?? json['description'],
      postalCode: json['postal_code'],
      latitude: lat,
      longitude: lng,
      phoneNumber: json['phone_number'] ??
          json['phone'] ??
          json['no_telepon'] ??
          json['whatsapp'],
      email: json['email'],
      website: json['website'],
      mainImageUrl: resolvedMainImage,
      imageUrls: resolvedGallery,
      amenities: finalAmenities,
      rating: computedRating ??
          (json['rating'] as num?)?.toDouble() ??
          (json['rating_rata_rata'] as num?)?.toDouble() ??
          0.0,
      reviewCount: computedReviewCount ??
          (json['review_count'] as num?)?.toInt() ??
          0,
      status: (json['status_operasional'] ?? json['status'])
                  ?.toString()
                  .toLowerCase()
                  .contains('aktif') ==
              true
          ? HotelStatus.active
          : HotelStatusExtension.fromString(json['status'] ?? 'active'),
      adminUserId: json['admin_user_id']?.toString(),
      startingPrice: resolvedStartingPrice ?? 350000,
      totalRooms: resolvedTotalRooms ?? 20,
      whatsapp: json['whatsapp']?.toString(),
      checkInTime: json['waktu_checkin']?.toString() ??
          json['check_in_time']?.toString(),
      checkOutTime: json['waktu_checkout']?.toString() ??
          json['check_out_time']?.toString(),
      cancellationPolicy: json['kebijakan_batal']?.toString() ??
          json['cancellation_policy']?.toString(),
      generatedAdminEmail: json['generated_admin_email']?.toString(),
      generatedAdminPassword: json['generated_admin_password']?.toString(),
      generatedAdminStaffId: json['generated_admin_staff_id']?.toString(),
      registeredAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
      approvedAt: json['approved_at'] != null
          ? DateTime.tryParse(json['approved_at'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'generated_admin_email': generatedAdminEmail,
      'generated_admin_password': generatedAdminPassword,
      'generated_admin_staff_id': generatedAdminStaffId,
      'address': address,
      'city': city,
      'province': province,
      'short_description': shortDescription,
      'full_description': fullDescription,
      'postal_code': postalCode,
      'latitude': latitude,
      'longitude': longitude,
      'phone_number': phoneNumber,
      'email': email,
      'website': website,
      'main_image_url': mainImageUrl,
      'image_urls': imageUrls,
      'amenities': amenities,
      'rating': rating,
      'review_count': reviewCount,
      'status': status.apiValue,
      'admin_user_id': adminUserId,
      'starting_price': startingPrice,
      'total_rooms': totalRooms,
      'whatsapp': _whatsapp,
      'waktu_checkin': _checkInTime,
      'waktu_checkout': _checkOutTime,
      'kebijakan_batal': _cancellationPolicy,
    };
  }

  HotelModel copyWith({
    String? id,
    String? name,
    String? address,
    String? city,
    String? province,
    String? shortDescription,
    String? fullDescription,
    double? rating,
    int? reviewCount,
    HotelStatus? status,
    int? startingPrice,
    String? phoneNumber,
    String? whatsapp,
    String? checkInTime,
    String? checkOutTime,
    String? cancellationPolicy,
  }) {
    return HotelModel(
      id: id ?? this.id,
      name: name ?? this.name,
      address: address ?? this.address,
      city: city ?? this.city,
      province: province ?? this.province,
      shortDescription: shortDescription ?? this.shortDescription,
      fullDescription: fullDescription ?? this.fullDescription,
      postalCode: postalCode,
      latitude: latitude,
      longitude: longitude,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email,
      website: website,
      mainImageUrl: mainImageUrl,
      imageUrls: imageUrls,
      amenities: amenities,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      status: status ?? this.status,
      adminUserId: adminUserId,
      startingPrice: startingPrice ?? this.startingPrice,
      totalRooms: totalRooms,
      whatsapp: whatsapp ?? this.whatsapp,
      checkInTime: checkInTime ?? this.checkInTime,
      checkOutTime: checkOutTime ?? this.checkOutTime,
      cancellationPolicy: cancellationPolicy ?? this.cancellationPolicy,
    );
  }

  @override
  String toString() => 'HotelModel(id: $id, name: $name, city: $city)';
}
