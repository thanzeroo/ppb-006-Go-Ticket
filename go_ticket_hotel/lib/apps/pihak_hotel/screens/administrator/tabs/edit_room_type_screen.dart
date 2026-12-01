import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../../core/config/supabase_config.dart';
import '../../../../../../core/services/supabase_service.dart';
import '../../../services/hotel_image_upload_service.dart';
import 'add_room_type_screen.dart';

/// Halaman penyuntingan spesifikasi, kuota unit, tarif, dan foto tipe kamar yang sudah ada.
class EditRoomTypeScreen extends StatefulWidget {
  final String? roomId;
  final String roomName;
  final String category;
  final String? initialImageUrl;

  const EditRoomTypeScreen({
    super.key,
    this.roomId,
    this.roomName = 'Standar Twin Suite',
    this.category = 'Suite Mewah (Luxury Suite)',
    this.initialImageUrl,
  });

  @override
  State<EditRoomTypeScreen> createState() => _EditRoomTypeScreenState();
}

class _EditRoomTypeScreenState extends State<EditRoomTypeScreen> {
  static const Color _teal = Color(0xFF005E73);
  static const Color _bg = Color(0xFFF6F8FB);
  static const Color _cardBorder = Color(0xFFE5E9F0);

  int _cancellationPolicy = 0; // 0: Fleksibel H-2, 1: Non-Refundable
  bool _isSaving = false;

  String? _resolvedRoomId;
  int? _resolvedHotelId;

  late TextEditingController _nameController;
  late TextEditingController _weekdayPriceController;
  late TextEditingController _weekendPriceController;
  late TextEditingController _depositController;
  late TextEditingController _areaController;
  late TextEditingController _bedTypeController;
  late TextEditingController _bathroomController;
  int _adultCapacity = 2;
  int _childCapacity = 1;
  String _selectedCategory = 'Suite Mewah (Luxury Suite)';

  final ImagePicker _picker = ImagePicker();
  final List<RoomPhotoItem> _galleryPhotos = [];

  final List<String> _categories = [
    'Suite Room',
    'Suite Mewah (Luxury Suite)',
    'Deluxe Series',
    'Deluxe Room (Executive)',
    'Standard Twin Room',
    'Villa Signature',
    'Presidential Villa',
  ];

  final List<String> _facilities = [
    'Bathtub Ocean View',
    'Balkon Pribadi',
    'Smart TV 55" Netflix',
    'Mesin Kopi Espresso',
    'Walk-in Wardrobe',
    'Safe Deposit Box',
    'Minibar Gratis Harian',
    'WiFi 100 Mbps',
  ];
  late Set<String> _selectedFacilities;

  List<Map<String, dynamic>> _physicalRooms = [];

  @override
  void initState() {
    super.initState();
    _resolvedRoomId = widget.roomId;
    _nameController = TextEditingController(text: widget.roomName);
    _weekdayPriceController = TextEditingController(text: 'Rp 1.450.000');
    _weekendPriceController = TextEditingController(text: 'Rp 1.750.000');
    _depositController = TextEditingController(text: 'Rp 300.000');
    _areaController = TextEditingController(text: '24');
    _bedTypeController = TextEditingController(text: '1 King Bed');
    _bathroomController = TextEditingController(text: '1 Bathtub');

    if (!_categories.contains(widget.category)) {
      _categories.insert(0, widget.category);
    }
    _selectedCategory = widget.category;
    _selectedFacilities = Set.from(_facilities);

    // Initial single photo (minimal & maksimal 1 foto kamar)
    if (widget.initialImageUrl != null && widget.initialImageUrl!.isNotEmpty) {
      _galleryPhotos.add(RoomPhotoItem(url: widget.initialImageUrl!, label: 'Foto Kamar'));
    }

    _fetchRoomDataFromSupabase();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _weekdayPriceController.dispose();
    _weekendPriceController.dispose();
    _depositController.dispose();
    _areaController.dispose();
    _bedTypeController.dispose();
    _bathroomController.dispose();
    super.dispose();
  }

  Future<void> _fetchRoomDataFromSupabase() async {
    final sb = SupabaseService.instance;
    if (!sb.isReady) return;
    try {
      Map<String, dynamic>? data;
      if (widget.roomId != null && widget.roomId!.isNotEmpty) {
        final res = await sb
            .table(SupabaseConfig.tableTipeKamar)
            ?.select('*, kamar(*)')
            .eq('id_tipe_kamar', widget.roomId!)
            .maybeSingle();
        if (res != null) data = Map<String, dynamic>.from(res);
      } else {
        final res = await sb
            .table(SupabaseConfig.tableTipeKamar)
            ?.select('*, kamar(*)')
            .eq('nama_tipe', widget.roomName)
            .maybeSingle();
        if (res != null) data = Map<String, dynamic>.from(res);
      }

      if (data != null && mounted) {
        setState(() {
          _resolvedRoomId = data!['id_tipe_kamar']?.toString() ?? _resolvedRoomId;
          _resolvedHotelId = (data['id_penginapan'] as num?)?.toInt();

          if (data['nama_tipe'] != null) {
            _nameController.text = data['nama_tipe'].toString();
          }
          if (data['luas_m2'] != null) {
            _areaController.text = (data['luas_m2'] as num).toInt().toString();
          }
          if (data['tipe_bed'] != null && data['tipe_bed'].toString().isNotEmpty) {
            _bedTypeController.text = data['tipe_bed'].toString();
          }
          if (data['kapasitas_tamu'] != null) {
            final cap = (data['kapasitas_tamu'] as num).toInt();
            _adultCapacity = cap > 0 ? cap : 2;
          }
          if (data['harga_dasar'] != null) {
            final hg = (data['harga_dasar'] as num).toInt();
            _weekdayPriceController.text = 'Rp ${_formatRupiah(hg)}';
          }
          if (data['harga_weekend'] != null) {
            final hg = (data['harga_weekend'] as num).toInt();
            _weekendPriceController.text = 'Rp ${_formatRupiah(hg)}';
          }

          final rawFas = data['fasilitas_kamar']?.toString() ?? '';
          if (rawFas.trim().isNotEmpty) {
            final parsedFas = rawFas
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList();
            if (parsedFas.isNotEmpty) {
              for (final f in parsedFas) {
                if (!_facilities.contains(f)) _facilities.add(f);
              }
              _selectedFacilities = parsedFas.toSet();
            }
          }

          final rawKamar = data['kamar'];
          if (rawKamar is List) {
            _physicalRooms = rawKamar
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
              ..sort((a, b) => (a['nomor_kamar']?.toString() ?? '')
                  .compareTo(b['nomor_kamar']?.toString() ?? ''));
          }

          final mainImg = data['main_image_url'] ?? data['image'];
          if (mainImg != null && mainImg.toString().isNotEmpty) {
            _galleryPhotos
              ..clear()
              ..add(RoomPhotoItem(url: mainImg.toString(), label: 'Foto Kamar'));
          } else {
            final dynamic extraImgs = data['image_urls'] ?? data['photo_urls'];
            if (extraImgs is List && extraImgs.isNotEmpty) {
              final firstUrl = extraImgs.first.toString();
              if (firstUrl.isNotEmpty) {
                _galleryPhotos
                  ..clear()
                  ..add(RoomPhotoItem(url: firstUrl, label: 'Foto Kamar'));
              }
            }
          }
        });
      }
    } catch (e) {
      debugPrint('ℹ️ [EditRoomTypeScreen] Info fetch room data: $e');
    }
  }

  String _formatRupiah(int val) {
    final s = val.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = s.length - 1; i >= 0; i--) {
      buffer.write(s[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write('.');
      }
    }
    return buffer.toString().split('').reversed.join('');
  }

  /// Buka kamera atau galeri untuk tambah foto kamar resolusi tinggi
  Future<void> _pickGalleryImage(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (file != null) {
        setState(() {
          _galleryPhotos
            ..clear()
            ..add(
              RoomPhotoItem(
                file: File(file.path),
                label: 'Foto Kamar',
              ),
            );
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Foto kamar berhasil diperbarui!'),
              backgroundColor: Color(0xFF007A87),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto: $e'), backgroundColor: const Color(0xFFEF4444)),
        );
      }
    }
  }

  void _showAddPhotoUrlDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah URL Foto Kamar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'https://images.unsplash.com/...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () {
              final url = controller.text.trim();
              if (url.isNotEmpty) {
                setState(() {
                  _galleryPhotos
                    ..clear()
                    ..add(
                      RoomPhotoItem(
                        url: url,
                        label: 'Foto Kamar',
                      ),
                    );
                });
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF007A87)),
            child: const Text('Simpan', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _removePhoto(int index) {
    if (index < 0 || index >= _galleryPhotos.length) return;
    setState(() {
      _galleryPhotos.removeAt(index);
    });
  }

  Future<void> _addPhysicalRoomDialog() async {
    final numController = TextEditingController();
    final floorController = TextEditingController(text: '2');
    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Kamar Fisik',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: numController,
              decoration: const InputDecoration(
                labelText: 'Nomor Kamar (misal: 205)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: floorController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Lantai (misal: 2)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            child: const Text('Tambah', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (added != true) return;
    final roomNum = numController.text.trim();
    final floor = floorController.text.trim().isEmpty ? '1' : floorController.text.trim();
    if (roomNum.isEmpty) return;

    final typeId = _resolvedRoomId ?? widget.roomId ?? '';
    final idKamar = '${typeId.isNotEmpty ? typeId : "room"}_${DateTime.now().millisecondsSinceEpoch}_$roomNum';
    final newRow = {
      'id_kamar': idKamar,
      'id_tipe_kamar': typeId,
      'id_penginapan': _resolvedHotelId ?? 1,
      'nomor_kamar': roomNum,
      'lantai': floor,
      'status_kamar': 'Tersedia',
    };

    try {
      final sb = SupabaseService.instance;
      if (sb.isReady && typeId.isNotEmpty) {
        await sb.table(SupabaseConfig.tableKamar)?.insert(newRow);
        await sb
            .table(SupabaseConfig.tableTipeKamar)
            ?.update({'total_unit': _physicalRooms.length + 1}).eq(
                'id_tipe_kamar', typeId);
      }
      if (!mounted) return;
      setState(() {
        _physicalRooms.add(newRow);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menambah kamar: $e'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  Future<void> _deletePhysicalRoom(Map<String, dynamic> room) async {
    final idKamar = room['id_kamar']?.toString() ?? '';
    final typeId = _resolvedRoomId ?? widget.roomId ?? '';
    try {
      final sb = SupabaseService.instance;
      if (sb.isReady && idKamar.isNotEmpty) {
        await sb.table(SupabaseConfig.tableKamar)?.delete().eq('id_kamar', idKamar);
        if (typeId.isNotEmpty) {
          final nextCount = (_physicalRooms.length - 1).clamp(0, 9999);
          await sb
              .table(SupabaseConfig.tableTipeKamar)
              ?.update({'total_unit': nextCount}).eq('id_tipe_kamar', typeId);
        }
      }
      if (!mounted) return;
      setState(() {
        _physicalRooms.removeWhere((r) => r['id_kamar'] == room['id_kamar']);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus kamar: $e'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  Future<void> _submitUpdateRoom() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama tipe kamar wajib diisi'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    if (_galleryPhotos.length != 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wajib menambahkan tepat 1 foto kamar'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final rawWeekday =
          _weekdayPriceController.text.replaceAll(RegExp(r'[^0-9]'), '');
      final rawWeekend =
          _weekendPriceController.text.replaceAll(RegExp(r'[^0-9]'), '');
      final weekdayPrice = double.tryParse(rawWeekday) ?? 500000.0;
      final weekendPrice =
          double.tryParse(rawWeekend) ?? (weekdayPrice * 1.15);
      final areaM2 = double.tryParse(
              _areaController.text.replaceAll(RegExp(r'[^0-9.]'), '')) ??
          24.0;
      final bedType = _bedTypeController.text.trim().isEmpty
          ? '1 King Bed'
          : _bedTypeController.text.trim();

      // Upload local photo files to Supabase Storage if any
      for (int i = 0; i < _galleryPhotos.length; i++) {
        final item = _galleryPhotos[i];
        if (item.file != null && (item.url == null || item.url!.isEmpty)) {
          final uploadedUrl = await HotelImageUploadService.instance.uploadFile(
            item.file!,
            prefix: 'room_type_${_resolvedRoomId ?? widget.roomId ?? "room"}',
          );
          if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
            _galleryPhotos[i] = RoomPhotoItem(
              url: uploadedUrl,
              file: item.file,
              label: item.label,
            );
          }
        }
      }

      final coverUrl = _galleryPhotos.isNotEmpty ? _galleryPhotos.first.displayPath : null;
      final allUrls = _galleryPhotos.map((p) => p.displayPath).where((u) => u.isNotEmpty).toList();

      final sb = SupabaseService.instance;
      if (sb.isReady) {
        final Map<String, dynamic> updateData = {
          'nama_tipe': name,
          'harga_dasar': weekdayPrice,
          'harga_weekend': weekendPrice,
          'luas_m2': areaM2,
          'tipe_bed': bedType,
          'kapasitas_tamu': _adultCapacity,
          'total_unit': _physicalRooms.isNotEmpty ? _physicalRooms.length : 1,
          'fasilitas_kamar': _selectedFacilities.join(', '),
        };
        if (coverUrl != null && coverUrl.isNotEmpty) {
          updateData['main_image_url'] = coverUrl;
          updateData['image'] = coverUrl;
        }
        if (allUrls.isNotEmpty) {
          updateData['image_urls'] = allUrls;
        }

        final targetId = _resolvedRoomId ?? widget.roomId;
        if (targetId != null && targetId.isNotEmpty) {
          await sb.table(SupabaseConfig.tableTipeKamar)?.update(updateData).eq('id_tipe_kamar', targetId);
        } else {
          await sb.table(SupabaseConfig.tableTipeKamar)?.update(updateData).eq('nama_tipe', widget.roomName);
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Perubahan tipe kamar & foto berhasil disimpan ke database!'),
          backgroundColor: Color(0xFF007A87),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan perubahan: $e'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Image.asset(
              'assets/logo.png',
              height: 24,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const SizedBox(),
            ),
            const SizedBox(width: 8),
            const Text(
              'Edit Tipe Kamar',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert, color: Color(0xFF475569)),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Menu opsi lainnya')),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Banner
            _buildUpdateBanner(),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  // Section 1: Informasi Dasar & Spesifikasi Fisik
                  _buildBasicInfoSection(),

                  const SizedBox(height: 16),
                  // Section 2: Alokasi Kuota & Inventaris
                  _buildQuotaInventorySection(),

                  const SizedBox(height: 16),
                  // Section 3: Tarif & Dynamic Pricing
                  _buildPricingSection(),

                  const SizedBox(height: 16),
                  // Section 4: Fasilitas Kamar Unggulan
                  _buildFacilitiesSection(),

                  const SizedBox(height: 16),
                  // Section 5: Galeri Foto Resolusi Tinggi
                  _buildPhotoGallerySection(),

                  const SizedBox(height: 16),
                  // Section 6: Kebijakan Pembatalan & Deposit
                  _buildCancellationPolicySection(),

                  const SizedBox(height: 24),
                  // Bottom Actions
                  _buildBottomActions(),

                  const SizedBox(height: 12),
                  // Archive / Deactivate link
                  Center(
                    child: TextButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Tipe kamar berhasil diarsipkan'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      },
                      child: const Text(
                        'Arsipkan atau Nonaktifkan Tipe Kamar ini',
                        style: TextStyle(
                          color: Color(0xFFDC2626),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpdateBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: const Color(0xFFE0F7FA).withValues(alpha: 0.6),
      child: Row(
        children: [
          const Icon(Icons.sync, size: 16, color: Color(0xFF007A87)),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: const TextSpan(
                style: TextStyle(fontSize: 11, color: Color(0xFF334155)),
                children: [
                  TextSpan(text: 'Terakhir diperbarui: Kemarin 14:15 WIB • '),
                  TextSpan(
                    text: 'Riwayat Penyuntingan',
                    style: TextStyle(
                      color: Color(0xFF007A87),
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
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

  Widget _buildBasicInfoSection() {
    return _buildSectionContainer(
      icon: Icons.hotel,
      title: 'Informasi Dasar & Spesifikasi Fisik',
      subtitle: 'Detail identitas & kapasitas unit kamar',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Nama Tipe Kamar
          Row(
            children: const [
              Text(
                'Nama Tipe Kamar',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
              ),
              Text(' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _nameController,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Nama yang akan ditampilkan di aplikasi tamu Go Ticket',
            style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
          ),

          const SizedBox(height: 14),
          // Kategori Kamar
          Row(
            children: const [
              Text(
                'Kategori Kamar',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
              ),
              Text(' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _categories.contains(_selectedCategory)
                    ? _selectedCategory
                    : _categories.first,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF64748B)),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCategory = val);
                },
              ),
            ),
          ),

          const SizedBox(height: 14),
          // 3 Column editable specs boxes
          Row(
            children: [
              Expanded(
                child: _buildEditableSpecBox(
                  icon: Icons.square_foot,
                  title: 'Luas Kamar (m²)',
                  controller: _areaController,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEditableSpecBox(
                  icon: Icons.bed,
                  title: 'Tipe Ranjang',
                  controller: _bedTypeController,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEditableSpecBox(
                  icon: Icons.bathtub,
                  title: 'Kamar Mandi',
                  controller: _bathroomController,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),
          // Kapasitas Tamu Maksimal (Editable)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kapasitas Tamu',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                    ),
                    Text(
                      'Batas tamu per kamar',
                      style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _buildCapacityStepper(
                    icon: Icons.person,
                    label: 'Dewasa',
                    value: _adultCapacity,
                    onDecrement: _adultCapacity > 1
                        ? () => setState(() => _adultCapacity--)
                        : null,
                    onIncrement: () => setState(() => _adultCapacity++),
                  ),
                  _buildCapacityStepper(
                    icon: Icons.child_care,
                    label: 'Anak',
                    value: _childCapacity,
                    onDecrement: _childCapacity > 0
                        ? () => setState(() => _childCapacity--)
                        : null,
                    onIncrement: () => setState(() => _childCapacity++),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEditableSpecBox({
    required IconData icon,
    required String title,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDFE),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCCFBF1)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF007A87)),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A)),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(6)),
                borderSide: BorderSide(color: Color(0xFFBAE6FD)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(6)),
                borderSide: BorderSide(color: Color(0xFFBAE6FD)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCapacityStepper({
    required IconData icon,
    required String label,
    required int value,
    VoidCallback? onDecrement,
    required VoidCallback onIncrement,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDFE),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF007A87)),
          const SizedBox(width: 4),
          InkWell(
            onTap: onDecrement,
            child: Icon(Icons.remove_circle_outline,
                size: 16,
                color: onDecrement != null
                    ? const Color(0xFF007A87)
                    : const Color(0xFFCBD5E1)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Text(
              '$value $label',
              style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF007A87)),
            ),
          ),
          InkWell(
            onTap: onIncrement,
            child: const Icon(Icons.add_circle_outline,
                size: 16, color: Color(0xFF007A87)),
          ),
        ],
      ),
    );
  }

  Widget _buildQuotaInventorySection() {
    final Map<String, List<Map<String, dynamic>>> groupedByFloor = {};
    for (final r in _physicalRooms) {
      final floor = (r['lantai'] ?? '1').toString();
      groupedByFloor.putIfAbsent(floor, () => []).add(r);
    }
    final sortedFloors = groupedByFloor.keys.toList()..sort();

    return _buildSectionContainer(
      icon: Icons.layers_outlined,
      title: 'Alokasi Kuota & Inventaris',
      subtitle: 'Unit kamar fisik asli dari database',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFE0F7FA),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'Total ${_physicalRooms.length} Unit',
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF007A87)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Nomor Kamar Fisik Terpasang', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
          const SizedBox(height: 8),

          if (_physicalRooms.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Belum ada nomor kamar fisik terdaftar. Ketuk tombol di bawah untuk menambah.',
                style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            )
          else
            for (final floor in sortedFloors) ...[
              _buildFloorRooms('Lantai $floor:', groupedByFloor[floor]!),
              const SizedBox(height: 6),
            ],

          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _addPhysicalRoomDialog,
            icon: const Icon(Icons.add, size: 14, color: Color(0xFF007A87)),
            label: const Text('Tambah Nomor Kamar', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF007A87))),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(38),
              side: const BorderSide(color: Color(0xFFBAE6FD)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloorRooms(String floorTitle, List<Map<String, dynamic>> rooms) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 60,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(floorTitle, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
          ),
        ),
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: rooms.map((r) {
              final numStr = (r['nomor_kamar'] ?? r['num'] ?? '-').toString();
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2F6),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('#$numStr', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => _deletePhysicalRoom(r),
                      child: const Icon(Icons.close, size: 12, color: Color(0xFFDC2626)),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildPricingSection() {
    return _buildSectionContainer(
      icon: Icons.monetization_on_outlined,
      title: 'Tarif & Dynamic Pricing',
      subtitle: 'Konfigurasi harga jual dan simulasi pendapatan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Weekday (Sen – Kam)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _weekdayPriceController,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text('/ malam', style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Weekend (Jum – Min)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _weekendPriceController,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text('/ malam', style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          // Kalkulasi Bersih
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDFE),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBAE6FD)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Text('Tarif Weekday:', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    Text('Rp 1.450.000', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Text('Komisi Go Ticket OTA (10%):', style: TextStyle(fontSize: 11, color: Color(0xFFEF4444))),
                    Text('-Rp 145.000', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFEF4444))),
                  ],
                ),
                const Divider(height: 14, color: Color(0xFFE0F2FE)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Text('Penerimaan bersih hotel:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF007A87))),
                    Text('Rp 1.305.000 / malam', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF007A87))),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.calendar_month_outlined, size: 14, color: Color(0xFF007A87)),
            label: const Text('Atur Kalender Tarif Khusus Musiman (Peak Season)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF007A87))),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(36),
              side: const BorderSide(color: Color(0xFFBAE6FD)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFacilitiesSection() {
    return _buildSectionContainer(
      icon: Icons.star_border,
      title: 'Fasilitas Kamar Unggulan',
      subtitle: 'Fasilitas terpilih yang muncul pada filter pencarian tamu',
      child: Column(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _facilities.map((fac) {
              final isSel = _selectedFacilities.contains(fac);
              return FilterChip(
                label: Text(fac),
                selected: isSel,
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _selectedFacilities.add(fac);
                    } else {
                      _selectedFacilities.remove(fac);
                    }
                  });
                },
                selectedColor: const Color(0xFFE0F7FA),
                checkmarkColor: const Color(0xFF007A87),
                backgroundColor: const Color(0xFFF1F5F9),
                labelStyle: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isSel ? const Color(0xFF007A87) : const Color(0xFF475569),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: isSel ? const Color(0xFF80DEEA) : Colors.transparent),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final ctrl = TextEditingController();
              final val = await showDialog<String>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Tambah Fasilitas Kustom',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  content: TextField(
                    controller: ctrl,
                    decoration: const InputDecoration(
                      hintText: 'Contoh: Jacuzzi Pribadi',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Batal')),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                      style: ElevatedButton.styleFrom(backgroundColor: _teal),
                      child: const Text('Tambah',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              );
              if (val != null && val.isNotEmpty) {
                setState(() {
                  if (!_facilities.contains(val)) _facilities.add(val);
                  _selectedFacilities.add(val);
                });
              }
            },
            icon: const Icon(Icons.add, size: 14, color: Color(0xFF007A87)),
            label: const Text('Tambah Fasilitas Kustom', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF007A87))),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(36),
              side: const BorderSide(color: Color(0xFFBAE6FD)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoGallerySection() {
    return _buildSectionContainer(
      icon: Icons.photo_camera_back_outlined,
      title: 'Foto Kamar (1 Foto)',
      subtitle: 'Kamera, galeri, atau URL',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFE6FAFF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: const Color(0xFF00D1FF).withValues(alpha: 0.4)),
            ),
            child: Column(
              children: [
                const Icon(Icons.cloud_upload_outlined,
                    size: 28, color: Color(0xFF005E73)),
                const SizedBox(height: 6),
                const Text(
                  'Unggah / Ganti Foto Kamar',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _pickGalleryImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt, size: 14),
                      label: const Text('Kamera',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF007A87),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _pickGalleryImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library, size: 14),
                      label: const Text('Galeri',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00C2FF),
                        foregroundColor: const Color(0xFF003847),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _showAddPhotoUrlDialog,
                      icon: const Icon(Icons.link, size: 14),
                      label: const Text('URL',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF007A87)),
                        foregroundColor: const Color(0xFF007A87),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_galleryPhotos.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _cardBorder),
              ),
              child: const Center(
                child: Text(
                  'Belum ada foto kamar.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ),
            )
          else
            Stack(
              children: [
                Container(
                  width: double.infinity,
                  height: 160,
                  decoration: BoxDecoration(
                    color: const Color(0xFF334155),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF00C2FF), width: 2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: HotelImageUploadService.instance.buildSafeImage(
                      _galleryPhotos.first.displayPath,
                      width: double.infinity,
                      height: 160,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: () => _removePhoto(0),
                    child: const CircleAvatar(
                      radius: 12,
                      backgroundColor: Colors.black54,
                      child: Icon(Icons.close, size: 14, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCancellationPolicySection() {
    return _buildSectionContainer(
      icon: Icons.shield_outlined,
      title: 'Kebijakan Pembatalan & Deposit',
      subtitle: 'Syarat pembatalan tamu & deposit check-in',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPolicyRadio(
            index: 0,
            title: 'Fleksibel: Bebas Pembatalan H-2',
            desc: 'Tamu dapat refund penuh hingga 48 jam sebelum jadwal check-in hotel.',
          ),
          const SizedBox(height: 8),
          _buildPolicyRadio(
            index: 1,
            title: 'Non-Refundable: Diskon Khusus 10%',
            desc: 'Tidak dapat dibatalkan atau dikembalikan setelah reservasi terkonfirmasi.',
          ),
          const SizedBox(height: 14),
          const Text('Deposit Jaminan Kerusakan (Security Deposit)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
          const SizedBox(height: 6),
          TextFormField(
            controller: _depositController,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Dikenakan saat check-in via pre-auth kartu kredit atau tunai di Front Office',
            style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8)),
          ),
        ],
      ),
    );
  }

  Widget _buildPolicyRadio({required int index, required String title, required String desc}) {
    final isSel = _cancellationPolicy == index;
    return GestureDetector(
      onTap: () => setState(() => _cancellationPolicy = index),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSel ? const Color(0xFFF0FDFE) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSel ? const Color(0xFF38BDF8) : const Color(0xFFE2E8F0)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isSel ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 16,
              color: isSel ? const Color(0xFF007A87) : const Color(0xFF94A3B8),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                  const SizedBox(height: 2),
                  Text(desc, style: const TextStyle(fontSize: 9, color: Color(0xFF64748B))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomActions() {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Batal', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 4,
          child: ElevatedButton.icon(
            onPressed: _isSaving ? null : _submitUpdateRoom,
            icon: _isSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check, size: 16),
            label: Text(
              _isSaving ? 'Menyimpan...' : 'Simpan Perubahan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF007A87),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionContainer({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F7FA),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: const Color(0xFF007A87), size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
