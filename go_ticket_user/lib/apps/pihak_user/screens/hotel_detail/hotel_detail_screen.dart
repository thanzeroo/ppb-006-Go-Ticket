import 'dart:io';
import 'package:flutter/material.dart';

import 'package:go_ticket_user/core/models/booking_args.dart';
import 'package:go_ticket_user/core/models/review_model.dart';
import 'package:go_ticket_user/core/services/auth_service.dart';
import 'package:go_ticket_user/core/services/customer_data_service.dart';
import 'package:go_ticket_user/core/services/device_maps_service.dart';
import 'package:go_ticket_user/core/services/review_service.dart';
import '../../router/customer_router.dart';
import 'package:go_ticket_user/core/widgets/gt_ui.dart';
import '../../services/user_booking_storage.dart';

/// Detail hotel (Figma: "USER Page Hotel").
class HotelDetailScreen extends StatefulWidget {
  /// Map hotel dari tab Beranda/Cari/Tersimpan, atau BookingArgs.
  final dynamic arguments;
  const HotelDetailScreen({super.key, this.arguments});

  @override
  State<HotelDetailScreen> createState() => _HotelDetailScreenState();
}

class _HotelDetailScreenState extends State<HotelDetailScreen> {
  late final BookingArgs _args = BookingArgs.fromHotel(widget.arguments);
  bool _fav = false;
  List<ReviewModel> _reviews = [];
  bool _loadingReviews = true;

  @override
  void initState() {
    super.initState();
    _checkSavedAndLoadReviews();
  }

  Future<void> _checkSavedAndLoadReviews() async {
    final isSaved =
        await CustomerDataService.instance.isHotelSaved(_args.hotelId);
    final remoteReviews =
        await ReviewService.instance.getReviewsByHotel(_args.hotelId);
    final localReviews =
        await UserBookingStorage.instance.getReviewsByHotel(_args.hotelId);

    final Map<String, ReviewModel> reviewMap = {};
    for (final r in localReviews) {
      reviewMap[r.id] = r;
    }
    for (final r in remoteReviews) {
      if (!reviewMap.containsKey(r.id)) {
        reviewMap[r.id] = r;
      }
    }

    if (mounted) {
      setState(() {
        _fav = isSaved;
        _reviews = reviewMap.values.toList();
        _loadingReviews = false;
      });
    }
  }

  void _openPhotoViewer() {
    if (_args.imageUrl.trim().isEmpty) return;
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: true,
        barrierColor: Colors.black.withValues(alpha: 0.94),
        pageBuilder: (context, _, _) => _SinglePhotoViewer(
          photo: _args.imageUrl,
          title: _args.hotelName,
        ),
      ),
    );
  }

  Future<void> _toggleFav() async {
    final hotelMap = {
      'id': _args.hotelId,
      'name': _args.hotelName,
      'location': _args.location,
      'priceValue': _args.roomPrice,
      'imageUrl': _args.imageUrl,
      'type': _args.hotelType,
    };
    final isSaved =
        await CustomerDataService.instance.toggleSavedHotel(hotelMap);
    if (mounted) {
      setState(() => _fav = isSaved);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isSaved
              ? '${_args.hotelName} disimpan ke favorit'
              : '${_args.hotelName} dihapus dari favorit'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _toRooms() => Navigator.pushNamed(
        context,
        CustomerRouter.roomSelection,
        arguments: _args,
      );

  void _toReviews() => Navigator.pushNamed(
        context,
        CustomerRouter.hotelReviews,
        arguments: _args,
      );

  Future<void> _showAddReviewPopup() async {
    int selectedStars = 5;
    final commentCtrl = TextEditingController();
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text(
            'Tambah Ulasan',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _args.hotelName,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: GT.teal),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final star = i + 1;
                    final lit = star <= selectedStars;
                    return IconButton(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      constraints: const BoxConstraints(),
                      onPressed: isSaving
                          ? null
                          : () => setDialogState(() => selectedStars = star),
                      icon: Icon(
                        lit ? Icons.star_rounded : Icons.star_outline_rounded,
                        size: 32,
                        color: lit ? const Color(0xFFF59E0B) : GT.muted,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: commentCtrl,
                  maxLines: 3,
                  maxLength: 250,
                  decoration: InputDecoration(
                    hintText: 'Tulis pengalaman menginap Anda...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: GT.muted),
                    filled: true,
                    fillColor: GT.soft.withValues(alpha: 0.6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final text = commentCtrl.text.trim();
                      if (text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Isi ulasan terlebih dahulu')),
                        );
                        return;
                      }
                      setDialogState(() => isSaving = true);
                      final user = AuthService.instance.currentUser;
                      final review = ReviewModel(
                        id: 'rev-${DateTime.now().millisecondsSinceEpoch}',
                        bookingId: '',
                        hotelId: _args.hotelId,
                        customerId: user?.id ?? '1',
                        customerName:
                            (user?.fullName.isNotEmpty == true)
                                ? user!.fullName
                                : 'Tamu Go Ticket',
                        overallRating: selectedStars.toDouble(),
                        cleanlinessRating: selectedStars,
                        serviceRating: selectedStars,
                        reviewText: text,
                        createdAt: DateTime.now(),
                      );
                      try {
                        await ReviewService.instance.addReview(review);
                      } catch (_) {}
                      await UserBookingStorage.instance.saveReview(review);
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _checkSavedAndLoadReviews();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Ulasan berhasil disimpan')),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: GT.teal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Kirim'),
            ),
          ],
        ),
      ),
    ).whenComplete(commentCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GT.bg,
      appBar: const GTAppBar(
        title: 'Detail Properti',
        showLogo: false,
        showAvatar: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          _hero(),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            GTChip(
              _args.hotelType.isNotEmpty
                  ? _args.hotelType.toUpperCase()
                  : 'HOTEL MITRA',
              icon: Icons.workspace_premium_rounded,
              bg: GT.sky,
            ),
            const GTChip('Terverifikasi Go Ticket',
                icon: Icons.verified_outlined, bg: Colors.white),
          ]),
          const SizedBox(height: 10),
          Text(
            _args.hotelName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontSize: 24,
                height: 1.15,
                fontWeight: FontWeight.w800,
                color: GT.ink),
          ),
          const SizedBox(height: 14),
          _ratingCard(),
          const SizedBox(height: 20),
          _sectionTitle('Fasilitas Utama'),
          _facilities(),
          const SizedBox(height: 20),
          _sectionTitle('Lokasi'),
          _mapCard(),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Ulasan Tamu',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: GT.ink)),
                ),
              ),
              TextButton.icon(
                onPressed: _showAddReviewPopup,
                icon: const Icon(Icons.rate_review_outlined,
                    size: 16, color: GT.teal),
                label: const Text('Tambah Ulasan',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: GT.teal)),
              ),
            ],
          ),
          if (_loadingReviews)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                  child: CircularProgressIndicator(
                      color: GT.teal, strokeWidth: 2)),
            )
          else if (_reviews.isNotEmpty) ...[
            for (final r in _reviews.take(3))
              _review(
                (r.authorName.isNotEmpty
                    ? r.authorName.substring(0, 1).toUpperCase()
                    : 'G'),
                r.authorName.isNotEmpty ? r.authorName : 'Tamu Go Ticket',
                r.formattedDate.isNotEmpty
                    ? r.formattedDate
                    : 'Tamu Terverifikasi',
                r.overallRating.round(),
                '“${r.comment}”',
                const ['Terverifikasi'],
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _toReviews,
                child: Text('Lihat Semua (${_reviews.length})',
                    style: const TextStyle(
                        color: GT.teal, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
          const SizedBox(height: 10),
          _sectionTitle('Kebijakan Menginap'),
          _policyCard(),
        ],
      ),
      bottomNavigationBar: GTBottomBar(
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('MULAI DARI',
                          style: TextStyle(
                              fontSize: 10,
                              color: GT.muted,
                              fontWeight: FontWeight.w600)),
                      if (_args.originalPrice != null &&
                          _args.originalPrice! > _args.roomPrice)
                        GTChip(
                          'Hemat ${((_args.originalPrice! - _args.roomPrice) *
                                      100 /
                                      _args.originalPrice!)
                                  .round()}%',
                          bg: const Color(0xFFFEE2E2),
                          fg: GT.red,
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(
                        child: Text(
                          rp(_args.roomPrice),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: GT.teal),
                        ),
                      ),
                      const Text('/mlm',
                          style: TextStyle(fontSize: 12, color: GT.muted)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: GTButton(
                label: 'Pilih Kamar',
                trailing: Icons.arrow_forward_rounded,
                onTap: _toRooms,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero() {
    return Stack(
      children: [
        GestureDetector(
          onTap: _openPhotoViewer,
          child: GTImage(
            _args.imageUrl,
            height: 230,
            width: double.infinity,
            radius: 24,
            cacheWidth: 1000,
          ),
        ),
        Positioned(
          right: 12,
          top: 12,
          child: GestureDetector(
            onTap: _toggleFav,
            child: CircleAvatar(
              radius: 20,
              backgroundColor: Colors.white,
              child: Icon(
                _fav ? Icons.favorite : Icons.favorite_border,
                color: _fav ? Colors.red : GT.red,
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _ratingCard() {
    final avg = _reviews.isNotEmpty
        ? _reviews.fold<double>(0, (s, r) => s + r.overallRating) /
            _reviews.length
        : (double.tryParse(_args.rating) ?? 0.0);
    final ratingStr = avg.toStringAsFixed(1);
    final label = avg <= 0
        ? 'Belum Ada Rating'
        : (avg >= 4.5
            ? 'Luar Biasa'
            : avg >= 4.0
                ? 'Sangat Baik'
                : avg >= 3.0
                    ? 'Baik'
                    : avg >= 2.0
                        ? 'Cukup'
                        : 'Kurang');
    final reviewSub = _reviews.isEmpty
        ? 'Jadilah yang pertama mengulas'
        : 'Dari ${_reviews.length} ulasan tamu';
    return GTCard(
      margin: EdgeInsets.zero,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
                color: GT.teal, borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text(ratingStr,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800)),
              const Text('/5.0',
                  style: TextStyle(color: Colors.white70, fontSize: 10)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text('$label ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: GT.ink)),
                  ),
                  const Icon(Icons.star_rounded, color: GT.primary, size: 18),
                ]),
                Text(reviewSub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: GT.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String t, {String? sub}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: GT.ink)),
          if (sub != null)
            Text(sub,
                style: const TextStyle(fontSize: 12, color: GT.muted)),
        ],
      ),
    );
  }

  Widget _facilities() {
    Widget tile(IconData i, String t, String s) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                    radius: 18,
                    backgroundColor: GT.soft,
                    child: Icon(i, color: GT.teal, size: 18)),
                const SizedBox(height: 10),
                Text(t,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: GT.ink)),
                Text(s,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: GT.muted)),
              ],
            ),
          ),
        );
    return Column(children: [
      Row(children: [
        tile(Icons.wifi_rounded, 'WiFi Gratis', 'Area properti'),
        const SizedBox(width: 10),
        tile(Icons.local_parking_rounded, 'Parkir', 'Aman 24 jam'),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        tile(Icons.ac_unit_rounded, 'AC', 'Setiap kamar'),
        const SizedBox(width: 10),
        tile(Icons.support_agent_rounded, 'Resepsionis', 'Layanan 24 jam'),
      ]),
    ]);
  }

  Widget _mapCard() {
    return Container(
      height: 120,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFFE3F1E8), Color(0xFFD7ECF5)],
        ),
      ),
      child: Stack(children: [
        const Positioned(
          right: 24,
          top: 16,
          child: Icon(Icons.map_outlined, size: 68, color: Colors.white70),
        ),
        Positioned(
          left: 12,
          right: 104,
          bottom: 12,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              const CircleAvatar(
                  radius: 14,
                  backgroundColor: GT.sky,
                  child: Icon(Icons.location_on, size: 16, color: GT.teal)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _args.location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: GT.ink),
                    ),
                    const Text('Lokasi properti',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, color: GT.muted)),
                  ],
                ),
              ),
            ]),
          ),
        ),
        Positioned(
          right: 12,
          bottom: 12,
          child: GestureDetector(
            onTap: () async {
              final q = _args.location.trim().isNotEmpty
                  ? '${_args.hotelName}, ${_args.location}'
                  : _args.hotelName;
              final ok = await DeviceMapsService.instance.openGoogleMaps(query: q);
              if (!ok && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Tidak dapat membuka Google Maps')));
              }
            },
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16)),
              child: const Text('Buka Peta',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: GT.teal)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _review(String ini, String name, String meta, int stars,
      String text, List<String> tags) {
    return GTCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            CircleAvatar(
                radius: 18,
                backgroundColor: GT.sky,
                child: Text(ini,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: GT.teal))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: GT.ink)),
                  Text(meta,
                      style:
                          const TextStyle(fontSize: 11, color: GT.muted)),
                ],
              ),
            ),
            Row(children: [
              for (var i = 0; i < 5; i++)
                Icon(
                  i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 15,
                  color: i < stars ? GT.primary : GT.muted,
                ),
            ]),
          ]),
          const SizedBox(height: 10),
          Text(text,
              style: const TextStyle(
                  fontSize: 13, height: 1.5, color: GT.body)),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final t in tags) GTChip(t, bg: GT.sky),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _policyCard() {
    Widget row(IconData i, String t, {Color c = GT.body}) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Icon(i, size: 16, color: c),
            const SizedBox(width: 8),
            Expanded(
                child: Text(t,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: GT.ink))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: GT.sky.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Row(children: const [
          Expanded(
              child: _TimeBox(Icons.login_rounded, 'CHECK-IN MULAI',
                  '14:00 WITA')),
          Expanded(
              child: _TimeBox(Icons.logout_rounded, 'CHECK-OUT MAKS',
                  '12:00 WITA')),
        ]),
        const Divider(height: 24),
        row(Icons.smoke_free_rounded, 'Bebas asap rokok di seluruh tipe kamar',
            c: GT.red),
        row(Icons.pets_rounded, 'Hewan peliharaan tidak diperkenankan',
            c: GT.teal),
        row(Icons.credit_card_rounded,
            'Deposit tunai/kartu dapat diminta saat check-in',
            c: GT.teal),
      ]),
    );
  }
}

class _TimeBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String time;
  const _TimeBox(this.icon, this.label, this.time);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: GT.teal, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: GT.muted)),
              Text(time,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: GT.ink)),
            ],
          ),
        ),
      ],
    );
  }
}

class _SinglePhotoViewer extends StatelessWidget {
  final String photo;
  final String title;

  const _SinglePhotoViewer({
    required this.photo,
    required this.title,
  });

  bool _isLocalFile(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) return false;
    return path.startsWith('/') ||
        path.startsWith('file://') ||
        RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(path);
  }

  Widget _buildPhotoView() {
    final clean = photo.trim();
    if (clean.isEmpty) {
      return const Center(
        child: Icon(Icons.hotel_rounded, color: Colors.white54, size: 64),
      );
    }
    if (_isLocalFile(clean)) {
      final cleanPath = clean.replaceFirst('file://', '');
      return Image.file(
        File(cleanPath),
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Icon(Icons.broken_image, color: Colors.white54, size: 48),
        ),
      );
    }
    return Image.network(
      clean,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return const Center(
          child: CircularProgressIndicator(color: GT.teal),
        );
      },
      errorBuilder: (context, error, stackTrace) => const Center(
        child: Icon(Icons.broken_image, color: Colors.white54, size: 48),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 24,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 3.5,
                child: Center(child: _buildPhotoView()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
