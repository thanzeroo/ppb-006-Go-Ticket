// ignore_for_file: use_build_context_synchronously
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../../core/config/supabase_config.dart';
import '../../../../../core/models/maintenance_ticket_model.dart';
import '../../../../../core/services/auth_service.dart';
import '../../../../../core/services/maintenance_service.dart';
import '../../../services/hotel_operations_store.dart';

/// Modal Bottom Sheet: Lapor Kerusakan Fasilitas Kamar Hotel
void showLaporKerusakanModal(BuildContext context, {VoidCallback? onTicketCreated}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return LaporKerusakanModalContent(onTicketCreated: onTicketCreated);
    },
  );
}

class LaporKerusakanModalContent extends StatefulWidget {
  final VoidCallback? onTicketCreated;

  const LaporKerusakanModalContent({super.key, this.onTicketCreated});

  @override
  State<LaporKerusakanModalContent> createState() =>
      _LaporKerusakanModalContentState();
}

class _LaporKerusakanModalContentState extends State<LaporKerusakanModalContent> {
  List<Map<String, dynamic>> _allRooms = [];
  List<int> _floors = [1, 2, 3];
  int _selectedFloor = 1;
  Map<String, dynamic>? _selectedRoom;
  bool _loadingRooms = true;

  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  String _selectedCategory = TicketCategory.ac;
  MaintenancePriority _priority = MaintenancePriority.medium;

  bool _isSubmitting = false;

  final List<String> _categories = [
    TicketCategory.ac,
    TicketCategory.electrical,
    TicketCategory.plumbing,
    TicketCategory.repair,
    'Furnitur & Pintu',
  ];

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    try {
      final hotelId = AuthService.instance.currentUser?.managedHotelId ?? '1';
      final svcKey = SupabaseConfig.supabaseServiceRoleKey.isNotEmpty
          ? SupabaseConfig.supabaseServiceRoleKey
          : SupabaseConfig.activeApiKey;
      final resp = await http.get(
        Uri.parse(
            '${SupabaseConfig.supabaseUrl}/rest/v1/${SupabaseConfig.tableKamar}?id_penginapan=eq.$hotelId&select=id_kamar,nomor_kamar,lantai,tipe_kamar(nama_tipe)&order=nomor_kamar.asc'),
        headers: {
          'apikey': svcKey,
          'Authorization': 'Bearer $svcKey',
        },
      );
      if (resp.statusCode == 200 && mounted) {
        final List<dynamic> decoded = jsonDecode(resp.body);
        final rooms = decoded.map((e) => Map<String, dynamic>.from(e)).toList();
        final floors = rooms
            .map((r) => int.tryParse((r['lantai'] ?? '1').toString()) ?? 1)
            .toSet()
            .toList()
          ..sort();
        setState(() {
          _allRooms = rooms;
          if (floors.isNotEmpty) {
            _floors = floors;
            _selectedFloor = floors.first;
          }
          final roomsOnFloor = _roomsForSelectedFloor;
          _selectedRoom = roomsOnFloor.isNotEmpty ? roomsOnFloor.first : null;
          _loadingRooms = false;
        });
        return;
      }
    } catch (e) {
      debugPrint('⚠️ [LaporKerusakan] loadRooms error: $e');
    }
    if (mounted) setState(() => _loadingRooms = false);
  }

  List<Map<String, dynamic>> get _roomsForSelectedFloor => _allRooms
      .where((r) =>
          (int.tryParse((r['lantai'] ?? '1').toString()) ?? 1) ==
          _selectedFloor)
      .toList();

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    final title = _titleController.text.trim();
    if (_selectedRoom == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih nomor kamar terlebih dahulu'),
          backgroundColor: Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Judul wajib diisi'),
          backgroundColor: Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final submitTime = DateTime.now();

    try {
      final user = AuthService.instance.currentUser;
      final hotelId = user?.managedHotelId ?? '1';
      final idKamar = _selectedRoom!['id_kamar'].toString();
      final roomNo = (_selectedRoom!['nomor_kamar'] ?? idKamar).toString();
      final roomStr = 'Kamar $roomNo (Lt. $_selectedFloor)';

      final ticket = MaintenanceTicketModel(
        id: 'TKT-${submitTime.millisecondsSinceEpoch}',
        hotelId: hotelId,
        roomId: idKamar,
        roomNumber: roomStr,
        title: title,
        description: _descController.text.trim(),
        priority: _priority,
        status: MaintenanceStatus.open,
        category: _selectedCategory,
        reportedById: (user != null && user.id.isNotEmpty) ? user.id : 'MT-2025-001',
        reportedByName: user?.fullName ?? 'Petugas Maintenance',
        damagePhotoUrls: const [],
        createdAt: submitTime,
      );

      HotelOperationsStore.instance.addDamageTicket(ticket);

      try {
        await MaintenanceService.instance.createTicket(ticket);
      } catch (_) {}

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Laporan kerusakan $roomStr berhasil dikirim'),
          backgroundColor: const Color(0xFF00758F),
          behavior: SnackBarBehavior.floating,
        ),
      );

      widget.onTicketCreated?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuat tiket: $e'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final roomsOnFloor = _roomsForSelectedFloor;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F4FB),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.build_circle_rounded,
                          color: Color(0xFF00758F), size: 22),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Lapor Kerusakan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_loadingRooms)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                          child: CircularProgressIndicator(
                              color: Color(0xFF00758F))),
                    )
                  else ...[
                    DropdownButtonFormField<int>(
                      initialValue: _selectedFloor,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Lantai *',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFD),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                      items: _floors
                          .map((fl) => DropdownMenuItem(
                                value: fl,
                                child: Text('Lantai $fl',
                                    style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedFloor = val;
                            final next = _roomsForSelectedFloor;
                            _selectedRoom = next.isNotEmpty ? next.first : null;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedRoom?['id_kamar']?.toString(),
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Nomor Kamar *',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFD),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                      items: roomsOnFloor.map((r) {
                        final id = r['id_kamar']?.toString() ?? '';
                        final no = (r['nomor_kamar'] ?? id).toString();
                        final tipe = r['tipe_kamar'] is Map
                            ? (r['tipe_kamar']['nama_tipe'] ?? '').toString()
                            : '';
                        return DropdownMenuItem(
                          value: id,
                          child: Text(
                            tipe.isNotEmpty
                                ? 'Kamar $no ($tipe)'
                                : 'Kamar $no',
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedRoom = roomsOnFloor.firstWhere(
                              (r) => r['id_kamar']?.toString() == val,
                              orElse: () => roomsOnFloor.first,
                            );
                          });
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 14),

                  const Text(
                    'Kategori *',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCategory,
                    isExpanded: true,
                    items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (val) => setState(() => _selectedCategory = val ?? _selectedCategory),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFF8FAFD),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Judul *',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _titleController,
                    decoration: InputDecoration(
                      hintText: 'Judul',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFD),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Deskripsi',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _descController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Deskripsi',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFD),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'Prioritas',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildPriorityChip('Rendah', MaintenancePriority.low, const Color(0xFF10B981)),
                      const SizedBox(width: 8),
                      _buildPriorityChip('Sedang', MaintenancePriority.medium, const Color(0xFFF59E0B)),
                      const SizedBox(width: 8),
                      _buildPriorityChip('Darurat', MaintenancePriority.urgent, const Color(0xFFEF4444)),
                    ],
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submitReport,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00758F),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        _isSubmitting ? 'Mengirim...' : 'Kirim Laporan',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriorityChip(String label, MaintenancePriority p, Color color) {
    final isSel = _priority == p;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _priority = p),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSel ? color.withValues(alpha: 0.15) : const Color(0xFFF8FAFD),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSel ? color : const Color(0xFFE2E8F0), width: isSel ? 1.5 : 1),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
              color: isSel ? color : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}
