import 'package:flutter/material.dart';

import 'package:go_ticket_user/core/models/booking_args.dart';
import 'package:go_ticket_user/core/services/auth_service.dart';
import 'package:go_ticket_user/core/services/customer_data_service.dart';
import '../../router/customer_router.dart';
import 'package:go_ticket_user/core/widgets/gt_ui.dart';

/// Checkout: jumlah tamu, data pemesan, permintaan khusus
/// (Figma: "USER Page Booking").
class GuestDetailFormScreen extends StatefulWidget {
  final dynamic arguments;
  const GuestDetailFormScreen({super.key, this.arguments});

  @override
  State<GuestDetailFormScreen> createState() => _GuestDetailFormScreenState();
}

class _GuestDetailFormScreenState extends State<GuestDetailFormScreen> {
  late final BookingArgs _args =
      (widget.arguments is Map && widget.arguments['args'] != null)
          ? BookingArgs.fromHotel(widget.arguments['args'])
          : BookingArgs.fromHotel(widget.arguments);
  late final String _roomNumber =
      (widget.arguments is Map && widget.arguments['roomNumber'] != null)
          ? widget.arguments['roomNumber'].toString()
          : '003';
  late final bool _isAutoRoom =
      (widget.arguments is Map && widget.arguments['isAutoRoom'] is bool)
          ? widget.arguments['isAutoRoom'] as bool
          : true;

  static const int _maxAdults = 2;
  static const int _maxChildren = 1;

  int _adults = 2;
  int _children = 0;
  bool _forSelf = true;

  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  final _note = TextEditingController();

  final Set<String> _requests = {};
  static const _requestOptions = [
    'Bebas Rokok',
    'Lantai Tinggi',
    'Check-in Awal',
    'King Size Bed',
  ];

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.currentUser;
    _name = TextEditingController(text: user?.fullName ?? '');
    _email = TextEditingController(text: user?.email ?? '');
    final rawPhone = user?.phoneNumber ?? '';
    _phone = TextEditingController(
      text: rawPhone.replaceFirst('+62', '').trim(),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pickSavedGuest() async {
    final guests = await CustomerDataService.instance.getSavedGuests();
    if (!mounted) return;
    if (guests.isEmpty) {
      _snack('Belum ada data tamu tersimpan di akun Anda.');
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Pilih Tamu Tersimpan',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: guests.length,
                itemBuilder: (context, idx) {
                  final g = guests[idx];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: GT.sky,
                      child: Text(
                        (g['name'] ?? 'T')
                            .toString()
                            .substring(0, 1)
                            .toUpperCase(),
                        style: const TextStyle(
                            color: GT.teal, fontWeight: FontWeight.w700),
                      ),
                    ),
                    title: Text(g['name'] ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${g['relation']} • ${g['phone']}'),
                    onTap: () {
                      setState(() {
                        _name.text = g['name'] ?? '';
                        final rawPhone = g['phone']?.toString() ?? '';
                        _phone.text =
                            rawPhone.replaceFirst('+62', '').trim();
                        if ((g['email']?.toString() ?? '').isNotEmpty) {
                          _email.text = g['email'];
                        }
                        _forSelf = false;
                      });
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _next() {
    final emailOk =
        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());
    if (_name.text.trim().isEmpty) return _snack('Nama lengkap wajib diisi');
    if (!emailOk) return _snack('Alamat email tidak valid');
    if (_phone.text.trim().length < 8) {
      return _snack('Nomor WhatsApp / HP wajib diisi');
    }
    Navigator.pushNamed(
      context,
      CustomerRouter.payment,
      arguments: {
        'args': _args.copyWith(
          adults: _adults,
          children: _children,
          guestName: _name.text.trim(),
          email: _email.text.trim(),
          phone: '+62 ${_phone.text.trim()}',
        ),
        'roomNumber': _roomNumber,
        'isAutoRoom': _isAutoRoom,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GT.bg,
      appBar: const GTAppBar(title: 'Checkout Flow'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          _summaryCard(),
          _guestCountCard(),
          _bookerCard(),
          _requestCard(),
        ],
      ),
      bottomNavigationBar: GTBottomBar(
        child: Row(children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Total (${_args.nights} Malam)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(fontSize: 11, color: GT.muted)),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Text(rp(_args.subtotal),
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: GT.teal)),
                    const GTChip('Termasuk Pajak',
                        bg: Color(0xFFDCFCE7), fg: GT.green),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: GTButton(
              label: 'Lanjut Bayar',
              trailing: Icons.arrow_forward_rounded,
              height: 46,
              onTap: _next,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _summaryCard() {
    return GTCard(
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            GTImage(_args.roomImage, height: 96, width: 96, radius: 14),
            Positioned(
              left: 6,
              top: 6,
              child: GTChip(_args.rating,
                  icon: Icons.star_rounded, bg: Colors.white, fg: GT.ink),
            ),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_args.hotelType,
                    style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: GT.teal)),
                Text(_args.hotelName,
                    style: const TextStyle(
                        fontSize: 18,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: GT.ink)),
                const SizedBox(height: 4),
                Row(children: [
                  const Icon(Icons.bed_outlined, size: 16, color: GT.teal),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(_args.roomName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: GT.teal)),
                  ),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  const Icon(Icons.meeting_room_outlined,
                      size: 14, color: GT.green),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Nomor Kamar: $_roomNumber (${_isAutoRoom ? "Otomatis" : "Manual"})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: GT.green,
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  const Icon(Icons.calendar_today_outlined,
                      size: 13, color: GT.muted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text('${_args.dateRange} • ${_args.nights} Malam',
                        style: const TextStyle(
                            fontSize: 12, color: GT.body)),
                  ),
                ]),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: GT.soft, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            const Icon(Icons.event_available_outlined,
                size: 16, color: GT.teal),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Bebas Pembatalan (s/d ${_args.checkIn.subtract(const Duration(days: 1)).day} ${BookingArgs.monthShort(_args.checkIn.month)})',
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: GT.teal),
              ),
            ),
            const Flexible(
              child: GTChip('Sarapan Gratis',
                  bg: Color(0xFFDCFCE7), fg: GT.green),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _cardHeader(IconData icon, String title, String sub,
      {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        CircleAvatar(
            radius: 20,
            backgroundColor: GT.sky,
            child: Icon(icon, color: GT.teal, size: 20)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: GT.ink)),
              Text(sub,
                  style: const TextStyle(fontSize: 11, color: GT.muted)),
            ],
          ),
        ),
        ?trailing,
      ]),
    );
  }

  Widget _guestCountCard() {
    final ok = _adults <= _maxAdults && _children <= _maxChildren;
    return GTCard(
      child: Column(children: [
        _cardHeader(Icons.groups_rounded, 'Jumlah Tamu Menginap',
            'Kapasitas Maksimal: $_maxAdults Dewasa, $_maxChildren Anak'),
        _counter(Icons.person_outline, 'Tamu Dewasa', 'Usia 12+ tahun',
            _adults, 1, _maxAdults, (v) => setState(() => _adults = v)),
        const SizedBox(height: 10),
        _counter(Icons.child_care, 'Tamu Anak', 'Usia 0 - 11 tahun',
            _children, 0, _maxChildren, (v) => setState(() => _children = v)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: ok ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(ok ? Icons.check_circle : Icons.error,
                size: 18, color: ok ? GT.green : GT.red),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ok
                    ? 'Jumlah tamu sesuai dengan kapasitas tipe kamar.'
                    : 'Jumlah tamu melebihi kapasitas tipe kamar.',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ok ? GT.green : GT.red),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _counter(IconData icon, String title, String sub, int value, int min,
      int max, ValueChanged<int> onChange) {
    Widget btn(IconData i, bool enabled, VoidCallback onTap, bool primary) =>
        GestureDetector(
          onTap: enabled ? onTap : null,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: !enabled
                  ? GT.soft
                  : primary
                      ? GT.primary
                      : Colors.white,
            ),
            child: Icon(i,
                size: 20, color: enabled ? GT.ink : GT.muted.withValues(alpha: 0.5)),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: GT.soft.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(icon, color: GT.teal),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: GT.ink)),
              Text(sub,
                  style: const TextStyle(fontSize: 11, color: GT.muted)),
            ],
          ),
        ),
        btn(Icons.remove, value > min, () => onChange(value - 1), false),
        SizedBox(
          width: 36,
          child: Center(
            child: Text('$value',
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: GT.ink)),
          ),
        ),
        btn(Icons.add, value < max, () => onChange(value + 1), true),
      ]),
    );
  }

  Widget _field(String label, TextEditingController c, IconData icon,
      {String? hint,
      String? trailingLabel,
      TextInputType? type,
      String? prefix}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: RichText(
              text: TextSpan(
                text: label,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: GT.ink),
                children: const [
                  TextSpan(text: ' *', style: TextStyle(color: GT.red)),
                ],
              ),
            ),
          ),
          if (trailingLabel != null)
            Flexible(
              child: Text(trailingLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: GT.muted)),
            ),
        ]),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
              color: GT.soft.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14)),
          child: TextField(
            controller: c,
            keyboardType: type,
            readOnly: false,
            style: const TextStyle(fontSize: 14, color: GT.ink),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: hint,
              prefixIcon: prefix == null
                  ? Icon(icon, color: GT.teal, size: 20)
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      const SizedBox(width: 14),
                      Icon(icon, color: GT.teal, size: 20),
                      const SizedBox(width: 8),
                      Text(prefix,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: GT.ink)),
                      const SizedBox(width: 8),
                    ]),
              contentPadding: const EdgeInsets.symmetric(vertical: 15),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bookerCard() {
    return GTCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cardHeader(Icons.badge_outlined, 'Data Diri Pemesan',
            'E-Tiket resmi diterbitkan atas identitas ini'),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: GT.sky.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            const Icon(Icons.how_to_reg_outlined, color: GT.teal),
            const SizedBox(width: 8),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pemesanan untuk diri sendiri',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: GT.ink)),
                  Text('Nama tamu sama dengan pemesan',
                      style: TextStyle(fontSize: 11, color: GT.muted)),
                ],
              ),
            ),
            Switch(
              value: _forSelf,
              // ignore: deprecated_member_use
              activeThumbColor: Colors.white,
              activeTrackColor: GT.primary,
              onChanged: (v) => setState(() => _forSelf = v),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: _pickSavedGuest,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.people_alt_outlined, size: 16, color: GT.teal),
                SizedBox(width: 6),
                Text(
                  'Pilih dari Tamu Tersimpan',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: GT.teal,
                  ),
                ),
                SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 16, color: GT.teal),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _field('Nama Lengkap', _name, Icons.account_circle_outlined,
            trailingLabel: 'Sesuai KTP / Paspor', hint: 'Nama lengkap'),
        const SizedBox(height: 14),
        _field('Alamat Email', _email, Icons.alternate_email_rounded,
            type: TextInputType.emailAddress, hint: 'nama@email.com'),
        const SizedBox(height: 14),
        _field('Nomor WhatsApp / HP', _phone, Icons.chat_outlined,
            type: TextInputType.phone, prefix: '+62', hint: '812-xxxx-xxxx'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: GT.soft.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12)),
          child: Row(children: const [
            Icon(Icons.verified_user_outlined, size: 16, color: GT.teal),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'QR E-Tiket dikirim otomatis ke WhatsApp Anda.',
                style: TextStyle(fontSize: 11, color: GT.body, height: 1.4),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _requestCard() {
    return GTCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cardHeader(Icons.room_service_outlined, 'Permintaan Khusus',
            'Tergantung ketersediaan hotel saat check-in',
            trailing: const GTChip('Opsional')),
        Row(children: [
          Expanded(child: _check(_requestOptions[0])),
          const SizedBox(width: 10),
          Expanded(child: _check(_requestOptions[1])),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _check(_requestOptions[2])),
          const SizedBox(width: 10),
          Expanded(child: _check(_requestOptions[3])),
        ]),
        const SizedBox(height: 14),
        const Text('Catatan Tambahan untuk Pihak Hotel',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: GT.ink)),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
              color: GT.soft.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14)),
          child: TextField(
            controller: _note,
            maxLines: 4,
            maxLength: 250,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: 'Contoh: Tolong disiapkan kamar dengan view sunset terbaik',
              contentPadding: EdgeInsets.all(14),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _check(String label) {
    final on = _requests.contains(label);
    return GestureDetector(
      onTap: () => setState(() => on ? _requests.remove(label) : _requests.add(label)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
            color: GT.soft.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(on ? Icons.check_box : Icons.check_box_outline_blank,
              size: 20, color: on ? GT.primary : GT.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: GT.ink)),
          ),
        ]),
      ),
    );
  }
}
