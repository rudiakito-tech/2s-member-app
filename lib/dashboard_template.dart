import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'affiliate_page.dart';
import 'app_config.dart';
import 'auth_page.dart';
import 'cloudinary_service.dart';
import 'create_nota_page.dart';
import 'data_store.dart';
import 'menu_layanan_page.dart';
import 'promo_page.dart';
import 'qr_member_widgets.dart';
import 'service_detail_page.dart';
import 'service_history_page.dart';
import 'service_progress_page.dart';
import 'splash_admin_page.dart';

// ============================================================================
// PUSAT WARNA & BENTUK (GANTI WARNA UTAMA APLIKASI DI SINI KAPAN SAJA)
// ============================================================================
class DashTheme {
  static const Color bg = Color(0xFFF7F9FC);
  static const Color card = Colors.white;
  static const Color primary = Color(0xFF3D9680);
  static const Color primarySoft = Color(0xFFE7F4F1);
  static const Color textDark = Color(0xFF1A2138);
  static const Color textMuted = Color(0xFF8C96A8);
  static const Color border = Color(0xFFEDF1F7);
  static const double cardRadius = 18.0;
  static const double pillRadius = 14.0;
}

Future<void> sendServiceNotaWa(AppDataController ctrl, ServiceOrder s) async {
  if (s.customerPhone.startsWith('TEMP-')) return;
  final phone = ctrl.normalizePhone(s.customerPhone);
  if (phone.length < 9) return;
  final claimLine = (!s.claimUsed && s.claimCode.isNotEmpty) ? '\nKode Klaim: ${s.claimCode}' : '';
  final text = '*e-Nota 2S Service Handphone*\nNo. Nota: ${s.invoiceNo}\nTgl/Jam: ${ctrl.formatDateTime(s.createdAt)}\nPelanggan: ${s.customerName.isEmpty ? "-" : s.customerName}\nUnit: ${s.fullDeviceName}\nKerusakan: ${s.complaint}\nPerbaikan: ${s.replacedPart}\nStatus: ${s.status}\nGaransi: ${s.warrantyDays} Hr\nHarga: ${ctrl.formatRupiah(s.totalCost)}\nBayar: ${s.paymentStatus} (Masuk: ${ctrl.formatRupiah(s.paidAmount)}, Sisa: ${ctrl.formatRupiah(s.remainingPayment)})$claimLine';
  await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
}

class MainDashboardShell extends StatefulWidget {
  final AppDataController ctrl;
  const MainDashboardShell({super.key, required this.ctrl});
  @override
  State<MainDashboardShell> createState() => _MainDashboardShellState();
}

class _MainDashboardShellState extends State<MainDashboardShell> {
  int _navIndex = 0;
  String _selectedCategory = 'Semua';
  String _searchQuery = '', _storeQuery = '';
  double _spinTurns = 0;
  bool _uploadingAvatar = false, _emailSent = false;
  final _searchC = TextEditingController(), _storeSearchC = TextEditingController(), _emailC = TextEditingController(), _emailPassC = TextEditingController();

  @override
  void dispose() {
    _searchC.dispose();
    _storeSearchC.dispose();
    _emailC.dispose();
    _emailPassC.dispose();
    super.dispose();
  }

  BoxDecoration _cardDeco({Color? color, Color? border, double r = DashTheme.cardRadius}) => BoxDecoration(
        color: color ?? DashTheme.card,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: border ?? DashTheme.border),
      );

  void _openAuth({int tab = 0}) => Navigator.push(context, MaterialPageRoute(builder: (_) => AuthPage(ctrl: widget.ctrl, initialTab: tab)));

  void _promptLogin(String action) => showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Login atau Daftar Dulu'),
          content: Text('Untuk $action, silakan Login atau Daftar akun 2S Member terlebih dahulu.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Nanti')),
            OutlinedButton(onPressed: () { Navigator.pop(ctx); _openAuth(tab: 1); }, child: const Text('Daftar')),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: () { Navigator.pop(ctx); _openAuth(tab: 0); }, child: const Text('Login')),
          ],
        ),
      );

  void _openCreateNota({String? initialQr}) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CreateNotaPage(ctrl: widget.ctrl, initialQrRaw: initialQr, onSendWa: (s) => sendServiceNotaWa(widget.ctrl, s))),
      );

  Future<void> _scanAndOpenNota() async {
    final raw = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const QrScannerPage()));
    if (mounted && raw != null) _openCreateNota(initialQr: raw);
  }

  void _onCenterPlusTap() {
    if (widget.ctrl.isGuest) return _promptLogin('mengakses fitur member');
    if (widget.ctrl.isAdminMode && widget.ctrl.canUseAdmin) {
      showModalBottomSheet(
        context: context,
        builder: (ctx) => SafeArea(
          child: Wrap(children: [
            ListTile(leading: const Icon(Icons.qr_code_scanner, color: DashTheme.primary), title: const Text('Scan QR Member & Buat Nota'), onTap: () { Navigator.pop(ctx); _scanAndOpenNota(); }),
            ListTile(leading: const Icon(Icons.receipt_long, color: DashTheme.primary), title: const Text('Buat Nota Servis Manual'), onTap: () { Navigator.pop(ctx); _openCreateNota(); }),
          ]),
        ),
      );
    } else {
      showMemberQrDialog(context, widget.ctrl.currentUser!);
    }
  }

  void _openProgress(ServiceOrder s) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => widget.ctrl.isAdminMode && widget.ctrl.canUseAdmin
              ? ServiceProgressPage(ctrl: widget.ctrl, order: s, isAdmin: true)
              : ServiceDetailPage(ctrl: widget.ctrl, order: s),
        ),
      );

  Future<void> _openHelpAndComplaintsWa() async {
    final u = widget.ctrl.currentUser;
    final info = u != null ? ' (Member: ${u.name} - ${u.phone})' : '';
    final text = 'Halo Admin Bantuan & Aduan 2S Service HP$info, saya ingin bertanya atau menyampaikan aduan terkait layanan/aplikasi 2S Member.';
    await launchUrl(Uri.parse('https://wa.me/${AppConfig.businessWaNumber}?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  }

  Future<void> _handleMenuTap(String id) async {
    if (id == 'lainnya') {
      final picked = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const AllServicesMenuPage(bgColor: DashTheme.bg, primaryColor: DashTheme.primary, cardColor: DashTheme.card, borderColor: DashTheme.border, textDark: DashTheme.textDark, textMuted: DashTheme.textMuted)));
      if (mounted && picked != null) await _handleMenuTap(picked);
      return;
    }
    if (id == 'service') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceHistoryPage(ctrl: widget.ctrl)));
      return;
    }
    if (id == 'checkin_misi') return setState(() => _navIndex = 2);
    if (id == 'lokasi') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const BranchesTemplatePage(bgColor: DashTheme.bg, primaryColor: DashTheme.primary, cardColor: DashTheme.card, borderColor: DashTheme.border, textDark: DashTheme.textDark, textMuted: DashTheme.textMuted)));
    } else if (id == 'affiliasi') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: widget.ctrl)));
    } else if (id == 'mini_game') {
      setState(() { _selectedCategory = 'Game'; _navIndex = 1; });
    } else if (id == 'store') {
      setState(() { _selectedCategory = 'Semua'; _navIndex = 1; });
    } else if (id == 'voucher') {
      setState(() { _selectedCategory = 'Voucher'; _navIndex = 1; });
    } else if (id == 'peringkat') {
      _showLeaderboardSheet();
    } else if (id == 'point_saya') {
      _showMyPointsSheet();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [_buildHomeScreen(), _buildCategoriesScreen(), _buildScheduleScreen(), _buildProfileScreen()];
    return Scaffold(
      backgroundColor: DashTheme.bg,
      body: SafeArea(child: screens[_navIndex]),
      bottomNavigationBar: Container(
        height: 70,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: DashTheme.card, border: const Border(top: BorderSide(color: DashTheme.border)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, -3))]),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _navItem(Icons.home_outlined, Icons.home, 0),
          _navItem(Icons.grid_view_outlined, Icons.grid_view_rounded, 1),
          GestureDetector(
            onTap: _onCenterPlusTap,
            child: Container(
              width: 48, height: 48,
              decoration: BoxDecoration(color: DashTheme.primary, shape: BoxShape.circle, boxShadow: [BoxShadow(color: DashTheme.primary.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))]),
              child: Icon(widget.ctrl.isAdminMode ? Icons.qr_code_scanner : Icons.add, color: Colors.white, size: 25),
            ),
          ),
          _navItem(Icons.calendar_today_outlined, Icons.calendar_month, 2),
          _navItem(Icons.person_outline, Icons.person, 3),
        ]),
      ),
    );
  }

  Widget _navItem(IconData icon, IconData activeIcon, int index) {
    final active = _navIndex == index;
    return IconButton(onPressed: () => setState(() => _navIndex = index), icon: Icon(active ? activeIcon : icon, color: active ? DashTheme.primary : DashTheme.textMuted, size: 24));
  }

  Widget _buildHomeScreen() {
    final ctrl = widget.ctrl;
    final u = ctrl.currentUser;
    final visible = ctrl.isGuest ? <ServiceOrder>[] : (ctrl.isAdminMode ? ctrl.services : ctrl.services.where((s) => s.customerPhone == u!.phone).toList());
    final filteredServices = _searchQuery.isEmpty
        ? visible
        : visible.where((s) => s.id.toLowerCase().contains(_searchQuery) || s.fullDeviceName.toLowerCase().contains(_searchQuery) || s.invoiceNo.toLowerCase().contains(_searchQuery) || s.customerName.toLowerCase().contains(_searchQuery) || s.customerPhone.toLowerCase().contains(_searchQuery) || s.replacedPart.toLowerCase().contains(_searchQuery)).toList();

    final matchingProds = _searchQuery.isEmpty
        ? ctrl.products.take(2).toList()
        : ctrl.products.where((p) => p.name.toLowerCase().contains(_searchQuery) || p.category.toLowerCase().contains(_searchQuery)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        Row(children: [
          CircleAvatar(radius: 22, backgroundColor: DashTheme.primarySoft, backgroundImage: (u?.photoUrl ?? '').isNotEmpty ? NetworkImage(u!.photoUrl) : null, child: (u?.photoUrl ?? '').isEmpty ? const Icon(Icons.person, color: DashTheme.primary) : null),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u == null ? 'Mode Tamu • 2S Service' : '${u.tier} • ${u.points} Poin', style: const TextStyle(fontSize: 12, color: DashTheme.primary, fontWeight: FontWeight.w700)),
            Text(u?.name ?? 'Pengunjung 2S', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
          ])),
          if (ctrl.isGuest)
            FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: () => _openAuth(tab: 0), child: const Text('Login'))
          else if (ctrl.canUseAdmin)
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (ctrl.isAdminMode) IconButton(tooltip: 'Kelola Splash', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SplashAdminPage(ctrl: ctrl))), icon: const Icon(Icons.wallpaper, color: DashTheme.primary, size: 22)),
              Switch(activeColor: DashTheme.primary, value: ctrl.isAdminMode, onChanged: (v) => setState(() => ctrl.isAdminMode = v)),
            ])
          else
            Container(width: 40, height: 40, decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(12)), child: IconButton(onPressed: () => showMemberQrDialog(context, u!), icon: const Icon(Icons.qr_code_2, color: DashTheme.primary, size: 22))),
        ]),
        const SizedBox(height: 14),
        Container(
          height: 46, padding: const EdgeInsets.symmetric(horizontal: 12), decoration: _cardDeco(r: DashTheme.pillRadius),
          child: TextField(
            controller: _searchC,
            onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
            decoration: InputDecoration(
              border: InputBorder.none,
              icon: const Icon(Icons.search, color: DashTheme.primary),
              hintText: 'Cari servis, no. nota, produk, atau HP...',
              hintStyle: const TextStyle(color: DashTheme.textMuted, fontSize: 13),
              suffixIcon: _searchQuery.isNotEmpty ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _searchC.clear(); setState(() => _searchQuery = ''); }) : null,
            ),
          ),
        ),
        const SizedBox(height: 16),

        if (_searchQuery.isEmpty) ...[
          HomePromoCarousel(ctrl: ctrl, primaryColor: DashTheme.primary, textDark: DashTheme.textDark, textMuted: DashTheme.textMuted, onNavigateInternal: _handleMenuTap),
          const SizedBox(height: 18),
          _sectionHeader('Menu Layanan', onSeeAll: () => _handleMenuTap('lainnya')),
          const SizedBox(height: 12),
          ServiceMenuGrid5(primaryColor: DashTheme.primary, cardColor: DashTheme.card, borderColor: DashTheme.border, textDark: DashTheme.textDark, onSelectMenu: _handleMenuTap),
          const SizedBox(height: 16),
        ],

        if (ctrl.isAdminMode && ctrl.canUseAdmin && _searchQuery.isEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _cardDeco(color: Colors.amber.withValues(alpha: 0.14), border: Colors.amber.withValues(alpha: 0.5)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Rekap Kas Servis (Kasir)', style: TextStyle(fontWeight: FontWeight.w800, color: DashTheme.textDark)),
                TextButton.icon(onPressed: _openCreateNota, icon: const Icon(Icons.add, size: 17), label: const Text('Buat Nota')),
              ]),
              Text('Masuk Kas: ${ctrl.formatRupiah(ctrl.totalCashInFromCustomers)} • Sparepart Kas: ${ctrl.formatRupiah(ctrl.totalSparepartFromCash)}', style: const TextStyle(fontSize: 12)),
              Text('TF Owner: ${ctrl.formatRupiah(ctrl.totalSparepartFromOwner)} • Bersih Kas: ${ctrl.formatRupiah(ctrl.netStoreCash)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: DashTheme.primary)),
            ]),
          ),
          const SizedBox(height: 16),
        ],

        Text(ctrl.isGuest ? 'Gabung Member 2S' : (_searchQuery.isNotEmpty ? 'Hasil Pencarian Servis (${filteredServices.length})' : 'Servis & Nota Saya'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 10),
        if (ctrl.isGuest && _searchQuery.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: DashTheme.primary, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Bonus +150 Poin Member Baru!', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Login atau daftar untuk cek progres servis Before/After, e-Nota, garansi, & tukar poin.', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: DashTheme.primary), onPressed: () => _openAuth(tab: 0), child: const Text('Login', style: TextStyle(fontWeight: FontWeight.bold)))),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white)), onPressed: () => _openAuth(tab: 1), child: const Text('Daftar'))),
              ]),
            ]),
          )
        else if (filteredServices.isEmpty)
          Container(padding: const EdgeInsets.all(16), decoration: _cardDeco(), child: Text(_searchQuery.isEmpty ? 'Belum ada transaksi servis untuk nomor WA Anda.' : 'Tidak ada servis yang cocok dengan "$_searchQuery".', style: const TextStyle(color: DashTheme.textMuted)))
        else ...[
          _featuredServiceCard(filteredServices.first),
          if (filteredServices.length > 1) ...[const SizedBox(height: 12), ...filteredServices.skip(1).map(_miniServiceCard)],
        ],

        if (matchingProds.isNotEmpty) ...[
          const SizedBox(height: 20),
          _sectionHeader(_searchQuery.isNotEmpty ? 'Hasil Pencarian Store (${matchingProds.length})' : 'Produk Unggulan Store', onSeeAll: () => setState(() { _selectedCategory = 'Semua'; _navIndex = 1; })),
          const SizedBox(height: 10),
          Row(children: matchingProds.take(2).map((p) => Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: p == matchingProds.first ? 6 : 0, left: p == matchingProds.first ? 0 : 6),
              child: GestureDetector(
                onTap: () => ctrl.isGuest ? _promptLogin('membeli produk Store') : _showCheckoutDialog(p),
                child: Container(
                  padding: const EdgeInsets.all(10), decoration: _cardDeco(),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(height: 80, width: double.infinity, decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(12)), child: p.photoUrl.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(p.photoUrl, fit: BoxFit.cover)) : const Icon(Icons.shopping_bag, size: 34, color: DashTheme.primary)),
                    const SizedBox(height: 8),
                    Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: DashTheme.textDark)),
                    Text(ctrl.formatRupiah(p.finalPrice), style: const TextStyle(fontSize: 12, color: DashTheme.primary, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          )).toList()),
        ],
      ],
    );
  }

  Widget _featuredServiceCard(ServiceOrder s) {
    final ctrl = widget.ctrl;
    final isDone = s.status.toLowerCase() == 'selesai' || s.status.toLowerCase() == 'diambil';
    final isCancelled = s.status.toLowerCase() == 'dibatalkan';
    final wEnd = (s.completedAt ?? s.createdAt).add(Duration(days: s.warrantyDays));
    return GestureDetector(
      onTap: () => _openProgress(s),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: DashTheme.primary, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: DashTheme.primary.withValues(alpha: 0.25), blurRadius: 14, offset: const Offset(0, 6))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(14)), child: s.beforePhotoUrl.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(s.beforePhotoUrl, fit: BoxFit.cover)) : const Icon(Icons.phone_android, color: Colors.white, size: 26)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.fullDeviceName, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800)),
              Text('${s.id} • ${s.status} • ${s.paymentStatus}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ])),
            const Icon(Icons.chevron_right, color: Colors.white),
          ]),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(ctrl.formatRupiah(s.totalCost), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
              Text(s.warrantyDays > 0 && !isCancelled ? 'Garansi ${s.warrantyDays} Hari' : 'Non-Garansi', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (s.warrantyDays > 0 && !isCancelled) ...[
            const SizedBox(height: 8),
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)), child: WarrantyCountdownBadge(endDate: wEnd, isServiceDone: isDone, compact: true)),
          ],
          if (ctrl.isAdminMode) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              if (!s.customerPhone.startsWith('TEMP-')) ActionChip(avatar: const Icon(Icons.chat, size: 15, color: Colors.green), label: const Text('Kirim WA', style: TextStyle(fontSize: 11)), onPressed: () => sendServiceNotaWa(ctrl, s)),
              ActionChip(avatar: const Icon(Icons.edit, size: 15), label: const Text('Edit HP', style: TextStyle(fontSize: 11)), onPressed: () => _showEditPhoneDialog(s)),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _miniServiceCard(ServiceOrder s) => Container(
        margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: _cardDeco(),
        child: ListTile(
          contentPadding: EdgeInsets.zero, onTap: () => _openProgress(s),
          leading: const CircleAvatar(backgroundColor: DashTheme.primarySoft, child: Icon(Icons.build_circle, color: DashTheme.primary)),
          title: Text('${s.fullDeviceName} (${s.status})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          subtitle: Text('${s.id} • ${widget.ctrl.formatRupiah(s.totalCost)} • ${s.paymentStatus}', style: const TextStyle(fontSize: 12, color: DashTheme.textMuted)),
          trailing: const Icon(Icons.chevron_right, color: DashTheme.textMuted),
        ),
      );

  Widget _buildCategoriesScreen() {
    final ctrl = widget.ctrl;
    final cats = [
      {'label': 'Semua', 'icon': Icons.apps, 'color': DashTheme.primary},
      {'label': 'Aksesoris', 'icon': Icons.cable, 'color': Colors.blue},
      {'label': 'Charger', 'icon': Icons.battery_charging_full, 'color': Colors.orange},
      {'label': 'Audio', 'icon': Icons.headphones, 'color': Colors.teal},
      {'label': 'Pelindung', 'icon': Icons.security, 'color': Colors.indigo},
      {'label': 'Voucher', 'icon': Icons.confirmation_number_outlined, 'color': Colors.purple},
      {'label': 'Misi', 'icon': Icons.flag_outlined, 'color': Colors.amber},
      {'label': 'Game', 'icon': Icons.casino_outlined, 'color': Colors.red},
    ];
    final byCat = _selectedCategory == 'Semua' ? ctrl.products : ctrl.products.where((p) => p.category.toLowerCase() == _selectedCategory.toLowerCase()).toList();
    final filteredProds = _storeQuery.isEmpty ? byCat : byCat.where((p) => p.name.toLowerCase().contains(_storeQuery) || p.category.toLowerCase().contains(_storeQuery)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Kategori & Store', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
          if (ctrl.isAdminMode && ctrl.canUseAdmin)
            Row(children: [
              IconButton(tooltip: 'Tambah Produk', onPressed: _showAddProductDialog, icon: const Icon(Icons.add_box, color: DashTheme.primary)),
              IconButton(tooltip: 'Buat Voucher', onPressed: _showAddVoucherDialog, icon: const Icon(Icons.confirmation_number, color: Colors.orange)),
            ]),
        ]),
        const SizedBox(height: 10),
        // SEARCH BAR REAL-TIME STORE
        Container(
          height: 44, padding: const EdgeInsets.symmetric(horizontal: 12), decoration: _cardDeco(r: DashTheme.pillRadius),
          child: TextField(
            controller: _storeSearchC,
            onChanged: (v) => setState(() => _storeQuery = v.trim().toLowerCase()),
            decoration: InputDecoration(
              border: InputBorder.none,
              icon: const Icon(Icons.search, color: DashTheme.primary, size: 20),
              hintText: 'Cari produk, aksesoris, atau voucher...',
              hintStyle: const TextStyle(color: DashTheme.textMuted, fontSize: 13),
              suffixIcon: _storeQuery.isNotEmpty ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _storeSearchC.clear(); setState(() => _storeQuery = ''); }) : null,
            ),
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: cats.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.88),
          itemBuilder: (_, i) {
            final c = cats[i], label = c['label'] as String, col = c['color'] as Color, sel = _selectedCategory == label;
            return GestureDetector(
              onTap: () => setState(() => _selectedCategory = label),
              child: Container(
                decoration: _cardDeco(color: sel ? DashTheme.primarySoft : DashTheme.card, border: sel ? DashTheme.primary : DashTheme.border, r: 16),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  CircleAvatar(radius: 17, backgroundColor: col.withValues(alpha: 0.13), child: Icon(c['icon'] as IconData, color: col, size: 18)),
                  const SizedBox(height: 6),
                  Text(label, style: TextStyle(fontSize: 11.5, fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: DashTheme.textDark)),
                ]),
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        if (_selectedCategory == 'Game') _buildSpinGameCard()
        else if (_selectedCategory == 'Misi') _buildMissionsList()
        else if (_selectedCategory == 'Voucher') ...[
          const Text('Voucher Promo Aktif', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
          const SizedBox(height: 10),
          if (ctrl.extraStoreDiscount > 0) Card(color: Colors.amber.withValues(alpha: 0.2), child: ListTile(leading: const Icon(Icons.local_offer, color: Colors.orange), title: Text('Hadiah Spin Aktif: -${ctrl.formatRupiah(ctrl.extraStoreDiscount)}'))),
          ...ctrl.vouchers.where((v) => v.isActive && (_storeQuery.isEmpty || v.code.toLowerCase().contains(_storeQuery))).map((v) => Card(child: ListTile(leading: const Icon(Icons.confirmation_number, color: DashTheme.primary), title: Text(v.code, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Potongan ${ctrl.formatRupiah(v.discountAmount)} • Min. ${ctrl.formatRupiah(v.minSpend)}')))),
        ] else ...[
          Text('Katalog $_selectedCategory (${filteredProds.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
          const SizedBox(height: 10),
          if (filteredProds.isEmpty)
            Container(padding: const EdgeInsets.all(16), decoration: _cardDeco(), child: const Text('Produk tidak ditemukan.', style: TextStyle(color: DashTheme.textMuted)))
          else
            ...filteredProds.map((p) => Container(
                  margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(12), decoration: _cardDeco(),
                  child: Row(children: [
                    Container(width: 60, height: 60, decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(14)), child: p.photoUrl.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(p.photoUrl, fit: BoxFit.cover)) : const Icon(Icons.shopping_bag, color: DashTheme.primary, size: 28)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: DashTheme.textDark)),
                      Text('${p.category} • Diskon ${p.discountPercent}% • Stok ${p.stock}', style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted)),
                      Text(ctrl.formatRupiah(p.finalPrice), style: const TextStyle(fontSize: 13.5, color: DashTheme.primary, fontWeight: FontWeight.w800)),
                    ])),
                    ctrl.isAdminMode
                        ? IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => ctrl.deleteProduct(p.id))
                        : FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: p.stock <= 0 ? null : () => ctrl.isGuest ? _promptLogin('membeli produk') : _showCheckoutDialog(p), child: Text(p.stock <= 0 ? 'Habis' : 'Beli')),
                  ]),
                )),
          if (!ctrl.isGuest && ctrl.storeOrders.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(ctrl.isAdminMode ? 'Pesanan Masuk (Kasir)' : 'Pesanan Saya', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            ...(ctrl.isAdminMode ? ctrl.storeOrders : ctrl.storeOrders.where((o) => o.customerPhone == ctrl.currentUser?.phone)).map((o) => Card(
                  child: ListTile(
                    title: Text('${o.orderNo} • ${o.productName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text('${o.customerName} • ${ctrl.formatRupiah(o.finalTotal)} (${o.deliveryType})', style: const TextStyle(fontSize: 12)),
                    trailing: ctrl.isAdminMode
                        ? DropdownButton<String>(value: o.status, items: ['Menunggu', 'Diproses', 'Siap Diambil', 'Selesai'].map((st) => DropdownMenuItem(value: st, child: Text(st))).toList(), onChanged: (v) { if (v != null) ctrl.updateStoreOrderStatus(o, v); })
                        : Chip(label: Text(o.status, style: const TextStyle(fontSize: 11))),
                  ),
                )),
          ],
        ],
      ],
    );
  }

  Widget _buildSpinGameCard() {
    final ctrl = widget.ctrl;
    return Container(
      padding: const EdgeInsets.all(18), decoration: _cardDeco(),
      child: Column(children: [
        const Text('Mini Game: Spin & Win 2S', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 14),
        AnimatedRotation(turns: _spinTurns, duration: const Duration(seconds: 2), curve: Curves.easeOutCubic, child: const CircleAvatar(radius: 50, backgroundColor: Colors.amber, child: Icon(Icons.casino, size: 52, color: Colors.deepOrange))),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: DashTheme.primary),
          onPressed: () async {
            if (ctrl.isGuest) return _promptLogin('memutar Mini Game');
            setState(() => _spinTurns += 3 + Random().nextDouble());
            await Future.delayed(const Duration(seconds: 2));
            final res = await ctrl.spinWheelReward();
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res)));
          },
          child: Text(ctrl.canSpinFreeToday() || ctrl.isGuest ? 'Putar GRATIS Hari Ini!' : 'Putar Lagi (20 Poin)'),
        ),
      ]),
    );
  }

  Widget _buildMissionsList() {
    final ctrl = widget.ctrl;
    final defs = [
      {'id': 'm_email', 'title': 'Verifikasi Email Resmi', 'desc': 'Verifikasi email di Profil', 'pts': 100},
      {'id': 'm_checkin', 'title': 'Check-in Hari Ini', 'desc': 'Klaim check-in harian (reset tiap hari)', 'pts': 30},
      {'id': 'm_spin', 'title': 'Putar Spin Wheel', 'desc': 'Mainkan mini game hari ini', 'pts': 25},
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Misi Harian Berhadiah Poin', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
      const SizedBox(height: 10),
      ...defs.map((m) {
        final id = m['id'] as String, pts = m['pts'] as int, title = m['title'] as String;
        final claimed = ctrl.isMissionClaimed(id), completed = ctrl.isMissionCompleted(id);
        return Card(child: ListTile(
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('${m['desc']} (+$pts pts)'),
          trailing: claimed ? const Chip(label: Text('Selesai')) : FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: ctrl.isGuest ? () => _promptLogin('klaim Misi') : (completed ? () => ctrl.claimMission(id, pts, title) : null), child: Text(completed ? 'Klaim' : 'Belum')),
        ));
      }),
    ]);
  }

  Widget _buildScheduleScreen() {
    final ctrl = widget.ctrl;
    final u = ctrl.currentUser;
    final streak = u?.checkInStreak ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const Text('Check-in, Misi & Timeline', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: List.generate(7, (i) {
          final active = (i + 1) <= streak;
          return Container(
            width: 42, padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: _cardDeco(color: active ? DashTheme.primary : DashTheme.card, border: active ? DashTheme.primary : DashTheme.border, r: 12),
            child: Column(children: [Text('H${i + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: active ? Colors.white : DashTheme.textDark)), Icon(active ? Icons.check_circle : Icons.circle_outlined, size: 14, color: active ? Colors.white : DashTheme.textMuted)]),
          );
        })),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: DashTheme.primary),
          onPressed: ctrl.isGuest ? () => _promptLogin('check-in harian') : (ctrl.canCheckInToday() ? () async { final pts = await ctrl.performDailyCheckIn(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Check-in sukses! +$pts Poin'))); } : null),
          icon: const Icon(Icons.calendar_today, size: 18),
          label: Text(ctrl.isGuest ? 'Login untuk Check-in' : (ctrl.canCheckInToday() ? 'Klaim Check-in Hari Ini' : 'Sudah Check-in Hari Ini')),
        ),
        const SizedBox(height: 18),
        _buildMissionsList(),
        const SizedBox(height: 18),
        const Text('Timeline Servis & Riwayat Poin', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 12),
        if (ctrl.isGuest) const Text('Silakan login untuk melihat timeline servis & riwayat poin Anda.', style: TextStyle(color: DashTheme.textMuted))
        else ...[
          ...ctrl.services.where((s) => ctrl.isAdminMode || s.customerPhone == u!.phone).take(5).map((s) => _timelineRow(ctrl.formatDateTime(s.createdAt).split('•').first.trim(), s.fullDeviceName, '${s.id} • ${s.status}', s.complaint, true, () => _openProgress(s))),
          ...ctrl.pointHistories.take(8).map((h) => _timelineRow(ctrl.formatDateTime(h.date).split('•').first.trim(), h.title, '${h.amount >= 0 ? "+" : ""}${h.amount} Poin', 'Riwayat Poin 2S', false, null)),
        ],
      ],
    );
  }

  Widget _timelineRow(String date, String title, String sub, String note, bool highlight, VoidCallback? onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 58, child: Text(date, style: const TextStyle(fontSize: 11, color: DashTheme.textMuted, fontWeight: FontWeight.w600))),
          Column(children: [Container(width: 10, height: 10, decoration: BoxDecoration(color: highlight ? DashTheme.primary : DashTheme.textMuted.withValues(alpha: 0.4), shape: BoxShape.circle)), Container(width: 2, height: 56, color: DashTheme.primary.withValues(alpha: 0.25))]),
          const SizedBox(width: 10),
          Expanded(child: GestureDetector(onTap: onTap, child: Container(padding: const EdgeInsets.all(12), decoration: _cardDeco(r: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: DashTheme.textDark)), Text(sub, style: const TextStyle(fontSize: 11.5, color: DashTheme.primary, fontWeight: FontWeight.w600)), Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted))])))),
        ]),
      );

  Widget _buildProfileScreen() {
    final ctrl = widget.ctrl;
    final u = ctrl.currentUser;
    if (u == null) {
      return Center(
        child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.account_circle, size: 80, color: DashTheme.textMuted),
          const SizedBox(height: 12),
          const Text('Belum Login', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Login atau daftar untuk melihat profil, poin, QR Member & peringkat.', textAlign: TextAlign.center, style: TextStyle(color: DashTheme.textMuted)),
          const SizedBox(height: 16),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: () => _openAuth(tab: 0), child: const Text('Login Sekarang')),
          TextButton(onPressed: () => _openAuth(tab: 1), child: const Text('Daftar Akun Baru')),
          OutlinedButton.icon(onPressed: _openHelpAndComplaintsWa, icon: const Icon(Icons.support_agent, color: Colors.green), label: const Text('Bantuan & Aduan (WhatsApp)')),
        ])),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        const Center(child: Text('Profil Member', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: DashTheme.textDark))),
        const SizedBox(height: 14),
        Row(children: [
          Container(width: 76, height: 76, decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(18)), child: u.photoUrl.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.network(u.photoUrl, fit: BoxFit.cover)) : const Icon(Icons.person, color: DashTheme.primary, size: 38)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
            Text('WA: ${u.phone}', style: const TextStyle(fontSize: 12.5, color: DashTheme.textMuted)),
            const SizedBox(height: 10),
            Row(children: [
              _miniIconBtn(_uploadingAvatar ? Icons.hourglass_top : Icons.camera_alt, _uploadingAvatar ? null : () async {
                setState(() => _uploadingAvatar = true);
                final res = await CloudinaryService.pickAndUpload(context, folder: '2s_member/profiles');
                if (!mounted) return;
                setState(() => _uploadingAvatar = false);
                if (res?.url != null) await ctrl.updateProfilePhoto(res!.url!);
              }),
              const SizedBox(width: 8),
              _miniIconBtn(Icons.qr_code_2, () => showMemberQrDialog(context, u)),
              const SizedBox(width: 8),
              _miniIconBtn(Icons.logout, () => ctrl.logout(), bg: Colors.redAccent),
            ]),
          ])),
        ]),
        const SizedBox(height: 18),
        Row(children: [_statCard(Icons.stars, Colors.amber, '${u.points}', 'Poin'), const SizedBox(width: 10), _statCard(Icons.workspace_premium, Colors.blue, u.tier, 'Tier'), const SizedBox(width: 10), _statCard(Icons.local_fire_department, Colors.deepOrange, '${u.checkInStreak} Hr', 'Streak')]),
        if (ctrl.isAdminMode && ctrl.canUseAdmin) ...[
          const SizedBox(height: 14),
          Card(color: DashTheme.primarySoft, child: ListTile(leading: const Icon(Icons.local_offer, color: DashTheme.primary), title: const Text('Kelola Banner Promo (Admin)', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('${ctrl.promos.length} promo tersimpan di Firestore'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromoListPage(ctrl: ctrl, primaryColor: DashTheme.primary, onNavigateInternal: _handleMenuTap))))),
          Card(color: DashTheme.primarySoft, child: ListTile(leading: const Icon(Icons.wallpaper, color: DashTheme.primary), title: const Text('Kelola Splash Screen (Admin)', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Aktif: ${ctrl.splashConfig.type.toUpperCase()} (${ctrl.splashConfig.durationSeconds}s)'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SplashAdminPage(ctrl: ctrl))))),
        ],
        const SizedBox(height: 12),
        Card(child: ListTile(leading: const Icon(Icons.support_agent, color: Colors.green), title: const Text('Bantuan & Aduan', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: const Text('Hubungi Admin 2S Service via WhatsApp'), trailing: const Icon(Icons.chevron_right), onTap: _openHelpAndComplaintsWa)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14), decoration: _cardDeco(r: 16),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Program Afiliasi 2S', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)), Text('${u.referralCode} • Komisi 10% & Bonus Poin', style: const TextStyle(fontSize: 12, color: DashTheme.primary, fontWeight: FontWeight.w600))])),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6A1B9A)), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: ctrl))), child: const Text('Buka')),
          ]),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14), decoration: _cardDeco(r: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Verifikasi Email (+50 Poin)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            const SizedBox(height: 8),
            if (u.isEmailVerified) Text('✅ Terverifikasi: ${u.email}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold))
            else ...[
              TextField(controller: _emailC, decoration: const InputDecoration(labelText: 'Alamat Email', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: _emailPassC, obscureText: true, decoration: const InputDecoration(labelText: 'Password Email (min. 6)', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: () async { final msg = await ctrl.sendRealEmailVerification(_emailC.text, _emailPassC.text); setState(() => _emailSent = true); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg))); }, child: const Text('Kirim Link')),
                if (_emailSent) OutlinedButton(onPressed: () async { final ok = await ctrl.checkEmailVerificationStatus(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? 'Email diverifikasi! +50 Poin' : 'Belum diklik di email.'))); }, child: const Text('Cek Status')),
              ]),
            ],
          ]),
        ),
        const SizedBox(height: 16),
        const Text('Peringkat Member (Top 10)', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 8),
        ...List.generate(ctrl.leaderboard.length, (i) {
          final item = ctrl.leaderboard[i];
          return Card(child: ListTile(dense: true, leading: CircleAvatar(backgroundColor: DashTheme.primarySoft, child: Text('#${i + 1}', style: const TextStyle(color: DashTheme.primary, fontWeight: FontWeight.bold))), title: Text(item['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Tier: ${item['tier']}'), trailing: Text('${item['points']} pts', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber))));
        }),
      ],
    );
  }

  void _showLeaderboardSheet() => showModalBottomSheet(
        context: context,
        builder: (_) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Peringkat Member 2S (Top 10)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Flexible(child: ListView.builder(shrinkWrap: true, itemCount: widget.ctrl.leaderboard.length, itemBuilder: (_, i) { final item = widget.ctrl.leaderboard[i]; return ListTile(dense: true, leading: CircleAvatar(backgroundColor: DashTheme.primarySoft, child: Text('#${i + 1}')), title: Text(item['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Tier: ${item['tier']}'), trailing: Text('${item['points']} pts', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber))); })),
          ]),
        ),
      );

  void _showMyPointsSheet() {
    final u = widget.ctrl.currentUser;
    if (u == null) return _promptLogin('melihat Point Saya');
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Point Saya: ${u.points} Poin (${u.tier})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: DashTheme.primary)),
          const SizedBox(height: 8),
          Flexible(child: widget.ctrl.pointHistories.isEmpty ? const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada riwayat poin.')) : ListView.builder(shrinkWrap: true, itemCount: widget.ctrl.pointHistories.length, itemBuilder: (_, i) { final h = widget.ctrl.pointHistories[i]; return ListTile(dense: true, title: Text(h.title), trailing: Text('${h.amount >= 0 ? "+" : ""}${h.amount} pts', style: TextStyle(fontWeight: FontWeight.bold, color: h.amount >= 0 ? Colors.green : Colors.red))); })),
        ]),
      ),
    );
  }

  Widget _sectionHeader(String title, {VoidCallback? onSeeAll}) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)), if (onSeeAll != null) GestureDetector(onTap: onSeeAll, child: const Text('Lihat semua >', style: TextStyle(fontSize: 12.5, color: DashTheme.textMuted, fontWeight: FontWeight.w600)))]);
  Widget _miniIconBtn(IconData icon, VoidCallback? onTap, {Color bg = DashTheme.primary}) => InkWell(onTap: onTap, child: Container(width: 34, height: 34, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: Colors.white, size: 17)));
  Widget _statCard(IconData icon, Color c, String val, String label) => Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 14), decoration: _cardDeco(r: 16), child: Column(children: [CircleAvatar(radius: 17, backgroundColor: c.withValues(alpha: 0.12), child: Icon(icon, color: c, size: 18)), const SizedBox(height: 8), Text(val, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: DashTheme.textDark)), Text(label, style: const TextStyle(fontSize: 11, color: DashTheme.textMuted))])));

  void _showEditPhoneDialog(ServiceOrder s) {
    final phoneC = TextEditingController(text: s.customerPhone.startsWith('TEMP-') ? '' : s.customerPhone);
    showDialog(context: context, builder: (ctx) => AlertDialog(title: Text('Edit No. HP (${s.invoiceNo})'), content: TextField(controller: phoneC, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Nomor WA Benar', border: OutlineInputBorder())), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')), FilledButton(onPressed: () async { final err = await widget.ctrl.updateServiceCustomerPhone(s, phoneC.text); if (ctx.mounted) Navigator.pop(ctx); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Nomor HP diperbarui!'))); }, child: const Text('Simpan'))]));
  }

  void _showCheckoutDialog(StoreProduct p) {
    bool usePts = true;
    String delivery = 'Ambil di Toko';
    final voucherC = TextEditingController();
    showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDlg) => AlertDialog(
      title: Text('Beli ${p.name}'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Harga: ${widget.ctrl.formatRupiah(p.finalPrice)}', style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(controller: voucherC, decoration: const InputDecoration(labelText: 'Kode Voucher (Opsional)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(value: delivery, decoration: const InputDecoration(labelText: 'Pengambilan', border: OutlineInputBorder()), items: ['Ambil di Toko', 'Kirim Kurir'].map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(), onChanged: (v) => setDlg(() => delivery = v ?? 'Ambil di Toko')),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text('Tukar Poin (${widget.ctrl.currentUser!.points} pts)'), value: usePts, onChanged: (v) => setDlg(() => usePts = v ?? true)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')), FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: () async { final msg = await widget.ctrl.checkoutProduct(p, usePoints: usePts, voucherCode: voucherC.text, deliveryType: delivery); if (ctx.mounted) Navigator.pop(ctx); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg))); }, child: const Text('Konfirmasi Beli'))],
    )));
  }

  void _showAddProductDialog() {
    final nameC = TextEditingController(), catC = TextEditingController(text: 'Aksesoris'), priceC = TextEditingController(text: '50000'), discC = TextEditingController(text: '10'), stockC = TextEditingController(text: '10');
    String photoUrl = '';
    bool uploading = false;
    showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDlg) => AlertDialog(
      title: const Text('Tambah Produk Store'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Nama Produk')),
        TextField(controller: catC, decoration: const InputDecoration(labelText: 'Kategori')),
        TextField(controller: priceC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga (Rp)')),
        TextField(controller: discC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Diskon (%)')),
        TextField(controller: stockC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stok')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: uploading ? null : () async { setDlg(() => uploading = true); final res = await CloudinaryService.pickAndUpload(ctx, folder: '2s_member/products'); if (ctx.mounted) setDlg(() { uploading = false; if (res?.url != null) photoUrl = res!.url!; }); }, icon: const Icon(Icons.image), label: Text(photoUrl.isEmpty ? 'Upload Foto Produk' : 'Foto OK')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')), FilledButton(onPressed: uploading ? null : () async { if (nameC.text.trim().isEmpty) return; await widget.ctrl.addProduct(name: nameC.text, category: catC.text, price: int.tryParse(priceC.text) ?? 50000, discountPercent: int.tryParse(discC.text) ?? 0, stock: int.tryParse(stockC.text) ?? 10, photoUrl: photoUrl); if (ctx.mounted) Navigator.pop(ctx); }, child: const Text('Simpan'))],
    )));
  }

  void _showAddVoucherDialog() {
    final codeC = TextEditingController(), discC = TextEditingController(text: '15000'), minC = TextEditingController(text: '50000');
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Buat Voucher Diskon'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: codeC, decoration: const InputDecoration(labelText: 'Kode Voucher')), TextField(controller: discC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Potongan (Rp)')), TextField(controller: minC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min. Belanja (Rp)'))]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')), FilledButton(onPressed: () async { if (codeC.text.trim().isEmpty) return; await widget.ctrl.addVoucher(code: codeC.text, discountAmount: int.tryParse(discC.text) ?? 10000, minSpend: int.tryParse(minC.text) ?? 0); if (ctx.mounted) Navigator.pop(ctx); }, child: const Text('Simpan'))],
    ));
  }
}
// AKHIR FILE dashboard_template.dart
