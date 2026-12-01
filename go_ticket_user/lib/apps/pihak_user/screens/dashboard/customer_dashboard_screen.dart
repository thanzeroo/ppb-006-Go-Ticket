
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/widgets/tiko_chat_bubble.dart';
import 'tabs/beranda_tab.dart';
import 'tabs/cari_tab.dart';
import 'tabs/pesanan_tab.dart';
import 'tabs/pengaturan_tab.dart';

/// Dashboard utama pelanggan dengan 4 tab navigasi (Beranda, Cari, Pesanan, Pengaturan) serta asisten AI Tiko.
class CustomerDashboardScreen extends StatefulWidget {
  const CustomerDashboardScreen({super.key});

  // 0 = Beranda, 1 = Cari, 2 = Pesanan, 3 = Pengaturan
  static final ValueNotifier<int> tabNotifier =
      ValueNotifier<int>(0);

  // Mengirim data pencarian dari Beranda ke Cari
  static final ValueNotifier<Map<String, dynamic>?> searchFilterNotifier =
      ValueNotifier<Map<String, dynamic>?>(null);

  @override
  State<CustomerDashboardScreen> createState() =>
      _CustomerDashboardScreenState();
}

class _CustomerDashboardScreenState
    extends State<CustomerDashboardScreen> {
  int _currentIndex = 0;

  static const List<Widget> _pages = [
    BerandaTab(),
    CariTab(),
    PesananTab(),
    PengaturanTab(),
  ];

  @override
  void initState() {
    super.initState();

    CustomerDashboardScreen.tabNotifier.addListener(
      _onTabChanged,
    );

    _currentIndex = CustomerDashboardScreen.tabNotifier.value;
  }

  void _onTabChanged() {
    if (!mounted) return;

    final newIndex = CustomerDashboardScreen.tabNotifier.value;

    if (newIndex < 0 || newIndex >= _pages.length) return;

    setState(() {
      _currentIndex = newIndex;
    });
  }

  @override
  void dispose() {
    CustomerDashboardScreen.tabNotifier.removeListener(
      _onTabChanged,
    );

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          backgroundColor: const Color(0xFFF5F7FA),
          extendBody: false,
          body: IndexedStack(
            index: _currentIndex,
            children: _pages,
          ),
          bottomNavigationBar: _buildBottomNav(),
        ),
        const TikoChatBubble(),
      ],
    );
  }

  Widget _buildBottomNav() {
    const items = [
      _NavItem(
        icon: Icons.home_outlined,
        activeIcon: Icons.home,
        label: 'Beranda',
      ),
      _NavItem(
        icon: Icons.search_outlined,
        activeIcon: Icons.search,
        label: 'Cari',
      ),
      _NavItem(
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long,
        label: 'Pesanan',
      ),
      _NavItem(
        icon: Icons.person_outline,
        activeIcon: Icons.person,
        label: 'Pengaturan',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -2),
          ),
        ],
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(20),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 8,
          ),
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = index == _currentIndex;

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    CustomerDashboardScreen.tabNotifier.value =
                        index;
                  },
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF00B4D8)
                              .withValues(alpha: 0.1)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected
                              ? item.activeIcon
                              : item.icon,
                          color: isSelected
                              ? const Color(0xFF00B4D8)
                              : const Color(0xFF9CA3AF),
                          size: 22,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: isSelected
                                ? const Color(0xFF00B4D8)
                                : const Color(0xFF9CA3AF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}
