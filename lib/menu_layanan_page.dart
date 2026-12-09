import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'admin_branches_page.dart';
import 'app_config.dart';
import 'branch_detail_page.dart';
import 'branch_map_page.dart';
import 'data_store.dart';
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

  static List<ServiceMenuItem> get homeFeatured4 => [
        allMenus[0], // Service
        allMenus[6], // Voucher
        allMenus[5], // Store
        allMenus[2], // Peringkat
      ];
}

class ServiceMenuGrid5 extends StatelessWidget {
  final Color primaryColor, cardColor, borderColor, textDark;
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
      {'title': 'Event Check-in Senin–Minggu', 'date': 'Reset Setiap Senin WITA', 'desc': 'Selesaikan streak check-in beruntun Senin sampai Minggu untuk total 310 Member Poin.'},
      {'title': 'Turnamen Spin & Win Akhir Pekan', 'date': 'Setiap Sabtu - Minggu', 'desc': 'Kesempatan menang voucher potongan Store Rp 15.000 & Game Coin gratis.'},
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

// ============================================================================
// HALAMAN CABANG KAMI (SESUAI GAMBAR KIRI)
// ============================================================================
class BranchesTemplatePage extends StatefulWidget {
  final AppDataController? ctrl;
  final Color bgColor, primaryColor, cardColor, borderColor, textDark, textMuted;

  const BranchesTemplatePage({
    super.key,
    this.ctrl,
    this.bgColor = JpColors.creamBg,
    this.primaryColor = JpColors.orange,
    this.cardColor = Colors.white,
    this.borderColor = const Color(0xFFF0DFC2),
    this.textDark = JpColors.navy,
    this.textMuted = JpColors.navyMuted,
  });

  @override
  State<BranchesTemplatePage> createState() => _BranchesTemplatePageState();
}

class _BranchesTemplatePageState extends State<BranchesTemplatePage> {
  final TextEditingController _searchC = TextEditingController();
  String _searchQuery = '';
  String _selectedCity = 'Semua';
  LatLng? _userPt;
  bool _loadingGps = false;

  @override
  void initState() {
    super.initState();
    _tryReadExistingGps();
  }

  @override
  void dispose() {
    _searchC.dispose();
    super.dispose();
  }

  Future<void> _tryReadExistingGps() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium));
        if (mounted) setState(() => _userPt = LatLng(pos.latitude, pos.longitude));
      }
    } catch (_) {}
  }

  List<BranchItem> _resolveBranches() {
    final live = widget.ctrl?.branches.where((b) => b.isActive).toList() ?? [];
    if (live.isNotEmpty) return live;
    return [
      const BranchItem(
        id: 'default_1',
        name: 'Saka Permai',
        address: 'Jl. Saka Permai, Seberang Gg. Rindu No.10, Banjarmasin Selatan',
        phone: AppConfig.businessWaNumber,
        hours: '08.00 - 22.00 WITA',
        latitude: -3.324200,
        longitude: 114.588900,
        city: 'Banjarmasin',
        isMainBranch: true,
        storeArea: '50 m²',
        description: '2S Member Service Saka Permai hadir untuk memberikan layanan service handphone dan komputer dengan cepat, profesional dan bergaransi.',
        sortOrder: 1,
      ),
      const BranchItem(
        id: 'default_2',
        name: 'HKSN',
        address: 'Jl. HKSN No.43 RT.17/RW.12 Bangunan, Banjarmasin Utara',
        phone: AppConfig.businessWaNumber,
        hours: '08.00 - 22.00 WITA',
        latitude: -3.298500,
        longitude: 114.591200,
        city: 'Banjarmasin',
        isMainBranch: false,
        storeArea: '45 m²',
        description: '2S Member Cabang HKSN melayani pergantian LCD, baterai, software, dan perbaikan mesin bergaransi.',
        sortOrder: 2,
      ),
      const BranchItem(
        id: 'default_3',
        name: 'Berangas Barat',
        address: 'Jl. Berangas Barat, Alalak, Barito Kuala',
        phone: AppConfig.businessWaNumber,
        hours: '08.30 - 21.30 WITA',
        latitude: -3.279800,
        longitude: 114.575600,
        city: 'Barito Kuala',
        isMainBranch: false,
        storeArea: '40 m²',
        description: '2S Member Berangas Barat siap melayani konsultasi kerusakan dan service cepat untuk seluruh warga Alalak dan sekitarnya.',
        sortOrder: 3,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.ctrl != null && widget.ctrl!.isAdminMode && widget.ctrl!.canUseAdmin;

    Widget buildBody() {
      final allList = _resolveBranches();

      // KUMPULKAN DAFTAR KOTA SECARA DINAMIS
      final cities = {'Semua', ...allList.map((b) => b.city).where((c) => c.isNotEmpty)};

      // FILTER BERDASARKAN KOTA & PENCARIAN
      final filtered = allList.where((b) {
        if (_selectedCity != 'Semua' && b.city.toLowerCase() != _selectedCity.toLowerCase()) {
          return false;
        }
        if (_searchQuery.isNotEmpty) {
          final q = _searchQuery.toLowerCase();
          return b.name.toLowerCase().contains(q) || b.address.toLowerCase().contains(q) || b.city.toLowerCase().contains(q);
        }
        return true;
      }).toList();

      // URUTKAN BERDASARKAN JARAK GPS JIKA ADA
      if (_userPt != null) {
        const distCalc = Distance();
        filtered.sort((a, b) {
          final da = distCalc.as(LengthUnit.Meter, _userPt!, LatLng(a.latitude, a.longitude));
          final db = distCalc.as(LengthUnit.Meter, _userPt!, LatLng(b.latitude, b.longitude));
          return da.compareTo(db);
        });
      }

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          // HEADER JUDUL DENGAN LOGO SAKURA
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on, color: Color(0xFFD97706), size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('Cabang Kami', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: JpColors.navy)),
                    SizedBox(height: 2),
                    Text('Temukan lokasi toko 2S Member terdekat di kotamu', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // SEARCH BAR "Cari cabang..."
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFEBDCCB), width: 1.2),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 2)),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.search, color: JpColors.navyMuted, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchC,
                    onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                    style: const TextStyle(fontSize: 13, color: JpColors.navy),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Cari cabang...',
                      hintStyle: TextStyle(fontSize: 12.5, color: JpColors.navyMuted),
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () {
                      _searchC.clear();
                      setState(() => _searchQuery = '');
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // FILTER PILLS (Semua, Banjarmasin, Barito Kuala, dll.)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: cities.map((city) {
                final sel = _selectedCity == city;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedCity = city),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFFE68900) : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: sel ? const Color(0xFFE68900) : const Color(0xFFEBDCCB), width: 1.2),
                        boxShadow: sel ? [BoxShadow(color: const Color(0xFFE68900).withValues(alpha: 0.3), blurRadius: 6, offset: const Offset(0, 2))] : null,
                      ),
                      child: Text(
                        city,
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: sel ? Colors.white : JpColors.navy),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          // LIST KARTU CABANG (SESUAI GAMBAR KIRI)
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFF0DFC2))),
              child: const Center(child: Text('Cabang tidak ditemukan.', style: TextStyle(color: JpColors.navyMuted, fontWeight: FontWeight.bold))),
            )
          else
            ...filtered.map((b) => _branchCard(b)),
        ],
      );
    }

    return Scaffold(
      backgroundColor: JpColors.creamBg,
      appBar: AppBar(
        backgroundColor: JpColors.creamLight,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy),
          onPressed: () => Navigator.pop(context),
        ),
        title: const TwoSMemberLogo(scale: 0.58),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Ke Beranda',
            icon: const Icon(Icons.home_outlined, color: JpColors.navy, size: 22),
            onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
          ),
          if (isAdmin)
            IconButton(
              tooltip: 'Kelola Cabang Admin',
              icon: const Icon(Icons.edit_location_alt, color: JpColors.orange),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminBranchesPage(ctrl: widget.ctrl!))),
            ),
        ],
      ),
      body: JpBackdrop(
        topFuji: true,
        bottomFuji: true,
        child: widget.ctrl != null ? ListenableBuilder(listenable: widget.ctrl!, builder: (_, __) => buildBody()) : buildBody(),
      ),
    );
  }

  Widget _branchCard(BranchItem b) {
    final distMeters = _userPt != null
        ? const Distance().as(LengthUnit.Meter, _userPt!, LatLng(b.latitude, b.longitude)).toDouble()
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF0DFC2), width: 1.3),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => BranchDetailPage(branch: b, ctrl: widget.ctrl)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // FOTO TOKO THUMBNAIL
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 78,
                  height: 78,
                  color: const Color(0xFF162238),
                  child: b.photoUrl.isNotEmpty
                      ? Image.network(
                          b.photoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.storefront, color: JpColors.gold, size: 34)),
                        )
                      : const Center(child: Icon(Icons.storefront, color: JpColors.gold, size: 34)),
                ),
              ),
              const SizedBox(width: 12),

              // INFO CABANG
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.storefront, size: 16, color: Color(0xFFD97706)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            b.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy),
                          ),
                        ),
                        if (b.isMainBranch)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFFF9800)]),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.star, size: 10, color: JpColors.navy),
                                SizedBox(width: 2),
                                Text('Utama', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.location_on, size: 13, color: Color(0xFFD97706)),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            b.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: JpColors.navy, height: 1.25),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // BADGE JARAK
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4DC),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.directions_car, size: 12, color: Color(0xFFD97706)),
                          const SizedBox(width: 4),
                          Text(
                            distMeters != null ? '± ${formatDistanceLabel(distMeters)}' : '± Lokasi Toko',
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFFB45309)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // TOMBOL ORANYE BULAT PANAH KANAN
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [Color(0xFFFFB300), Color(0xFFFF7A00)]),
                  boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
                ),
                child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
