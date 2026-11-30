import 'package:flutter/material.dart';

class ServiceMenuItem {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  final bool isMainFeatured;

  const ServiceMenuItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    this.isMainFeatured = false,
  });
}

class ServiceMenuCatalog {
  static const List<ServiceMenuItem> allMenus = [
    ServiceMenuItem(id: 'service', label: 'Service', icon: Icons.build_circle_outlined, color: Color(0xFF2D8CFF)),
    ServiceMenuItem(id: 'checkin_misi', label: 'Checkin &\nMisi', icon: Icons.fact_check_outlined, color: Color(0xFF3D9680)),
    ServiceMenuItem(id: 'peringkat', label: 'Peringkat', icon: Icons.leaderboard_outlined, color: Color(0xFF6366F1)),
    ServiceMenuItem(id: 'lokasi', label: 'Lokasi\nCabang', icon: Icons.location_on_outlined, color: Color(0xFFEF4444)),
    ServiceMenuItem(id: 'mini_game', label: 'Mini Game', icon: Icons.casino_outlined, color: Color(0xFFEC4899)),
    ServiceMenuItem(id: 'store', label: 'Store', icon: Icons.storefront_outlined, color: Color(0xFFF59E0B)),
    ServiceMenuItem(id: 'voucher', label: 'Voucher', icon: Icons.confirmation_number_outlined, color: Color(0xFF8B5CF6)),
    ServiceMenuItem(id: 'affiliasi', label: 'Affiliasi', icon: Icons.group_add_rounded, color: Color(0xFFD97706), isMainFeatured: true),
    ServiceMenuItem(id: 'point_saya', label: 'Point Saya', icon: Icons.stars_rounded, color: Color(0xFF10B981)),
  ];

  // 4 Menu Utama yang tampil langsung di Home (+1 Menu "Lainnya" = total 5)
  static List<ServiceMenuItem> get homeFeatured4 => [
        allMenus[7], // Affiliasi (paling utama)
        allMenus[0], // Service
        allMenus[1], // Checkin & Misi
        allMenus[3], // Lokasi Cabang
      ];
}

// WIDGET GRID 5 MENU DI HOME (4 UTAMA + 1 LAINNYA)
class ServiceMenuGrid5 extends StatelessWidget {
  final Color primaryColor;
  final Color cardColor;
  final Color borderColor;
  final Color textDark;
  final void Function(String menuId) onSelectMenu;

  const ServiceMenuGrid5({
    super.key,
    required this.primaryColor,
    required this.cardColor,
    required this.borderColor,
    required this.textDark,
    required this.onSelectMenu,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      ...ServiceMenuCatalog.homeFeatured4,
      ServiceMenuItem(id: 'lainnya', label: 'Lainnya', icon: Icons.grid_view_rounded, color: primaryColor),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.72,
      ),
      itemBuilder: (_, i) {
        final item = items[i];
        return GestureDetector(
          onTap: () => onSelectMenu(item.id),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: item.isMainFeatured ? const Color(0xFFFFF4D6) : cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: item.isMainFeatured ? const Color(0xFFF59E0B) : borderColor,
                        width: item.isMainFeatured ? 1.5 : 1,
                      ),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 2))],
                    ),
                    child: Icon(item.icon, color: item.color, size: 24),
                  ),
                  if (item.isMainFeatured)
                    Positioned(
                      top: -6,
                      right: -6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(color: const Color(0xFFF59E0B), borderRadius: BorderRadius.circular(8)),
                        child: const Text('TOP', style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w900)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                item.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, fontWeight: item.isMainFeatured ? FontWeight.w800 : FontWeight.w600, color: textDark, height: 1.15),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================================
// HALAMAN "LAINNYA" (SEMUA 9 MENU GRID + PROMO & EVENT-EVENT DI BAWAHNYA)
// ============================================================================
class AllServicesMenuPage extends StatelessWidget {
  final Color bgColor;
  final Color primaryColor;
  final Color cardColor;
  final Color borderColor;
  final Color textDark;
  final Color textMuted;

  const AllServicesMenuPage({
    super.key,
    this.bgColor = const Color(0xFFF7F9FC),
    this.primaryColor = const Color(0xFF3D9680),
    this.cardColor = Colors.white,
    this.borderColor = const Color(0xFFEDF1F7),
    this.textDark = const Color(0xFF1A2138),
    this.textMuted = const Color(0xFF8C96A8),
  });

  @override
  Widget build(BuildContext context) {
    final promos = [
      {'title': 'Promo Ganti LCD & Baterai', 'sub': 'Cashback +100 Poin & Gratis Tempered Glass', 'tag': 'PROMO', 'color': primaryColor},
      {'title': 'Bonus Affiliate Ganda', 'sub': 'Ajak teman servis pertama, langsung dapat +100 Poin!', 'tag': 'UTAMA', 'color': const Color(0xFFD97706)},
    ];

    final events = [
      {'title': 'Event Check-in 7 Hari Beruntun', 'date': 'Berlangsung Bulan Ini', 'desc': 'Selesaikan streak 7 hari dan klaim bonus poin ekstra untuk tukar aksesoris Store.'},
      {'title': 'Turnamen Spin & Win Akhir Pekan', 'date': 'Setiap Sabtu - Minggu', 'desc': 'Kesempatan menang voucher potongan Store Rp 15.000 & ratusan poin gratis.'},
    ];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        title: Text('Semua Menu Layanan', style: TextStyle(fontWeight: FontWeight.w800, color: textDark, fontSize: 17)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          Text('Layanan 2S Member', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textDark)),
          const SizedBox(height: 12),

          // GRID 3x3 (9 MENU LENGKAP)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: ServiceMenuCatalog.allMenus.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.0,
            ),
            itemBuilder: (_, i) {
              final m = ServiceMenuCatalog.allMenus[i];
              return GestureDetector(
                onTap: () => Navigator.pop(context, m.id),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: m.isMainFeatured ? const Color(0xFFFFF8E6) : cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: m.isMainFeatured ? const Color(0xFFF59E0B) : borderColor,
                      width: m.isMainFeatured ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: m.color.withValues(alpha: 0.13),
                            child: Icon(m.icon, color: m.color, size: 23),
                          ),
                          if (m.isMainFeatured)
                            Positioned(
                              top: -4,
                              right: -12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                decoration: BoxDecoration(color: const Color(0xFFF59E0B), borderRadius: BorderRadius.circular(8)),
                                child: const Text('UTAMA', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        m.label.replaceAll('\n', ' '),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(fontSize: 12, fontWeight: m.isMainFeatured ? FontWeight.w800 : FontWeight.w700, color: textDark),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),

          // SECTION PROMO (TEMPLATE MUDAH DIUBAH GAMBAR/WARNA)
          Text('Promo Spesial', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textDark)),
          const SizedBox(height: 10),
          SizedBox(
            height: 138,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: promos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final p = promos[i];
                final col = p['color'] as Color;
                return Container(
                  width: 260,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: col,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [BoxShadow(color: col.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(8)),
                        child: Text(p['tag'] as String, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                      ),
                      const Spacer(),
                      Text(p['title'] as String, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(p['sub'] as String, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // SECTION EVENT-EVENT
          Text('Event & Info 2S Member', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textDark)),
          const SizedBox(height: 10),
          ...events.map((ev) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: borderColor)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(color: primaryColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                      child: Icon(Icons.celebration_outlined, color: primaryColor, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ev['title']!, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: textDark)),
                          const SizedBox(height: 2),
                          Text(ev['date']!, style: TextStyle(fontSize: 11.5, color: primaryColor, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(ev['desc']!, style: TextStyle(fontSize: 12, color: textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}

// ============================================================================
// TEMPLATE HALAMAN LOKASI CABANG (BISA DIUBAH ALAMAT & WARNA NANTI)
// ============================================================================
class BranchesTemplatePage extends StatelessWidget {
  final Color bgColor;
  final Color primaryColor;
  final Color cardColor;
  final Color borderColor;
  final Color textDark;
  final Color textMuted;

  const BranchesTemplatePage({
    super.key,
    this.bgColor = const Color(0xFFF7F9FC),
    this.primaryColor = const Color(0xFF3D9680),
    this.cardColor = Colors.white,
    this.borderColor = const Color(0xFFEDF1F7),
    this.textDark = const Color(0xFF1A2138),
    this.textMuted = const Color(0xFF8C96A8),
  });

  @override
  Widget build(BuildContext context) {
    final branches = [
      {'name': '2S Service Handphone - Cabang Pusat', 'addr': 'Jl. Contoh Alamat Toko No. 12', 'hours': '09:00 - 21:00 • Buka Setiap Hari'},
      {'name': '2S Service Handphone - Cabang 2', 'addr': 'Jl. Contoh Cabang Kedua No. 45', 'hours': '10:00 - 21:00 • Buka Setiap Hari'},
    ];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        title: Text('Lokasi Cabang 2S', style: TextStyle(fontWeight: FontWeight.w800, color: textDark, fontSize: 17)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: branches.length,
        itemBuilder: (_, i) {
          final b = branches[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(18), border: Border.all(color: borderColor)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(backgroundColor: primaryColor.withValues(alpha: 0.12), child: Icon(Icons.store_mall_directory, color: primaryColor)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(b['name']!, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: textDark))),
                  ],
                ),
                const SizedBox(height: 10),
                Text(b['addr']!, style: TextStyle(fontSize: 13, color: textDark)),
                const SizedBox(height: 4),
                Text(b['hours']!, style: TextStyle(fontSize: 12, color: primaryColor, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Template tombol Google Maps'))),
                        icon: const Icon(Icons.map_outlined, size: 18),
                        label: const Text('Buka Peta'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: primaryColor),
                        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Template tombol Chat Cabang'))),
                        icon: const Icon(Icons.chat_outlined, size: 18),
                        label: const Text('Chat WA'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
// AKHIR FILE menu_layanan_page.dart
