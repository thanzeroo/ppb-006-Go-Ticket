// =============================================================================
// FILE: lib/core/services/review_service.dart
// RESPONSIBILITY: CRUD reviews/ulasan dari tabel `ulasan` di Supabase.
// =============================================================================

import '../config/supabase_config.dart';
import '../models/review_model.dart';
import 'supabase_service.dart';

/// Service singleton pengelola ulasan dan rating bintang hotel pada tabel `ulasan` Supabase.
class ReviewService {
  ReviewService._();
  static final ReviewService instance = ReviewService._();

  /// Ambil semua review untuk hotel [hotelId] dari tabel [ulasan] Supabase
  Future<List<ReviewModel>> getReviewsByHotel(String hotelId) async {
    try {
      final client = SupabaseService.instance.client;
      if (client == null) return [];

      final hId = int.tryParse(hotelId);
      dynamic query = client
          .from(SupabaseConfig.tableUlasan)
          .select('*, users(nama_lengkap)');
      if (hId != null) {
        query = query.eq('id_penginapan', hId);
      }
      final res = await query.order('id_ulasan', ascending: false);
      if (res != null) {
        return (res as List<dynamic>)
            .map((e) => ReviewModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Hitung rata-rata rating keseluruhan untuk [hotelId] (mulai dari 0.0).
  Future<double> getAverageRating(String hotelId) async {
    try {
      final reviews = await getReviewsByHotel(hotelId);
      if (reviews.isEmpty) return 0.0;
      final sum =
          reviews.fold<double>(0, (acc, r) => acc + r.overallRating);
      return sum / reviews.length;
    } catch (_) {
      return 0.0;
    }
  }

  /// Mengambil ringkasan rating & jumlah ulasan seluruh hotel dari tabel `ulasan`.
  Future<Map<String, ({double average, int count})>> getHotelRatingsMap() async {
    try {
      final client = SupabaseService.instance.client;
      if (client == null) return const {};
      final res = await client
          .from(SupabaseConfig.tableUlasan)
          .select('id_penginapan, rating_bintang');
      final totals = <String, ({double sum, int count})>{};
      for (final row in (res as List<dynamic>)) {
        final m = Map<String, dynamic>.from(row);
        final hId = m['id_penginapan']?.toString() ?? '';
        final score = (m['rating_bintang'] as num?)?.toDouble() ?? 0.0;
        if (hId.isEmpty || score <= 0) continue;
        final prev = totals[hId];
        totals[hId] = prev == null
            ? (sum: score, count: 1)
            : (sum: prev.sum + score, count: prev.count + 1);
      }
      return totals.map(
        (k, v) => MapEntry(k, (average: v.sum / v.count, count: v.count)),
      );
    } catch (_) {
      return const {};
    }
  }

  /// Simpan review baru ke DB [ulasan].
  Future<void> addReview(ReviewModel review) async {
    final client = SupabaseService.instance.client;
    if (client == null) return;
    await client
        .from(SupabaseConfig.tableUlasan)
        .insert(review.toSupabaseRow());
  }
}

