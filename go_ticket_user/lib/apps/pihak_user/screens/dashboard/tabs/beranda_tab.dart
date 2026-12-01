import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:go_ticket_user/core/models/booking_args.dart';
import 'package:go_ticket_user/core/models/hotel_model.dart';
import 'package:go_ticket_user/core/services/auth_service.dart';
import 'package:go_ticket_user/core/services/customer_data_service.dart';
import 'package:go_ticket_user/core/services/hotel_service.dart';
import 'package:go_ticket_user/core/utils/currency_formatter.dart';
import 'package:go_ticket_user/core/widgets/user_avatar.dart';
import 'package:go_ticket_user/core/services/promo_service.dart';
import '../../../router/customer_router.dart';
import '../customer_dashboard_screen.dart';

/// Tab Beranda pelanggan: pencarian cepat, promo aktif, dan daftar hotel rekomendasi dari Supabase.
class BerandaTab extends StatefulWidget {
  const BerandaTab({super.key});

  @override
  State<BerandaTab> createState() => _BerandaTabState();
}

class _BerandaTabState extends State<BerandaTab> {
  final Set<String> _savedHotelIds = {};
  late Future<List<Map<String, dynamic>>> _promosFuture;
  late Future<List<HotelModel>> _featuredHotelsFuture;

  @override
  void initState() {
    super.initState();
    _promosFuture = PromoService.instance.getPromos();
    _featuredHotelsFuture = _fetchSortedFeaturedHotels();
    _loadSavedHotels();

    CustomerDashboardScreen.tabNotifier.addListener(_onTabChanged);
    CustomerDataService.savedHotelsCountNotifier.addListener(_loadSavedHotels);
  }

  Future<List<HotelModel>> _fetchSortedFeaturedHotels() async {
    final list = await HotelService.instance.getFeaturedHotels();
    final sorted = List<HotelModel>.from(list);
    sorted.sort((a, b) {
      final dtA = a.registeredAt ?? a.approvedAt;
      final dtB = b.registeredAt ?? b.approvedAt;
      if (dtA != null && dtB != null) return dtB.compareTo(dtA);
      return (int.tryParse(b.id) ?? 0).compareTo(int.tryParse(a.id) ?? 0);
    });
    return sorted;
  }

  void _onTabChanged() {
    if (!mounted) return;
    if (CustomerDashboardScreen.tabNotifier.value == 0) {
      _loadSavedHotels();
    }
  }

  @override
  void dispose() {
    CustomerDashboardScreen.tabNotifier.removeListener(_onTabChanged);
    CustomerDataService.savedHotelsCountNotifier.removeListener(_loadSavedHotels);
    super.dispose();
  }

  Future<void> _loadSavedHotels() async {
    final list = await CustomerDataService.instance.getSavedHotels();
    if (mounted) {
      setState(() {
        _savedHotelIds.clear();
        for (final h in list) {
          final id = h['id']?.toString() ?? h['name']?.toString() ?? '';
          if (id.isNotEmpty) _savedHotelIds.add(id);
        }
      });
    }
  }

  Future<void> _refreshData() async {
    setState(() {
      _promosFuture = PromoService.instance.getPromos();
      _featuredHotelsFuture = _fetchSortedFeaturedHotels();
    });
    await Future.wait([
      _promosFuture,
      _featuredHotelsFuture,
      _loadSavedHotels(),
    ]);
  }

  Future<void> _toggleSave(Map<String, dynamic> hotel) async {
    final id = hotel['id']?.toString() ?? hotel['name']?.toString() ?? '';
    final isSaved = await CustomerDataService.instance.toggleSavedHotel(hotel);
    if (mounted) {
      setState(() {
        if (isSaved) {
          _savedHotelIds.add(id);
        } else {
          _savedHotelIds.remove(id);
        }
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isSaved
              ? '${hotel['name']} disimpan ke favorit'
              : '${hotel['name']} dihapus dari favorit'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final firstName = (user != null && user.fullName.trim().isNotEmpty)
        ? user.fullName.trim().split(' ').first
        : (user?.email?.split('@').first ?? 'Traveler');

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: RefreshIndicator(
        color: const Color(0xFF00B4D8),
        onRefresh: _refreshData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(user, firstName),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPromoCard(),
                    const SizedBox(height: 24),
                    _buildRekomendasiSection(),
                    const SizedBox(height: 24),
                    _buildWhyGoTicket(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // HEADER
  // ---------------------------------------------------------------------------
  Widget _buildHeader(dynamic user, String firstName) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFE0F4FB),
            Color(0xFFEBF8FD),
            Color(0xFFF8FAFC),
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Bar: Logo & Avatar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Image.asset(
                      'assets/logo.png',
                      height: 28,
                      errorBuilder: (_, _, _) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00B4D8),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'GO',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'GoTicket',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                color: const Color(0xFF0F172A),
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  UserAvatar(
                    imageUrl: user?.avatarUrl,
                    name: user?.fullName ?? 'Tamu',
                    radius: 19,
                    onTap: () => CustomerDashboardScreen.tabNotifier.value = 3,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Greeting Title
              Text(
                'Halo, $firstName!',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Mau staycation ke mana hari ini?',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PROMO CARD (Dari Database / Supabase)
  // ---------------------------------------------------------------------------
  Widget _buildPromoCard() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _promosFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }
        final promos = snapshot.data ?? [];
        if (promos.isEmpty) {
          return const SizedBox.shrink();
        }

        final promo = promos.first;
        final code = promo['code']?.toString() ?? 'PROMO';
        final title = promo['title']?.toString() ?? 'Promo Spesial';
        final desc = promo['description']?.toString() ?? '';
        final discountPercent = promo['discountPercent']?.toString() ?? '10';

        return Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0077B6), Color(0xFF0096C7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0077B6).withValues(alpha: 0.3),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.auto_awesome,
                                  color: Colors.white, size: 12),
                              const SizedBox(width: 4),
                              Text(
                                'DISKON $discountPercent%',
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                        if (desc.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            desc,
                            style: GoogleFonts.inter(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.confirmation_number_outlined,
                        color: Colors.white, size: 28),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kode Promo:',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: Colors.white70,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          code,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Kode promo $code berhasil disalin!'),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0077B6),
                      elevation: 0,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                    ),
                    icon: const Icon(Icons.copy, size: 14),
                    label: Text(
                      'Salin Kode',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // HOTEL TERBARU (Maksimal 3 Hotel Kemunculan Terbaru)
  // ---------------------------------------------------------------------------
  Widget _buildRekomendasiSection() {
    return FutureBuilder<List<HotelModel>>(
      future: _featuredHotelsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final list = snapshot.data ?? [];
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }

        // Sudah diurutkan di _fetchSortedFeaturedHotels(); batasi 3 hotel terbaru
        final latestHotels = list.take(3).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Hotel Terbaru',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      CustomerDashboardScreen.tabNotifier.value = 1,
                  child: Text(
                    'Lihat Semua (${list.length})',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: const Color(0xFF0077B6),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Column(
              children: latestHotels.map((h) => _buildHotelCard(h)).toList(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHotelCard(HotelModel h) {
    final hotelMap = {
      'id': h.id,
      'name': h.name,
      'location': '${h.city} • ${h.address}',
      'city': h.city,
      'rating': h.rating.toStringAsFixed(1),
      'reviews': '${h.reviewCount}',
      'badge': 'Bintang ${h.starRating}',
      'price': CurrencyFormatter.toRupiah(h.pricePerNight),
      'pricePerNight': h.pricePerNight,
      'features': h.amenities,
      'imageUrl': h.thumbnailUrl ??
          (h.photoUrls.isNotEmpty ? h.photoUrls.first : ''),
    };

    final isFavorite = _savedHotelIds.contains(h.id) ||
        _savedHotelIds.contains(h.name);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hotel Image & Badges
          Stack(
            children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                child: h.displayImage.isEmpty
                    ? Container(
                        height: 190,
                        width: double.infinity,
                        color: const Color(0xFFE2E8F0),
                        child: const Icon(Icons.hotel, size: 48, color: Colors.grey),
                      )
                    : Image.network(
                        h.displayImage,
                        height: 190,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        cacheWidth: 800,
                        errorBuilder: (_, _, _) => Container(
                          height: 190,
                          color: const Color(0xFFE2E8F0),
                          child: const Icon(Icons.hotel, size: 48, color: Colors.grey),
                        ),
                      ),
              ),
              // Top-left ratings & star badges
              Positioned(
                top: 12,
                left: 12,
                right: 56,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star,
                              color: Color(0xFFF59E0B), size: 14),
                          const SizedBox(width: 3),
                          Text(
                            h.rating.toStringAsFixed(1),
                            style: GoogleFonts.inter(
                              color: const Color(0xFF0F172A),
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            ' (${h.reviewCount})',
                            style: GoogleFonts.inter(
                              color: const Color(0xFF64748B),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0077B6),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Bintang ${h.starRating}',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Favorite button
              Positioned(
                top: 12,
                right: 12,
                child: InkWell(
                  onTap: () => _toggleSave(hotelMap),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF475569),
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Hotel Info
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined,
                        color: Color(0xFF0077B6), size: 14),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        h.shortDescription ?? '${h.city} • ${h.address}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  h.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                // Amenities Row
                Row(
                  children: [
                    _buildAmenityChip(Icons.wifi, 'WiFi'),
                    const SizedBox(width: 8),
                    _buildAmenityChip(Icons.ac_unit, 'AC'),
                    const SizedBox(width: 8),
                    _buildAmenityChip(Icons.local_parking, 'Parkir'),
                  ],
                ),
                const SizedBox(height: 14),
                // Bottom row: Price & Pesan Cepat button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mulai dari',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF94A3B8),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: Text(
                                  CurrencyFormatter.toRupiah(h.pricePerNight),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xFF0077B6),
                                  ),
                                ),
                              ),
                              Text(
                                ' /mlm',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        final args = BookingArgs.fromHotel(hotelMap);
                        Navigator.pushNamed(
                          context,
                          CustomerRouter.hotelDetail,
                          arguments: args,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00B4D8),
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 10),
                        elevation: 0,
                      ),
                      child: Text(
                        'Pesan Cepat',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmenityChip(IconData icon, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 12, color: const Color(0xFF0077B6)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF334155),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // KENAPA MEMILIH GO TICKET?
  // ---------------------------------------------------------------------------
  Widget _buildWhyGoTicket() {
    final reasons = [
      {
        'icon': Icons.verified_user_outlined,
        'title': 'Harga Transparan',
        'desc': 'Tanpa biaya tersembunyi.',
      },
      {
        'icon': Icons.qr_code_scanner,
        'title': 'Check-in Instan QR',
        'desc': 'Cukup pindai e-tiket di resepsionis.',
      },
      {
        'icon': Icons.event_repeat_outlined,
        'title': 'Pembatalan Fleksibel',
        'desc': 'Proses pembatalan cepat & mudah.',
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kenapa Memilih Go Ticket?',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 12),
        ...reasons.map((r) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFF1F5F9)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC8F0FA),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      r['icon'] as IconData,
                      color: const Color(0xFF0077B6),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r['title'] as String,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          r['desc'] as String,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFF64748B),
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )),
      ],
    );
  }
}
