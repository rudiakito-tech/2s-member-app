import 'package:flutter/material.dart';
import 'jp_theme_widgets.dart';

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
    ServiceMenuItem(id: 'service', label: 'Service', icon: Icons.build_rounded, color: Color(0xFF1E56A0)),
    ServiceMenuItem(id: 'checkin_misi', label: 'Checkin &\nMisi', icon: Icons.fact_check_outlined, color: Color(0xFF3D9680)),
    ServiceMenuItem(id: 'peringkat', label: 'Peringkat', icon: Icons.emoji_events_rounded, color: Color(0xFFFFA000)),
    ServiceMenuItem(id: 'lokasi', label: 'Lokasi\nCabang', icon: Icons.location_on_outlined, color: Color(0xFFEF4444)),
    ServiceMenuItem(id: 'mini_game', label: 'Mini Game', icon: Icons.casino_outlined, color: Color(0xFFEC4899)),
    ServiceMenuItem(id: 'store', label: 'Store', icon: Icons.storefront_rounded, color: Color(0xFFE65100)),
    ServiceMenuItem(id: 'voucher', label: 'Voucher', icon: Icons.confirmation_number_rounded, color: Color(0xFFF59E0B)),
    ServiceMenuItem(id: 'affiliasi', label: 'Affiliasi', icon: Icons.group_add_rounded, color: Color(0xFF7B1FA2), isMainFeatured: true),
    ServiceMenuItem(id: 'point_saya', label: 'Point Saya', icon: Icons.stars_rounded, color: Color(0xFF10B981)),
  ];

  // 4 Shortcut Utama Dashboard (+1 "Lainnya" = 5)
  static List<ServiceMenuItem> get homeFeatured4 => [
        allMenus[0], // Service
        allMenus[6], // Voucher
        allMenus[5], // Store
        allMenus[2], // Peringkat
      ];
}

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
      const ServiceMenuItem(id: 'lainnya', label: 'Lainnya', icon: Icons.grid_view_rounded, color: JpColors.navy),
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: items.map((item) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: GestureDetector(
              onTap: () => onSelectMenu(item.id),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF3DEC0), width: 1.2),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(item.icon, color: item.color, size: 26),
                    const SizedBox(height: 5),
                    Text(
                      item.label.replaceAll('\n', ' '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: JpColors.navy),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class AllServicesMenuPage extends StatelessWidget {
  final Color bgColor, primaryColor, cardColor, borderColor, textDark, textMuted;

  const AllServicesMenuPage({
    super.key,
    this.bgColor = JpColors.creamBg,
    this.primaryColor = JpColors.orange,
    this.cardColor = Colors.white,
    this.borderColor = const Color(0xFFF0DFC2),
    this.textDark = JpColors.navy,
    this.textMuted = JpColors.navyMuted,
  });

  @override
  Widget build(BuildContext context) {
    final promos = [
      {'title': 'Promo Ganti LCD & Baterai', 'sub': 'Cashback +100 Poin & Gratis Tempered Glass', 'tag': 'PROMO', 'color': JpColors.orange},
      {'title': 'Bonus Affiliate Ganda', 'sub': 'Ajak teman servis pertama, langsung dapat +100 Poin!', 'tag': 'UTAMA', 'color': const Color(0xFF7B1FA2)},
    ];

    final events = [
      {'title': 'Event Check-in 7 Hari Beruntun', 'date': 'Berlangsung Bulan Ini', 'desc': 'Selesaikan streak 7 hari dan klaim bonus poin ekstra untuk tukar aksesoris Store.'},
      {'title': 'Turnamen Spin & Win Akhir Pekan', 'date': 'Setiap Sabtu - Minggu', 'desc': 'Kesempatan menang voucher potongan Store Rp 15.000 & ratusan poin gratis.'},
    ];

    return Scaffold(
      body: JpBackdrop(
        topFuji: true,
        bottomFuji: true,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    CircleAvatar(radius: 18, backgroundColor: Colors.white.withValues(alpha: 0.9), child: IconButton(padding: EdgeInsets.zero, icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy), onPressed: () => Navigator.pop(context))),
                    const Expanded(child: Text('Semua Menu Layanan', textAlign: TextAlign.center, style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w900, color: JpColors.navy))),
                    const SizedBox(width: 36),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
                  children: [
                    const Text('Layanan 2S Member', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: JpColors.navy)),
                    const SizedBox(height: 12),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: ServiceMenuCatalog.allMenus.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.0),
                      itemBuilder: (_, i) {
                        final m = ServiceMenuCatalog.allMenus[i];
                        return GestureDetector(
                          onTap: () => Navigator.pop(context, m.id),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: m.isMainFeatured ? const Color(0xFFFFF8E6) : Colors.white.withValues(alpha: 0.96),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: m.isMainFeatured ? JpColors.gold : borderColor, width: m.isMainFeatured ? 1.5 : 1),
                            ),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Stack(clipBehavior: Clip.none, children: [
                                CircleAvatar(radius: 22, backgroundColor: m.color.withValues(alpha: 0.13), child: Icon(m.icon, color: m.color, size: 23)),
                                if (m.isMainFeatured)
                                  Positioned(
                                    top: -4,
                                    right: -12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                      decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(8)),
                                      child: const Text('UTAMA', style: TextStyle(color: JpColors.navy, fontSize: 8, fontWeight: FontWeight.w900)),
                                    ),
                                  ),
                              ]),
                              const SizedBox(height: 8),
                              Text(m.label.replaceAll('\n', ' '), textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 12, fontWeight: m.isMainFeatured ? FontWeight.w800 : FontWeight.w700, color: JpColors.navy)),
                            ]),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 22),
                    const Text('Promo Spesial', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: JpColors.navy)),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 130,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: promos.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (_, i) {
                          final p = promos[i], col = p['color'] as Color;
                          return Container(
                            width: 250,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(18)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(8)), child: Text(p['tag'] as String, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900))),
                              const Spacer(),
                              Text(p['title'] as String, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
                              Text(p['sub'] as String, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                            ]),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text('Event & Info 2S Member', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: JpColors.navy)),
                    const SizedBox(height: 10),
                    ...events.map((ev) => Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.96), borderRadius: BorderRadius.circular(16), border: Border.all(color: borderColor)),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(width: 50, height: 50, decoration: BoxDecoration(color: JpColors.gold.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.celebration_outlined, color: JpColors.orange, size: 26)),
                            const SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(ev['title']!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: JpColors.navy)),
                              Text(ev['date']!, style: const TextStyle(fontSize: 11.5, color: JpColors.orange, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 3),
                              Text(ev['desc']!, style: const TextStyle(fontSize: 12, color: JpColors.navyMuted)),
                            ])),
                          ]),
                        )),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BranchesTemplatePage extends StatelessWidget {
  final Color bgColor, primaryColor, cardColor, borderColor, textDark, textMuted;

  const BranchesTemplatePage({
    super.key,
    this.bgColor = JpColors.creamBg,
    this.primaryColor = JpColors.orange,
    this.cardColor = Colors.white,
    this.borderColor = const Color(0xFFF0DFC2),
    this.textDark = JpColors.navy,
    this.textMuted = JpColors.navyMuted,
  });

  @override
  Widget build(BuildContext context) {
    final branches = [
      {'name': '2S Service Handphone - Cabang Pusat', 'addr': 'Jl. Contoh Alamat Toko No. 12', 'hours': '09:00 - 21:00 • Buka Setiap Hari'},
      {'name': '2S Service Handphone - Cabang 2', 'addr': 'Jl. Contoh Cabang Kedua No. 45', 'hours': '10:00 - 21:00 • Buka Setiap Hari'},
    ];

    return Scaffold(
      appBar: AppBar(backgroundColor: JpColors.creamLight, title: Text('Lokasi Cabang 2S', style: TextStyle(fontWeight: FontWeight.w800, color: textDark, fontSize: 17))),
      body: JpBackdrop(
        topFuji: false,
        bottomFuji: true,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: branches.length,
          itemBuilder: (_, i) {
            final b = branches[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.96), borderRadius: BorderRadius.circular(18), border: Border.all(color: borderColor)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(backgroundColor: primaryColor.withValues(alpha: 0.14), child: Icon(Icons.store_mall_directory, color: primaryColor)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(b['name']!, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: textDark))),
                ]),
                const SizedBox(height: 10),
                Text(b['addr']!, style: TextStyle(fontSize: 13, color: textDark)),
                Text(b['hours']!, style: TextStyle(fontSize: 12, color: primaryColor, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Template tombol Google Maps'))), icon: const Icon(Icons.map_outlined, size: 18), label: const Text('Buka Peta'))),
                  const SizedBox(width: 10),
                  Expanded(child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: primaryColor), onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Template tombol Chat Cabang'))), icon: const Icon(Icons.chat_outlined, size: 18), label: const Text('Chat WA'))),
                ]),
              ]),
            );
          },
        ),
      ),
    );
  }
}
// AKHIR FILE menu_layanan_page.dart
