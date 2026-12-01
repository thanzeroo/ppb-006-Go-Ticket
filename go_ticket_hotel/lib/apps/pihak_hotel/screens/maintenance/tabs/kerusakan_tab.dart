import 'package:flutter/material.dart';
import 'package:go_ticket_hotel/core/widgets/app_pagination_bar.dart';
import '../widgets/lapor_kerusakan_sheet.dart';
import '../../../../../core/models/maintenance_ticket_model.dart';
import '../../../../../core/services/maintenance_service.dart';
import '../../../services/hotel_image_upload_service.dart';
import '../../../services/hotel_operations_store.dart';

/// Tab 3: Tiket Kerusakan & Hub Pemeliharaan Maintenance
/// 100% dinamis dari Supabase – tidak ada data mockup.
class KerusakanTab extends StatefulWidget {
  const KerusakanTab({super.key});

  @override
  State<KerusakanTab> createState() => _KerusakanTabState();
}

class _KerusakanTabState extends State<KerusakanTab> {
  int _ticketFilterIndex = 0; // 0: Semua, 1: Terbuka, 2: Proses, 3: Selesai

  List<MaintenanceTicketModel> _tickets = [];
  bool _isLoading = true;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _loadData();
    HotelOperationsStore.instance.addListener(_onStoreChanged);
  }

  void _onStoreChanged() {
    if (!mounted) return;
    final storeTickets = HotelOperationsStore.instance.damageTickets;
    if (storeTickets.length != _tickets.length) {
      _loadData();
    }
  }

  @override
  void dispose() {
    HotelOperationsStore.instance.removeListener(_onStoreChanged);
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final storeTickets = HotelOperationsStore.instance.damageTickets;
      final serverData = await MaintenanceService.instance.getTickets();
      final filteredServer =
          serverData.where((t) => t.category != TicketCategory.cleaning).toList();

      final List<MaintenanceTicketModel> combined = [...storeTickets];
      for (final s in filteredServer) {
        if (!combined.any((c) => c.id == s.id)) {
          combined.add(s);
        }
      }

      if (mounted) {
        setState(() {
          _tickets = combined;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _tickets = [...HotelOperationsStore.instance.damageTickets];
          _isLoading = false;
        });
      }
    }
  }

  void _showActionSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF00758F),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  List<MaintenanceTicketModel> get _filteredTickets {
    switch (_ticketFilterIndex) {
      case 1:
        return _tickets.where((t) => t.status == MaintenanceStatus.open).toList();
      case 2:
        return _tickets.where((t) => t.status == MaintenanceStatus.inProgress).toList();
      case 3:
        return _tickets.where((t) => t.status == MaintenanceStatus.resolved || t.status == MaintenanceStatus.closed).toList();
      default:
        return _tickets;
    }
  }

  int get _openCount => _tickets.where((t) => t.status == MaintenanceStatus.open).length;
  int get _inProgressCount => _tickets.where((t) => t.status == MaintenanceStatus.inProgress).length;
  int get _resolvedCount => _tickets.where((t) => t.status == MaintenanceStatus.resolved || t.status == MaintenanceStatus.closed).length;

  @override
  Widget build(BuildContext context) {
    return _buildKerusakanTab();
  }

  Widget _buildKerusakanTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF00C2FF)));
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 3 Ringkasan Kotak (Dinamis dari DB)
            Row(
              children: [
                Expanded(
                  child: _buildTicketSummaryBox(
                    icon: Icons.build_circle_outlined,
                    number: '$_openCount',
                    label: 'Tiket Terbuka',
                    badgeText: _openCount > 0 ? '$_openCount Aktif' : null,
                    badgeBg: const Color(0xFFFEE2E2),
                    badgeTextColor: const Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildTicketSummaryBox(
                    icon: Icons.hourglass_top_rounded,
                    number: '$_inProgressCount',
                    label: 'Proses',
                    hasDot: _inProgressCount > 0,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildTicketSummaryBox(
                    icon: Icons.verified_outlined,
                    number: '$_resolvedCount',
                    label: 'Selesai',
                    badgeText: 'Total',
                    badgeBg: const Color(0xFFBAF0FD),
                    badgeTextColor: const Color(0xFF00758F),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Filter Pills (Dinamis label)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildTicketFilterPill(title: 'Semua (${_tickets.length})', index: 0),
                  const SizedBox(width: 8),
                  _buildTicketFilterPill(title: 'Terbuka ($_openCount)', index: 1),
                  const SizedBox(width: 8),
                  _buildTicketFilterPill(title: 'Proses ($_inProgressCount)', index: 2),
                  const SizedBox(width: 8),
                  _buildTicketFilterPill(title: 'Selesai ($_resolvedCount)', index: 3),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // List tiket atau empty state
            if (_filteredTickets.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 36),
                alignment: Alignment.center,
                child: Column(
                  children: const [
                    Icon(Icons.build_circle_outlined, size: 48, color: Color(0xFF94A3B8)),
                    SizedBox(height: 10),
                    Text('Tidak ada tiket kerusakan.', style: TextStyle(fontSize: 14, color: Color(0xFF64748B))),
                    SizedBox(height: 4),
                    Text('Semua fasilitas berjalan normal.', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                  ],
                ),
              )
            else ...[
              Builder(
                builder: (ctx) {
                  final total = _filteredTickets.length;
                  final maxPage = (total / 10).ceil();
                  final safePage = _currentPage.clamp(1, maxPage > 0 ? maxPage : 1);
                  final pagedTickets = paginateList(_filteredTickets, safePage, pageSize: 10);

                  return Column(
                    children: [
                      for (final t in pagedTickets) _buildTicketCard(t),
                      AppPaginationBar(
                        currentPage: safePage,
                        totalItems: total,
                        pageSize: 10,
                        itemLabel: 'tiket kerusakan',
                        primaryColor: const Color(0xFF00758F),
                        onPageChanged: (newPage) => setState(() => _currentPage = newPage),
                      ),
                    ],
                  );
                },
              ),
            ],

            const SizedBox(height: 14),

            // Tombol Lapor Kerusakan Baru
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () => showLaporKerusakanModal(
                  context,
                  onTicketCreated: _loadData,
                ),
                icon: const Icon(Icons.add_circle_outline_rounded, color: Colors.white, size: 18),
                label: const Text('+ Lapor Kerusakan Baru', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00C2FF),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Card Tiket Kerusakan (Dinamis)
  // ---------------------------------------------------------------------------
  Widget _buildTicketCard(MaintenanceTicketModel t) {
    final isOpen = t.status == MaintenanceStatus.open;
    final isInProgress = t.status == MaintenanceStatus.inProgress;
    final isDone = !isOpen && !isInProgress;

    final priorityColor = t.priority == MaintenancePriority.critical || t.priority == MaintenancePriority.urgent
        ? const Color(0xFFDC2626)
        : t.priority == MaintenancePriority.high
            ? const Color(0xFFD97706)
            : const Color(0xFF6D28D9);
    final priorityBg = t.priority == MaintenancePriority.critical || t.priority == MaintenancePriority.urgent
        ? const Color(0xFFFEE2E2)
        : t.priority == MaintenancePriority.high
            ? const Color(0xFFFEF3C7)
            : const Color(0xFFEDE9FE);

    final statusBg = isDone
        ? const Color(0xFFEEF2FE)
        : isInProgress
            ? const Color(0xFFBAF0FD)
            : const Color(0xFFFEE2E2);
    final statusFg = isDone
        ? const Color(0xFF1E40AF)
        : isInProgress
            ? const Color(0xFF006D84)
            : const Color(0xFFDC2626);
    final statusLabel = isDone ? 'Resolved' : isInProgress ? 'In Progress' : 'Terbuka';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: ID & badge prioritas & status
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        t.roomNumber != null ? '#KMR-${t.roomNumber}' : '#TKT-${t.id}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF00758F)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: priorityBg, borderRadius: BorderRadius.circular(6)),
                      child: Text(t.priority.displayName, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: priorityColor)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isDone) const Icon(Icons.check, color: Color(0xFF1E40AF), size: 10),
                    if (isDone) const SizedBox(width: 3),
                    Text(statusLabel, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusFg)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Judul
          Text(
            t.title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 4),
          Text(
            t.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 10),

          // Info kamar & pelapor
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5FD),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (t.roomNumber != null)
                  Row(
                    children: [
                      const Icon(Icons.bed_outlined, size: 14, color: Color(0xFF0284C7)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Kamar #${t.roomNumber} • ${t.category}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                if (t.roomNumber != null) const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.person_outline, size: 14, color: Color(0xFF64748B)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Pelapor: ${t.reportedByName}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (t.assignedToName != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.engineering_outlined, size: 14, color: Color(0xFF00758F)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Dikerjakan: ${t.assignedToName}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF00758F), fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                // Time log submit otomatis saat dikirimkan
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded, size: 13, color: Color(0xFF0284C7)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Waktu Lapor: ${t.createdAt.day}/${t.createdAt.month}/${t.createdAt.year} • ${t.createdAt.hour.toString().padLeft(2, '0')}:${t.createdAt.minute.toString().padLeft(2, '0')} WIB',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF00758F), fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Tampilkan Bukti Foto Kerusakan jika ada
          if (t.damagePhotoUrls.isNotEmpty) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => _showImagePreviewDialog(context, t.damagePhotoUrls.first),
              child: Stack(
                children: [
                  HotelImageUploadService.instance.buildSafeImage(
                    t.damagePhotoUrls.first,
                    height: 140,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.zoom_in, color: Colors.white, size: 13),
                          SizedBox(width: 4),
                          Text(
                            'Lihat Bukti Foto',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Action buttons
          if (!isDone)
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: OutlinedButton.icon(
                      onPressed: () => _showActionSnackbar('Memperbarui status tiket #${t.id}...'),
                      icon: const Icon(Icons.sync_rounded, size: 16, color: Color(0xFF00758F)),
                      label: const Text('Update', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF00758F))),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFBAE6FD)),
                        backgroundColor: const Color(0xFFF1F5FD),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final newStatus = isOpen ? MaintenanceStatus.inProgress : MaintenanceStatus.resolved;
                        HotelOperationsStore.instance.updateDamageTicketStatus(t.id, newStatus);
                        try {
                          await MaintenanceService.instance.updateTicketStatus(t.id, newStatus);
                        } catch (_) {}
                        _loadData();
                      },
                      icon: const Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
                      label: Text(
                        isOpen ? 'Proses' : 'Selesaikan',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00667C),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                    ),
                  ),
                ),
              ],
            )
          else if (t.resolutionNotes != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5FD),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                t.resolutionNotes!,
                style: const TextStyle(fontSize: 10.5, color: Color(0xFF475569)),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Helper widgets
  // ---------------------------------------------------------------------------
  Widget _buildTicketSummaryBox({
    required IconData icon,
    required String number,
    required String label,
    String? badgeText,
    Color? badgeBg,
    Color? badgeTextColor,
    bool hasDot = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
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
              Icon(icon, size: 16, color: const Color(0xFF00758F)),
              if (badgeText != null) ...[
                const SizedBox(width: 4),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: badgeTextColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ] else if (hasDot) ...[
                Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFF94A3B8), shape: BoxShape.circle)),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(number, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
          const SizedBox(height: 1),
          Text(label, style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
        ],
      ),
    );
  }

  Widget _buildTicketFilterPill({required String title, required int index}) {
    final isSelected = _ticketFilterIndex == index;
    return InkWell(
      onTap: () => setState(() => _ticketFilterIndex = index),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFBAF0FD) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? const Color(0xFF9AE5FA) : const Color(0xFFE2E8F0)),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? const Color(0xFF006D84) : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  void _showImagePreviewDialog(BuildContext context, String photoPath) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: HotelImageUploadService.instance.buildSafeImage(
                photoPath,
                fit: BoxFit.contain,
              ),
            ),
            IconButton(
              icon: const CircleAvatar(
                backgroundColor: Colors.black54,
                radius: 16,
                child: Icon(Icons.close, color: Colors.white, size: 18),
              ),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }
}
