import 'package:flutter/material.dart';
import 'package:go_ticket_hotel/core/widgets/terms_and_policy_screen.dart';
import '../../../../../core/models/maintenance_ticket_model.dart';
import '../../../../../core/services/auth_service.dart';
import '../../../../../core/services/maintenance_service.dart';

/// Tab 1: Dashboard Operasional Maintenance & Housekeeping
/// 100% dinamis dari Supabase – tanpa data mockup.
class MaintenanceOverviewTab extends StatefulWidget {
  final ValueChanged<int>? onNavigateTab;

  const MaintenanceOverviewTab({super.key, this.onNavigateTab});

  @override
  State<MaintenanceOverviewTab> createState() => _MaintenanceOverviewTabState();
}

class _MaintenanceOverviewTabState extends State<MaintenanceOverviewTab> {
  List<MaintenanceTicketModel> _tickets = [];
  bool _isLoading = true;

  // 0: Hari Ini, 1: Minggu Ini, 2: Bulan Ini, 3: Tahun Ini, 4: Custom
  int _timeFilterIndex = 0;
  DateTimeRange? _customRange;

  final List<String> _timeLabels = const [
    'Hari Ini',
    'Minggu Ini',
    'Bulan Ini',
    'Tahun Ini',
    'Custom',
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final tickets = await MaintenanceService.instance.getTickets(
        hotelId: AuthService.instance.currentUser?.managedHotelId,
      );
      if (mounted) {
        setState(() {
          _tickets = tickets;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          ),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF00758F),
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _timeFilterIndex = 4;
      });
    }
  }

  List<MaintenanceTicketModel> get _filteredTickets {
    final now = DateTime.now();
    return _tickets.where((t) {
      final dt = t.createdAt;
      switch (_timeFilterIndex) {
        case 0: // Hari Ini
          return dt.year == now.year &&
              dt.month == now.month &&
              dt.day == now.day;
        case 1: // Minggu Ini
          final startOfWeek =
              DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
          return !dt.isBefore(startOfWeek);
        case 2: // Bulan Ini
          return dt.year == now.year && dt.month == now.month;
        case 3: // Tahun Ini
          return dt.year == now.year;
        case 4: // Custom
          if (_customRange == null) return true;
          final start = DateTime(_customRange!.start.year,
              _customRange!.start.month, _customRange!.start.day);
          final end = DateTime(_customRange!.end.year, _customRange!.end.month,
              _customRange!.end.day, 23, 59, 59);
          return !dt.isBefore(start) && !dt.isAfter(end);
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFF00C2FF)));
    }

    final filtered = _filteredTickets;
    final openTickets =
        filtered.where((t) => t.status == MaintenanceStatus.open).toList();
    final inProgressTickets = filtered
        .where((t) => t.status == MaintenanceStatus.inProgress)
        .toList();
    final resolvedTickets = filtered
        .where((t) =>
            t.status == MaintenanceStatus.resolved ||
            t.status == MaintenanceStatus.closed)
        .toList();

    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filter Waktu (Hari Ini, Minggu Ini, Bulan Ini, Tahun Ini, Custom)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(_timeLabels.length, (i) {
                  final sel = _timeFilterIndex == i;
                  String label = _timeLabels[i];
                  if (i == 4 && _customRange != null && sel) {
                    label =
                        '${_customRange!.start.day}/${_customRange!.start.month} - ${_customRange!.end.day}/${_customRange!.end.month}';
                  }
                  return GestureDetector(
                    onTap: () {
                      if (i == 4) {
                        _pickCustomRange();
                      } else {
                        setState(() => _timeFilterIndex = i);
                      }
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFF00758F) : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: sel
                              ? const Color(0xFF00758F)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (i == 4) ...[
                            Icon(Icons.date_range_rounded,
                                size: 13,
                                color: sel
                                    ? Colors.white
                                    : const Color(0xFF64748B)),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight:
                                  sel ? FontWeight.w800 : FontWeight.w600,
                              color: sel
                                  ? Colors.white
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 16),

            // Header Metrik Operasional
            const Text(
              'Ringkasan Tugas & Pemeliharaan',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 12),

            // 2x2 Grid Metrik
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    icon: Icons.fact_check_outlined,
                    iconColor: const Color(0xFFDC2626),
                    iconBg: const Color(0xFFFEE2E2),
                    hasDot: openTickets.isNotEmpty,
                    number: '${openTickets.length}',
                    unit: 'Tugas',
                    title: 'Perlu Pengecekan',
                    subtitle: '${openTickets.length} perlu dicek',
                    subtitleColor: openTickets.isEmpty
                        ? const Color(0xFF64748B)
                        : const Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    icon: Icons.hourglass_top_rounded,
                    iconColor: const Color(0xFFD97706),
                    iconBg: const Color(0xFFFEF3C7),
                    badgeText: inProgressTickets.isNotEmpty ? 'Proses' : null,
                    badgeBg: const Color(0xFFFEF3C7),
                    badgeTextColor: const Color(0xFFB45309),
                    number: '${inProgressTickets.length}',
                    unit: 'Tugas',
                    title: 'Sedang Dikerjakan',
                    subtitle: '${inProgressTickets.length} dalam proses',
                    subtitleColor: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    icon: Icons.verified_outlined,
                    iconColor: const Color(0xFF059669),
                    iconBg: const Color(0xFFD1FAE5),
                    badgeText: resolvedTickets.isNotEmpty ? 'Selesai' : null,
                    badgeBg: const Color(0xFFD1FAE5),
                    badgeTextColor: const Color(0xFF059669),
                    number: '${resolvedTickets.length}',
                    unit: 'Tugas',
                    title: 'Tugas Selesai',
                    subtitle: '${resolvedTickets.length} diselesaikan',
                    subtitleColor: const Color(0xFF059669),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    icon: Icons.assessment_outlined,
                    iconColor: const Color(0xFF0284C7),
                    iconBg: const Color(0xFFE0F2FE),
                    number: '${filtered.length}',
                    unit: 'Total',
                    title: 'Total Tugas',
                    subtitle: '${filtered.length} tercatat',
                    subtitleColor: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),


            // Tautan Syarat & Ketentuan
            Center(
              child: GestureDetector(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const TermsAndPolicyScreen()),
                  );
                },
                child: const Text(
                  'Syarat & Ketentuan (Terms & Policies)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0284C7),
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    bool hasDot = false,
    String? badgeText,
    Color? badgeBg,
    Color? badgeTextColor,
    required String number,
    required String unit,
    required String title,
    required String subtitle,
    required Color subtitleColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                    color: iconBg, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              if (hasDot)
                Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                        color: iconColor, shape: BoxShape.circle))
              else if (badgeText != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: badgeBg, borderRadius: BorderRadius.circular(8)),
                  child: Text(badgeText,
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: badgeTextColor)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(number,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0F172A))),
              const SizedBox(width: 4),
              Flexible(
                child: Text(unit,
                    style:
                        const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(title,
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A))),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: subtitleColor)),
        ],
      ),
    );
  }
}
