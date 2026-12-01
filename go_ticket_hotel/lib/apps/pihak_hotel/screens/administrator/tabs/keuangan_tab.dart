import 'package:flutter/material.dart';

import 'package:go_ticket_hotel/core/widgets/app_pagination_bar.dart';
import '../../../../../core/models/hotel_admin_model.dart';
import '../../../../../core/theme/hotel_admin_theme.dart';

/// Tab 4: Buku Kas & Keuangan Administrator (data dinamis dari BookingService).
class KeuanganTab extends StatefulWidget {
  final List<TransactionData> transactions;

  const KeuanganTab({super.key, required this.transactions});

  @override
  State<KeuanganTab> createState() => _KeuanganTabState();
}

class _KeuanganTabState extends State<KeuanganTab> {
  int _periodIndex = 0; // 0: Hari Ini, 1: Minggu Ini, 2: Bulan Ini, 3: Tahun, 4: Kustom
  int _selectedYear = DateTime.now().year;
  DateTimeRange? _customDateRange;
  int _currentPage = 1;
  final _periods = ['Hari Ini', 'Minggu Ini', 'Bulan Ini', 'Tahun', 'Kustom'];

  DateTime? _parseTxDate(TransactionData tx) {
    if (tx.date != null) return tx.date!.toLocal();
    final parts = tx.time.split('/');
    if (parts.length == 3) {
      final d = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final y = int.tryParse(parts[2]);
      if (d != null && m != null && y != null) {
        return DateTime(y, m, d);
      }
    }
    return null;
  }

  List<TransactionData> get _filteredTransactions {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return widget.transactions.where((tx) {
      final parsed = _parseTxDate(tx);
      if (parsed == null) return _periodIndex == 3 && _selectedYear == now.year;
      final day = DateTime(parsed.year, parsed.month, parsed.day);

      switch (_periodIndex) {
        case 0: // Hari Ini
          return day == today;
        case 1: // Minggu Ini (7 hari terakhir)
          final diff = today.difference(day).inDays;
          return diff >= 0 && diff <= 7;
        case 2: // Bulan Ini
          return day.year == now.year && day.month == now.month;
        case 3: // Tahun
          return day.year == _selectedYear;
        case 4: // Kustom
          if (_customDateRange == null) return true;
          final start = DateTime(_customDateRange!.start.year,
              _customDateRange!.start.month, _customDateRange!.start.day);
          final end = DateTime(_customDateRange!.end.year,
              _customDateRange!.end.month, _customDateRange!.end.day);
          return !day.isBefore(start) && !day.isAfter(end);
        default:
          return true;
      }
    }).toList();
  }

  Future<void> _pickYear() async {
    final currentYear = DateTime.now().year;
    final years = List.generate(5, (i) => currentYear - 2 + i);
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Pilih Tahun',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        children: years
            .map(
              (y) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, y),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('$y',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              y == _selectedYear ? FontWeight.w800 : FontWeight.w500,
                          color: y == _selectedYear
                              ? cDarkActive
                              : const Color(0xFF0F172A),
                        )),
                    if (y == _selectedYear)
                      const Icon(Icons.check, size: 18, color: cDarkActive),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
    if (chosen != null) {
      setState(() {
        _selectedYear = chosen;
        _periodIndex = 3;
        _currentPage = 1;
      });
    }
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _customDateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 6)),
            end: now,
          ),
    );
    if (picked != null) {
      setState(() {
        _customDateRange = picked;
        _periodIndex = 4;
        _currentPage = 1;
      });
    }
  }

  // ── Hitung total dari amount string '+Rp x.xxx.xxx' ─────────────────────
  double get _grossTotal {
    double total = 0;
    for (final tx in _filteredTransactions) {
      final raw = tx.amount
          .replaceAll(RegExp(r'[^0-9]'), '');
      total += double.tryParse(raw) ?? 0;
    }
    return total;
  }

  double get _netTotal => _grossTotal * 0.9; // 90% setelah komisi 10%
  double get _commission => _grossTotal * 0.1;

  String _fmt(double v) {
    if (v >= 1000000) {
      return 'Rp ${(v / 1000000).toStringAsFixed(1)} Jt';
    }
    if (v >= 1000) {
      return 'Rp ${(v / 1000).toStringAsFixed(0)} Rb';
    }
    return 'Rp ${v.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTransactions;
    final gross = _grossTotal;
    final net = _netTotal;
    final commission = _commission;
    final txCount = filtered.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Title
        const Text(
          'Buku Kas & Arus Pendapatan',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),

        // Period Filter
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(_periods.length, (i) {
              final sel = _periodIndex == i;
              String label = _periods[i];
              if (i == 3) {
                label = 'Tahun $_selectedYear';
              } else if (i == 4 && _customDateRange != null) {
                final s = _customDateRange!.start;
                final e = _customDateRange!.end;
                label = '${s.day}/${s.month} - ${e.day}/${e.month}';
              }
              return GestureDetector(
                onTap: () {
                  if (i == 3) {
                    _pickYear();
                  } else if (i == 4) {
                    _pickCustomRange();
                  } else {
                    setState(() {
                      _periodIndex = i;
                      _currentPage = 1;
                    });
                  }
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: sel ? cDarkActive : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: sel ? cDarkActive : adminCardBorder),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color:
                          sel ? Colors.white : const Color(0xFF475569),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),

        const SizedBox(height: 14),

        // ── Card 1: Saldo Kas Nett (dark gradient) ─────────────────────────
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [cDarkActive, cDarker],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: cDarkActive.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Saldo Kas Masuk Bersih',
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                          fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      txCount == 0 ? 'Kosong' : '$txCount Booking',
                      style: const TextStyle(
                          fontSize: 9,
                          color: Colors.white,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  net == 0 ? '–' : _fmt(net),
                  style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.5),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Gross Booking',
                            style: TextStyle(
                                fontSize: 9, color: Colors.white60)),
                        const SizedBox(height: 2),
                        Text(
                          gross == 0 ? '–' : _fmt(gross),
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Komisi Go Ticket (10%)',
                            style: TextStyle(
                                fontSize: 9, color: Colors.white60)),
                        const SizedBox(height: 2),
                        Text(
                          commission == 0 ? '–' : '- ${_fmt(commission)}',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // ── Daftar Transaksi ───────────────────────────────────────────────
        if (txCount == 0)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: adminCardBorder),
            ),
            child: const Column(
              children: [
                Icon(Icons.receipt_long_outlined,
                    size: 48, color: Color(0xFFCBD5E1)),
                SizedBox(height: 10),
                Text('Belum Ada Transaksi',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B))),
                SizedBox(height: 4),
                Text('Transaksi akan muncul setelah ada booking masuk',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 11, color: Color(0xFF94A3B8))),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: adminCardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Riwayat Transaksi',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 12),
                Builder(
                  builder: (ctx) {
                    final total = filtered.length;
                    final maxPage = (total / 10).ceil();
                    final safePage = _currentPage.clamp(1, maxPage > 0 ? maxPage : 1);
                    final pagedTx = paginateList(filtered, safePage, pageSize: 10);

                    return Column(
                      children: [
                        for (final tx in pagedTx) ...[
                          _buildTxRow(tx),
                          if (tx != pagedTx.last)
                            const Divider(height: 16),
                        ],
                        AppPaginationBar(
                          currentPage: safePage,
                          totalItems: total,
                          pageSize: 10,
                          itemLabel: 'transaksi',
                          primaryColor: cDarkActive,
                          onPageChanged: (newPage) => setState(() => _currentPage = newPage),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

        const SizedBox(height: 12),

        // Footer Banner
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shield_outlined,
                  size: 12, color: Color(0xFF64748B)),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Mode Audit Finansial (Read-Only)',
                  style: TextStyle(
                      fontSize: 9.5,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildTxRow(TransactionData tx) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
              color: cLight, borderRadius: BorderRadius.circular(8)),
          child: const Icon(Icons.receipt_outlined,
              size: 18, color: cDarkActive),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tx.name,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              Text('${tx.room} • ${tx.time}',
                  style: const TextStyle(
                      fontSize: 10, color: Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              Text(tx.code,
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: cDarkActive),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          tx.amount,
          style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Color(0xFF16A34A)),
        ),
      ],
    );
  }
}
