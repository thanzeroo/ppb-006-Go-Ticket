// =============================================================================
// FILE: lib/models/booking_model.dart
// RESPONSIBILITY: Model data untuk Pemesanan (Booking) hotel di Go Ticket.
// Mencakup:
// - Informasi booking (ID, tamu, kamar, hotel, tanggal)
// - Status booking (lifecycle dari pending sampai selesai)
// - Informasi pembayaran
// - Data check-in / check-out
// - E-Tiket (QR code data)
// =============================================================================

import '../constants/app_constants.dart';

/// Enum status pemesanan / lifecycle booking di Go Ticket
enum BookingStatus {
  /// Booking dibuat, menunggu pembayaran dari Customer
  pendingPayment,

  /// Pembayaran terdeteksi, menunggu konfirmasi manual dari Staff FO
  pendingVerification,

  /// Pembayaran sudah diverifikasi, booking dikonfirmasi — siap check-in
  confirmed,

  /// Tamu sudah melakukan check-in — kamar berstatus Occupied
  checkedIn,

  /// Tamu sudah melakukan check-out — kamar berstatus Dirty
  checkedOut,

  /// Booking dibatalkan (oleh customer atau sistem)
  cancelled,

  /// Booking expired karena tidak bayar dalam batas waktu
  expired,
}

/// Extension untuk BookingStatus
extension BookingStatusExtension on BookingStatus {
  String get apiValue {
    switch (this) {
      case BookingStatus.pendingPayment:
        return 'pending_payment';
      case BookingStatus.pendingVerification:
        return 'pending_verification';
      case BookingStatus.confirmed:
        return 'confirmed';
      case BookingStatus.checkedIn:
        return 'checked_in';
      case BookingStatus.checkedOut:
        return 'checked_out';
      case BookingStatus.cancelled:
        return 'cancelled';
      case BookingStatus.expired:
        return 'expired';
    }
  }

  static BookingStatus fromString(String value) {
    switch (value) {
      case 'pending_verification':
        return BookingStatus.pendingVerification;
      case 'confirmed':
        return BookingStatus.confirmed;
      case 'checked_in':
        return BookingStatus.checkedIn;
      case 'checked_out':
        return BookingStatus.checkedOut;
      case 'cancelled':
        return BookingStatus.cancelled;
      case 'expired':
        return BookingStatus.expired;
      default:
        return BookingStatus.pendingPayment;
    }
  }

  String get displayName {
    switch (this) {
      case BookingStatus.pendingPayment:
        return 'Menunggu Pembayaran';
      case BookingStatus.pendingVerification:
        return 'Menunggu Verifikasi';
      case BookingStatus.confirmed:
        return 'Dikonfirmasi';
      case BookingStatus.checkedIn:
        return 'Check-in';
      case BookingStatus.checkedOut:
        return 'Selesai';
      case BookingStatus.cancelled:
        return 'Dibatalkan';
      case BookingStatus.expired:
        return 'Kedaluwarsa';
    }
  }

  /// [true] jika booking masih aktif / bisa ditampilkan di upcoming trips
  bool get isActive =>
      this == BookingStatus.confirmed || this == BookingStatus.checkedIn;

  /// [true] jika booking sudah selesai (bisa diberikan review)
  bool get isCompleted => this == BookingStatus.checkedOut;

  /// [true] jika booking berakhir tidak baik (cancelled / expired)
  bool get isTerminated =>
      this == BookingStatus.cancelled || this == BookingStatus.expired;
}

// =============================================================================
// BOOKING MODEL
// =============================================================================

/// Model data pemesanan hotel di Go Ticket.
class BookingModel {
  /// ID unik booking dari database
  final String id;

  /// Kode booking yang ditampilkan ke user (misalnya: 'GT-20261005-001')
  final String bookingCode;

  /// ID Customer yang melakukan booking
  final String customerId;

  /// Nama Customer (untuk display tanpa join)
  final String customerName;

  /// Nomor HP Customer
  final String? customerPhone;

  /// ID Hotel yang dipesan
  final String hotelId;

  /// Nama Hotel (untuk display)
  final String hotelName;

  /// ID Kamar yang dipesan
  final String roomId;

  /// Nama / Tipe Kamar (untuk display)
  final String roomTypeName;

  /// Nomor kamar
  final String? roomNumber;

  /// Tanggal check-in
  final DateTime checkInDate;

  /// Tanggal check-out
  final DateTime checkOutDate;

  /// Jumlah malam menginap
  final int totalNights;

  /// Jumlah tamu
  final int guestCount;

  /// Permintaan khusus dari tamu (opsional)
  final String? specialRequest;

  /// Harga kamar per malam yang digunakan saat booking dibuat
  final int pricePerNight;

  /// Total harga sebelum diskon
  final int subtotal;

  /// Jumlah diskon
  final int discountAmount;

  /// Kode promo yang digunakan (jika ada)
  final String? promoCode;

  /// Total yang harus dibayar (setelah diskon)
  final int totalAmount;

  /// Metode pembayaran yang dipilih
  final String? paymentMethod;

  /// Status pembayaran
  final String? paymentStatus;

  /// ID transaksi dari payment gateway
  final String? paymentTransactionId;

  /// URL bukti transfer / payment (jika ada)
  final String? paymentProofUrl;

  /// Tanggal pembayaran berhasil
  final DateTime? paidAt;

  /// Status booking saat ini
  final BookingStatus status;

  /// Data QR code untuk E-Tiket check-in
  final String? qrCodeData;

  /// Waktu aktual check-in (diisi oleh Staff FO)
  final DateTime? actualCheckInTime;

  /// Waktu aktual check-out (diisi oleh Staff FO)
  final DateTime? actualCheckOutTime;

  /// Catatan dari Staff FO saat checkout (kerusakan/minibar)
  final String? checkoutNotes;

  /// Apakah sudah memberikan review
  final bool hasReviewed;

  /// Tanggal booking dibuat
  final DateTime? createdAt;

  final String? _hotelAddress;
  final String? _hotelImageUrl;
  final String? _guestEmail;
  final int? _totalRooms;
  final int? _taxAndServiceFee;

  const BookingModel({
    required this.id,
    required this.bookingCode,
    String? customerId,
    String? userId,
    String? customerName,
    String? guestName,
    required this.hotelId,
    required this.hotelName,
    required this.roomId,
    required this.roomTypeName,
    required this.checkInDate,
    required this.checkOutDate,
    int? totalNights,
    int? nights,
    int? guestCount,
    int? totalGuests,
    required this.pricePerNight,
    int? subtotal,
    int? subtotalPrice,
    int? totalAmount,
    int? totalPrice,
    String? customerPhone,
    String? guestPhoneNumber,
    this.roomNumber,
    this.specialRequest,
    this.discountAmount = 0,
    this.promoCode,
    this.paymentMethod,
    String? paymentStatus,
    this.paymentTransactionId,
    this.paymentProofUrl,
    this.paidAt,
    this.status = BookingStatus.pendingPayment,
    this.qrCodeData,
    this.actualCheckInTime,
    this.actualCheckOutTime,
    this.checkoutNotes,
    this.hasReviewed = false,
    this.createdAt,
    this._hotelAddress,
    this._hotelImageUrl,
    this._guestEmail,
    this._totalRooms,
    this._taxAndServiceFee,
    bool? isPaid,
  })  : customerId = customerId ?? userId ?? '',
        customerName = customerName ?? guestName ?? '',
        customerPhone = customerPhone ?? guestPhoneNumber,
        totalNights = totalNights ?? nights ?? 1,
        guestCount = guestCount ?? totalGuests ?? 1,
        subtotal = subtotal ?? subtotalPrice ?? 0,
        totalAmount = totalAmount ?? totalPrice ?? 0,
        paymentStatus = isPaid == true ? 'paid' : paymentStatus;

  String get userId => customerId;
  String get guestName => customerName;
  String? get guestPhoneNumber => customerPhone;
  String? get guestEmail => _guestEmail ?? 'customer@goticket.id';
  String? get hotelAddress => _hotelAddress ?? 'Jl. Penginapan, Malang';
  String? get hotelImageUrl => _hotelImageUrl ?? '';
  int get nights => totalNights;
  int get totalGuests => guestCount;
  int get totalRooms => _totalRooms ?? 1;
  int get totalPrice => totalAmount;
  int get subtotalPrice => subtotal;
  int get taxAndServiceFee =>
      _taxAndServiceFee ?? (totalAmount * AppConstants.taxAndServiceRate).round();
  bool get isPaid =>
      paymentStatus == 'paid' ||
      paidAt != null ||
      status != BookingStatus.pendingPayment;
  DateTime? get checkedInAt => actualCheckInTime;
  DateTime? get checkedOutAt => actualCheckOutTime;

  // ---------------------------------------------------------------------------
  // SERIALIZATION
  // ---------------------------------------------------------------------------

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    BookingStatus parseBookingStatus(dynamic val) {
      if (val == null) return BookingStatus.confirmed;
      final s = val.toString().toLowerCase();
      if (s == 'confirmed' || s == 'dikonfirmasi') return BookingStatus.confirmed;
      if (s == 'checked_in' || s == 'checkin') return BookingStatus.checkedIn;
      if (s == 'checked_out' || s == 'checkout') return BookingStatus.checkedOut;
      if (s == 'cancelled' || s == 'batal') return BookingStatus.cancelled;
      if (s == 'pending') return BookingStatus.pendingPayment;
      return BookingStatusExtension.fromString(s);
    }

    final ciStr = json['check_in_date'] ?? json['tgl_checkin'];
    final coStr = json['check_out_date'] ?? json['tgl_checkout'];

    final eticketList = json['eticket'];
    final eticketMap = (eticketList is List && eticketList.isNotEmpty)
        ? eticketList.first as Map<String, dynamic>?
        : (eticketList is Map ? Map<String, dynamic>.from(eticketList) : null);

    final paymentList = json['pembayaran'];
    final paymentMap = (paymentList is List && paymentList.isNotEmpty)
        ? paymentList.first as Map<String, dynamic>?
        : (paymentList is Map ? Map<String, dynamic>.from(paymentList) : null);

    final hotelMap = json['mitra_penginapan'] as Map<String, dynamic>?;
    final roomMap = json['tipe_kamar'] as Map<String, dynamic>?;

    final hotelAddr = json['hotel_address'] ??
        (hotelMap != null
            ? '${hotelMap['kota_wilayah'] ?? ''} • ${hotelMap['alamat_lengkap'] ?? ''}'
            : null);

    String? resolvedHotelImg = json['hotel_image_url']?.toString();
    if ((resolvedHotelImg == null || resolvedHotelImg.isEmpty) &&
        hotelMap != null) {
      resolvedHotelImg = hotelMap['main_image_url']?.toString();
      if ((resolvedHotelImg == null || resolvedHotelImg.isEmpty) &&
          hotelMap['fasilitas_properti'] is List) {
        for (final f in (hotelMap['fasilitas_properti'] as List)) {
          if (f is Map) {
            final cat = f['kategori']?.toString() ?? '';
            final name = f['nama_fasilitas']?.toString().trim() ?? '';
            if (cat == 'foto_utama' && name.isNotEmpty) {
              resolvedHotelImg = name;
              break;
            }
            if (cat == 'foto_galeri' && name.isNotEmpty) {
              resolvedHotelImg ??= name;
            }
          }
        }
      }
    }

    return BookingModel(
      id: json['id']?.toString() ?? json['id_booking']?.toString() ?? '',
      bookingCode: json['booking_code'] ??
          json['kode_booking'] ??
          'GT-BKG-${json['id_booking'] ?? '0000'}',
      customerId:
          json['customer_id']?.toString() ?? json['id_user']?.toString() ?? '',
      customerName: json['customer_name'] ??
          json['guest_name'] ??
          (json['users'] != null
              ? json['users']['nama_lengkap']
              : 'Tamu Go Ticket'),
      customerPhone: json['customer_phone'] ?? json['guest_phone_number'],
      hotelId: json['hotel_id']?.toString() ??
          json['id_penginapan']?.toString() ??
          '',
      hotelName: json['hotel_name'] ??
          hotelMap?['nama_properti'] ??
          'Aruna Stay',
      hotelAddress: hotelAddr,
      hotelImageUrl: resolvedHotelImg,
      roomId: json['room_id']?.toString() ??
          json['id_tipe_kamar']?.toString() ??
          '',
      roomTypeName: json['room_type_name'] ??
          roomMap?['nama_tipe'] ??
          'Standard Room',
      roomNumber: json['room_number'] ??
          (json['kamar'] != null ? json['kamar']['nomor_kamar'] : '101'),
      checkInDate: ciStr != null
          ? (DateTime.tryParse(ciStr) ?? DateTime.now())
          : DateTime.now(),
      checkOutDate: coStr != null
          ? (DateTime.tryParse(coStr) ??
              DateTime.now().add(const Duration(days: 1)))
          : DateTime.now().add(const Duration(days: 1)),
      totalNights: json['total_nights'] ?? json['jml_malam'] ?? 1,
      guestCount: json['guest_count'] ??
          ((json['jml_dewasa'] as num? ?? 1) +
                  (json['jml_anak'] as num? ?? 0))
              .toInt(),
      specialRequest: json['special_request'] ?? json['permintaan_khusus'],
      pricePerNight: (json['price_per_night'] as num?)?.toInt() ?? 250000,
      subtotal: (json['subtotal'] as num?)?.toInt() ??
          (json['total_harga'] as num?)?.toInt() ??
          0,
      discountAmount: (json['discount_amount'] as num?)?.toInt() ??
          (json['potongan_diskon'] as num?)?.toInt() ??
          0,
      promoCode: json['promo_code'] ??
          (json['id_promo'] != null ? 'PROMO-${json['id_promo']}' : null),
      totalAmount: (json['total_amount'] as num?)?.toInt() ??
          (json['total_harga'] as num?)?.toInt() ??
          0,
      paymentMethod: paymentMap?['metode_pembayaran'] ??
          json['payment_method'] ??
          'QRIS / Virtual Account',
      paymentStatus: paymentMap?['status_pembayaran'] ??
          json['payment_status'] ??
          'paid',
      paymentTransactionId: paymentMap?['no_referensi_trx'] ??
          json['payment_transaction_id'],
      paymentProofUrl: json['payment_proof_url'],
      paidAt: json['paid_at'] != null
          ? DateTime.tryParse(json['paid_at'])
          : (json['tgl_booking'] != null
              ? DateTime.tryParse(json['tgl_booking'])
              : null),
      status: parseBookingStatus(json['status_booking'] ?? json['status']),
      qrCodeData: eticketMap?['qr_code_token'] ??
          json['qr_code_data'] ??
          json['kode_booking'],
      actualCheckInTime: json['actual_check_in_time'] != null
          ? DateTime.tryParse(json['actual_check_in_time'])
          : null,
      actualCheckOutTime: json['actual_check_out_time'] != null
          ? DateTime.tryParse(json['actual_check_out_time'])
          : null,
      checkoutNotes: json['checkout_notes'],
      hasReviewed: json['has_reviewed'] ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : (json['tgl_booking'] != null
              ? DateTime.tryParse(json['tgl_booking'])
              : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'booking_code': bookingCode,
      'customer_id': customerId,
      'customer_name': customerName,
      'hotel_id': hotelId,
      'hotel_name': hotelName,
      'room_id': roomId,
      'room_type_name': roomTypeName,
      'check_in_date': checkInDate.toIso8601String().substring(0, 10),
      'check_out_date': checkOutDate.toIso8601String().substring(0, 10),
      'total_nights': totalNights,
      'guest_count': guestCount,
      'price_per_night': pricePerNight,
      'subtotal': subtotal,
      'discount_amount': discountAmount,
      'total_amount': totalAmount,
      'status': status.apiValue,
      'has_reviewed': hasReviewed,
    };
  }

  BookingModel copyWith({
    BookingStatus? status,
    bool? hasReviewed,
    String? qrCodeData,
    DateTime? checkedInAt,
    DateTime? checkedOutAt,
    DateTime? actualCheckInTime,
    DateTime? actualCheckOutTime,
    bool? isPaid,
    DateTime? paidAt,
    String? paymentStatus,
    String? roomNumber,
  }) {
    return BookingModel(
      id: id,
      bookingCode: bookingCode,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      hotelId: hotelId,
      hotelName: hotelName,
      roomId: roomId,
      roomTypeName: roomTypeName,
      roomNumber: roomNumber ?? this.roomNumber,
      checkInDate: checkInDate,
      checkOutDate: checkOutDate,
      totalNights: totalNights,
      guestCount: guestCount,
      specialRequest: specialRequest,
      pricePerNight: pricePerNight,
      subtotal: subtotal,
      discountAmount: discountAmount,
      promoCode: promoCode,
      totalAmount: totalAmount,
      paymentMethod: paymentMethod,
      paymentStatus: isPaid == true
          ? 'paid'
          : (paymentStatus ?? this.paymentStatus),
      paymentTransactionId: paymentTransactionId,
      paymentProofUrl: paymentProofUrl,
      paidAt: paidAt ?? this.paidAt,
      status: status ?? this.status,
      qrCodeData: qrCodeData ?? this.qrCodeData,
      actualCheckInTime:
          checkedInAt ?? actualCheckInTime ?? this.actualCheckInTime,
      actualCheckOutTime:
          checkedOutAt ?? actualCheckOutTime ?? this.actualCheckOutTime,
      checkoutNotes: checkoutNotes,
      hasReviewed: hasReviewed ?? this.hasReviewed,
      createdAt: createdAt,
    );
  }

  @override
  String toString() =>
      'BookingModel(id: $id, code: $bookingCode, status: ${status.displayName})';
}
