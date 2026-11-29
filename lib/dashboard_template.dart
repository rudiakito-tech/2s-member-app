import 'package:flutter/material.dart';

// ============================================================================
// PUSAT WARNA, RADIUS & ASET (TINGGAL UBAH DI SINI NANTI)
// ============================================================================
class DashTheme {
  static const Color bg = Color(0xFFF7F9FC);
  static const Color card = Colors.white;
  static const Color primary = Color(0xFF3D9680); // Warna utama (Hijau Teal seperti referensi)
  static const Color primarySoft = Color(0xFFE7F4F1);
  static const Color textDark = Color(0xFF1A2138);
  static const Color textMuted = Color(0xFF8C96A8);
  static const Color border = Color(0xFFEDF1F7);

  static const double cardRadius = 18.0;
  static const double pillRadius = 14.0;
}

class DashboardTemplatePage extends StatefulWidget {
  final String userName;
  final String userPhotoUrl;
  const DashboardTemplatePage({super.key, this.userName = 'Member 2S', this.userPhotoUrl = ''});

  @override
  State<DashboardTemplatePage> createState() => _DashboardTemplatePageState();
}

class _DashboardTemplatePageState extends State<DashboardTemplatePage> {
  int _navIndex = 0; // 0: Home, 1: Kategori, 2: Jadwal, 3: Detail/Profil
  int _selectedDay = 1;

  void _openDetailSample(String title, String subtitle) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => TemplateDetailPage(title: title, subtitle: subtitle)));
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      _buildHomeScreen(),
      _buildCategoriesScreen(),
      _buildScheduleScreen(),
      TemplateDetailPage(title: 'Samsung Galaxy A54', subtitle: 'Ganti LCD Original • Garansi 30 Hari', embedded: true),
    ];

    return Scaffold(
      backgroundColor: DashTheme.bg,
      body: SafeArea(child: screens[_navIndex]),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  // BOTTOM NAVIGATION DENGAN TOMBOL (+) TENGAH PERSIS GAMBAR
  Widget _buildBottomBar() {
    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: DashTheme.card,
        border: const Border(top: BorderSide(color: DashTheme.border)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, -3))],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(Icons.home_outlined, Icons.home, 0),
          _navItem(Icons.grid_view_outlined, Icons.grid_view_rounded, 1),
          // Tombol (+) Lingkaran Menonjol di Tengah
          GestureDetector(
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Slot Aksi Utama (+) — misal Buat Nota / Scan QR')),
              );
            },
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: DashTheme.primary,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: DashTheme.primary.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: const Icon(Icons.add, color: Colors.white, size: 26),
            ),
          ),
          _navItem(Icons.calendar_today_outlined, Icons.calendar_month, 2),
          _navItem(Icons.person_outline, Icons.person, 3),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, IconData activeIcon, int index) {
    final active = _navIndex == index;
    return IconButton(
      onPressed: () => setState(() => _navIndex = index),
      icon: Icon(active ? activeIcon : icon, color: active ? DashTheme.primary : DashTheme.textMuted, size: 24),
    );
  }

  // ==========================================================================
  // LAYAR 1: HOME DASHBOARD (Persis Desain Kiri)
  // ==========================================================================
  Widget _buildHomeScreen() {
    final quickMenus = [
      {'title': 'Servis\nHandphone', 'sub': '5 Tahap Live', 'icon': Icons.build_circle_outlined, 'color': const Color(0xFF2D8CFF)},
      {'title': 'Store\nAksesoris', 'sub': '24 Produk', 'icon': Icons.storefront_outlined, 'color': const Color(0xFFF59E0B)},
      {'title': 'Game &\nMisi Harian', 'sub': 'Bonus Poin', 'icon': Icons.casino_outlined, 'color': const Color(0xFFEF4444)},
      {'title': 'QR Member\nSaya', 'sub': 'Scan Cepat', 'icon': Icons.qr_code_2, 'color': DashTheme.primary},
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        // Header Avatar + Sapaan + Notifikasi
        Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: DashTheme.primarySoft,
              backgroundImage: widget.userPhotoUrl.isNotEmpty ? NetworkImage(widget.userPhotoUrl) : null,
              child: widget.userPhotoUrl.isEmpty ? const Icon(Icons.person, color: DashTheme.primary) : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Selamat Datang', style: TextStyle(fontSize: 12, color: DashTheme.textMuted)),
                  Text(widget.userName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
                ],
              ),
            ),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(12)),
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: 'Kembali',
                icon: const Icon(Icons.notifications_none_rounded, color: DashTheme.primary, size: 22),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Search Bar
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: DashTheme.card,
            borderRadius: BorderRadius.circular(DashTheme.pillRadius),
            border: Border.all(color: DashTheme.border),
          ),
          child: const Row(
            children: [
              Icon(Icons.search, color: DashTheme.primary, size: 22),
              SizedBox(width: 10),
              Text('Cari nota, servis, atau produk...', style: TextStyle(color: DashTheme.textMuted, fontSize: 13.5)),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Section 1: Menu Cepat (Horizontal Cards)
        _sectionHeader('Menu Layanan', onSeeAll: () => setState(() => _navIndex = 1)),
        const SizedBox(height: 12),
        SizedBox(
          height: 142,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: quickMenus.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final m = quickMenus[i];
              final c = m['color'] as Color;
              return GestureDetector(
                onTap: () => setState(() => _navIndex = 1),
                child: Container(
                  width: 112,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DashTheme.card,
                    borderRadius: BorderRadius.circular(DashTheme.cardRadius),
                    border: Border.all(color: DashTheme.border),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(radius: 22, backgroundColor: c.withValues(alpha: 0.12), child: Icon(m['icon'] as IconData, color: c, size: 22)),
                      const SizedBox(height: 10),
                      Text(m['title'] as String, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: DashTheme.textDark, height: 1.2)),
                      const SizedBox(height: 4),
                      Text(m['sub'] as String, style: const TextStyle(fontSize: 11, color: DashTheme.textMuted)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 22),

        // Section 2: Kartu Highlight Berwarna (Persis "My Appointment")
        const Text('Servis Aktif Saya', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => _openDetailSample('Samsung Galaxy A54', 'Status: Diperbaiki • 2S-INV-001'),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DashTheme.primary,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: DashTheme.primary.withValues(alpha: 0.25), blurRadius: 14, offset: const Offset(0, 6))],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.phone_android, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Samsung Galaxy A54', style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('Ganti LCD Original • Diperbaiki', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(children: [Icon(Icons.calendar_today, color: Colors.white70, size: 15), SizedBox(width: 6), Text('29 Nov 2026', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600))]),
                      Row(children: [Icon(Icons.verified_user_outlined, color: Colors.white70, size: 15), SizedBox(width: 6), Text('Garansi 30 Hari', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600))]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),

        // Section 3: Rekomendasi / Promo Store (2 Kolom)
        _sectionHeader('Produk & Promo Unggulan', onSeeAll: () => setState(() => _navIndex = 1)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _promoGridCard('Charger GaN 33W', 'Diskon 15% • Rp 127.500', Icons.battery_charging_full)),
            const SizedBox(width: 12),
            Expanded(child: _promoGridCard('TWS 2S Bass', 'Diskon 25% • Rp 149.250', Icons.headphones)),
          ],
        ),
      ],
    );
  }

  Widget _promoGridCard(String title, String sub, IconData icon) {
    return GestureDetector(
      onTap: () => _openDetailSample(title, sub),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: DashTheme.card, borderRadius: BorderRadius.circular(DashTheme.cardRadius), border: Border.all(color: DashTheme.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 82,
              width: double.infinity,
              decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, size: 36, color: DashTheme.primary),
            ),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: DashTheme.textDark)),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, {VoidCallback? onSeeAll}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        if (onSeeAll != null)
          GestureDetector(
            onTap: onSeeAll,
            child: const Text('Lihat semua >', style: TextStyle(fontSize: 12.5, color: DashTheme.textMuted, fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }

  // ==========================================================================
  // LAYAR 2: KATEGORI GRID 4x2 + LIST PRODUK/TEKNISI (Persis Desain ke-2)
  // ==========================================================================
  Widget _buildCategoriesScreen() {
    final cats = [
      {'label': 'Servis', 'icon': Icons.build_outlined, 'color': Colors.blue},
      {'label': 'LCD', 'icon': Icons.smartphone, 'color': Colors.amber},
      {'label': 'Baterai', 'icon': Icons.battery_charging_full, 'color': Colors.red},
      {'label': 'Charger', 'icon': Icons.electrical_services, 'color': Colors.indigo},
      {'label': 'Audio', 'icon': Icons.headphones, 'color': Colors.teal},
      {'label': 'Voucher', 'icon': Icons.confirmation_number_outlined, 'color': Colors.purple},
      {'label': 'Misi', 'icon': Icons.flag_outlined, 'color': Colors.orange},
      {'label': 'Lainnya', 'icon': Icons.apps, 'color': Colors.green},
    ];

    final items = [
      {'name': 'Kabel Data Fast 65W', 'rating': '4.9 (120 terjual)', 'cat': 'Aksesoris • Rp 52.000', 'icon': Icons.cable},
      {'name': 'Tempered Glass Anti-Spy', 'rating': '4.8 (95 terjual)', 'cat': 'Pelindung • Rp 40.500', 'icon': Icons.security},
      {'name': 'Charger Adapter GaN 33W', 'rating': '4.9 (64 terjual)', 'cat': 'Charger • Rp 127.500', 'icon': Icons.battery_charging_full},
      {'name': 'TWS Earbuds 2S Bass', 'rating': '4.7 (48 terjual)', 'cat': 'Audio • Rp 149.250', 'icon': Icons.headphones},
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const Center(child: Text('Kategori & Katalog', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: DashTheme.textDark))),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cats.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.88),
          itemBuilder: (_, i) {
            final c = cats[i];
            final col = c['color'] as Color;
            return Container(
              decoration: BoxDecoration(color: DashTheme.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: DashTheme.border)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(radius: 18, backgroundColor: col.withValues(alpha: 0.12), child: Icon(c['icon'] as IconData, color: col, size: 19)),
                  const SizedBox(height: 6),
                  Text(c['label'] as String, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: DashTheme.textDark)),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 22),
        const Text('Semua Item', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 12),
        ...items.map((it) => GestureDetector(
              onTap: () => _openDetailSample(it['name'] as String, it['cat'] as String),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: DashTheme.card, borderRadius: BorderRadius.circular(DashTheme.cardRadius), border: Border.all(color: DashTheme.border)),
                child: Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(14)),
                      child: Icon(it['icon'] as IconData, color: DashTheme.primary, size: 30),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(it['name'] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: DashTheme.textDark)),
                          const SizedBox(height: 3),
                          Row(children: [const Icon(Icons.star, color: Colors.amber, size: 15), const SizedBox(width: 4), Text(it['rating'] as String, style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted))]),
                          const SizedBox(height: 3),
                          Text(it['cat'] as String, style: const TextStyle(fontSize: 12, color: DashTheme.primary, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    CircleAvatar(radius: 17, backgroundColor: DashTheme.bg, child: const Icon(Icons.favorite, color: Color(0xFFFF6B6B), size: 17)),
                  ],
                ),
              ),
            )),
      ],
    );
  }

  // ==========================================================================
  // LAYAR 4: JADWAL / TIMELINE PROGRES & CHECK-IN (Persis Desain ke-4)
  // ==========================================================================
  Widget _buildScheduleScreen() {
    final days = [
      {'d': '29', 'w': 'Min'},
      {'d': '30', 'w': 'Sen'},
      {'d': '01', 'w': 'Sel'},
      {'d': '02', 'w': 'Rab'},
      {'d': '03', 'w': 'Kam'},
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Jadwal & Progres', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
            Row(children: const [Icon(Icons.history, color: DashTheme.textDark), SizedBox(width: 12), Icon(Icons.notifications_none, color: DashTheme.textDark)]),
          ],
        ),
        const SizedBox(height: 12),
        const Text('November, 2026', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DashTheme.textDark)),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(days.length, (i) {
            final sel = _selectedDay == i;
            return GestureDetector(
              onTap: () => setState(() => _selectedDay = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 58,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: sel ? DashTheme.primary : DashTheme.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: sel ? DashTheme.primary : DashTheme.border),
                ),
                child: Column(
                  children: [
                    Text(days[i]['d']!, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: sel ? Colors.white : DashTheme.textDark)),
                    Text(days[i]['w']!, style: TextStyle(fontSize: 11.5, color: sel ? Colors.white70 : DashTheme.textMuted)),
                  ],
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 20),
        const Text('Hari Ini', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: DashTheme.textDark)),
        const SizedBox(height: 12),
        _timelineRow('09.00', 'Samsung Galaxy A54', '10.00 - 11.00 WIB', 'Status: Diterima & Pengecekan Awal', true),
        _timelineRow('11.00', 'Pemasangan LCD Original', '11.00 - 12.30 WIB', 'Status: Diperbaiki Teknisi', false),
        const SizedBox(height: 16),
        const Text('Riwayat Lainnya', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: DashTheme.textDark)),
        const SizedBox(height: 12),
        _timelineRow('08.00', 'iPhone 13 • Ganti Baterai', '08.30 - 09.30 WIB', 'Status: Selesai & Siap Diambil', false),
      ],
    );
  }

  Widget _timelineRow(String time, String title, String jam, String note, bool highlightDot) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 46, child: Text(time, style: const TextStyle(fontSize: 12, color: DashTheme.textMuted, fontWeight: FontWeight.w600))),
          Column(
            children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: highlightDot ? DashTheme.primary : DashTheme.textMuted.withValues(alpha: 0.4), shape: BoxShape.circle)),
              Container(width: 2, height: 74, color: DashTheme.primary.withValues(alpha: 0.25)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: () => _openDetailSample(title, note),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: DashTheme.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: DashTheme.border)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(radius: 18, backgroundColor: DashTheme.primarySoft, child: Icon(Icons.phone_android, color: DashTheme.primary, size: 18)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: DashTheme.textDark)),
                              Text(jam, style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(note, style: const TextStyle(fontSize: 12, color: DashTheme.textMuted)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// LAYAR 3: HALAMAN DETAIL (Persis Desain ke-3)
// ============================================================================
class TemplateDetailPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool embedded;

  const TemplateDetailPage({super.key, required this.title, required this.subtitle, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final content = ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            embedded
                ? const SizedBox(width: 36)
                : IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: DashTheme.textDark)),
            const Text('Detail Informasi', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
            const Icon(Icons.favorite, color: Color(0xFFFF6B6B)),
          ],
        ),
        const SizedBox(height: 14),
        // Foto Kiri + Judul + 3 Tombol Ikon Kanan
        Row(
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.smartphone, color: DashTheme.primary, size: 40),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: const TextStyle(fontSize: 12.5, color: DashTheme.textMuted)),
                  const SizedBox(height: 10),
                  Row(children: [_miniBtn(Icons.receipt_long), const SizedBox(width: 8), _miniBtn(Icons.chat), const SizedBox(width: 8), _miniBtn(Icons.qr_code_2)]),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        // 3 Stat Cards Sejajar
        Row(
          children: [
            _statCard(Icons.verified_user, Colors.blue, '30 Hari', 'Garansi'),
            const SizedBox(width: 10),
            _statCard(Icons.build_circle, Colors.pink, 'Diperbaiki', 'Progres'),
            const SizedBox(width: 10),
            _statCard(Icons.star, Colors.amber, '4.9', 'Rating'),
          ],
        ),
        const SizedBox(height: 22),
        const Text('Keterangan', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 6),
        const Text(
          'Ini adalah kerangka halaman detail. Nanti gambar placeholder, warna utama, dan teks di halaman ini bisa dihubungkan langsung ke data Firestore atau diubah sesuai tema 2S Member.',
          style: TextStyle(fontSize: 13, color: DashTheme.textMuted, height: 1.5),
        ),
        const SizedBox(height: 16),
        const Text('Jam Operasional', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 4),
        const Text('Senin - Minggu  •  09:00 - 21:00 WITA', style: TextStyle(fontSize: 13, color: DashTheme.textMuted)),
        const SizedBox(height: 26),
        SizedBox(
          height: 50,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: DashTheme.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tombol Aksi Utama Template ditekan!')));
            },
            child: const Text('Konfirmasi / Lanjutkan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );

    if (embedded) return content;
    return Scaffold(backgroundColor: DashTheme.bg, body: SafeArea(child: content));
  }

  Widget _miniBtn(IconData icon) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: DashTheme.primary, borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: Colors.white, size: 17),
      );

  Widget _statCard(IconData icon, Color c, String val, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: DashTheme.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: DashTheme.border)),
          child: Column(
            children: [
              CircleAvatar(radius: 17, backgroundColor: c.withValues(alpha: 0.12), child: Icon(icon, color: c, size: 18)),
              const SizedBox(height: 8),
              Text(val, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: DashTheme.textDark)),
              Text(label, style: const TextStyle(fontSize: 11, color: DashTheme.textMuted)),
            ],
          ),
        ),
      );
}
// AKHIR FILE dashboard_template.dart
