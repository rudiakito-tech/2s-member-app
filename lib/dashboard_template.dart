import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'affiliate_page.dart';
import 'app_config.dart';
import 'auth_page.dart';
import 'cloudinary_service.dart';
import 'create_nota_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'menu_layanan_page.dart';
import 'promo_page.dart';
import 'qr_member_widgets.dart';
import 'service_detail_page.dart';
import 'service_history_page.dart';
import 'service_progress_page.dart';
import 'splash_admin_page.dart';

class DashTheme {
  static const Color bg = JpColors.creamBg;
  static const Color card = Colors.white;
  static const Color primary = JpColors.orange;
  static const Color primarySoft = Color(0xFFFFF4DC);
  static const Color textDark = JpColors.navy;
  static const Color textMuted = JpColors.navyMuted;
  static const Color border = Color(0xFFF0DFC2);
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
  String _selectedCategory = 'Voucher';
  String _searchQuery = '', _storeQuery = '';
  double _spinTurns = 0;
  bool _uploadingAvatar = false, _verifyingGoogle = false;
  DateTime? _lastBackPressTime;

  final _searchC = TextEditingController(), _storeSearchC = TextEditingController();

  @override
  void dispose() {
    _searchC.dispose(); _storeSearchC.dispose();
    super.dispose();
  }

  BoxDecoration _cardDeco({Color? color, Color? border, double r = DashTheme.cardRadius}) => BoxDecoration(
        color: (color ?? DashTheme.card).withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: border ?? DashTheme.border, width: 1.2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))],
      );

  Widget _miniIconBtn(IconData icon, VoidCallback? onTap, {Color bg = DashTheme.primary}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 34, height: 34,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: Colors.white, size: 17),
      ),
    );
  }

  Widget _statCard(IconData icon, Color c, String val, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: _cardDeco(r: 16),
        child: Column(
          children: [
            CircleAvatar(radius: 17, backgroundColor: c.withValues(alpha: 0.12), child: Icon(icon, color: c, size: 18)),
            const SizedBox(height: 8),
            Text(val, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: JpColors.navy)),
            Text(label, style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, {VoidCallback? onSeeAll}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
        if (onSeeAll != null)
          GestureDetector(
            onTap: onSeeAll,
            child: const Text('Lihat semua >', style: TextStyle(fontSize: 12, color: Color(0xFF1E56A0), fontWeight: FontWeight.w700)),
          ),
      ],
    );
  }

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

  void _onCenter2STap() {
    if (widget.ctrl.isGuest) return _promptLogin('mengakses fitur member 2S');
    final u = widget.ctrl.currentUser!;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Wrap(children: [
            if (widget.ctrl.isAdminMode && widget.ctrl.canUseAdmin) ...[
              ListTile(leading: const Icon(Icons.qr_code_scanner, color: DashTheme.primary), title: const Text('Scan QR Member & Buat Nota'), onTap: () { Navigator.pop(ctx); _scanAndOpenNota(); }),
              ListTile(leading: const Icon(Icons.receipt_long, color: DashTheme.primary), title: const Text('Buat Nota Servis Baru'), onTap: () { Navigator.pop(ctx); _openCreateNota(); }),
              ListTile(leading: const Icon(Icons.local_offer, color: Colors.purple), title: const Text('Kelola Banner Promo'), onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => PromoListPage(ctrl: widget.ctrl, primaryColor: DashTheme.primary, onNavigateInternal: _handleMenuTap))); }),
              ListTile(leading: const Icon(Icons.wallpaper, color: Colors.blue), title: const Text('Kelola Splash Screen'), onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => SplashAdminPage(ctrl: widget.ctrl))); }),
              const Divider(),
            ],
            ListTile(leading: const Icon(Icons.qr_code_2, color: JpColors.navy), title: const Text('QR Profil Saya'), onTap: () { Navigator.pop(ctx); showMemberQrDialog(context, u); }),
            ListTile(leading: const Icon(Icons.group_add, color: Colors.purple), title: const Text('Program Afiliasi (Komisi 10%)'), onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: widget.ctrl))); }),
            ListTile(leading: const Icon(Icons.casino, color: Colors.red), title: const Text('Mini Game Spin & Win'), onTap: () { Navigator.pop(ctx); setState(() { _selectedCategory = 'Game'; _navIndex = 1; }); }),
          ]),
        ),
      ),
    );
  }

  void _openServiceDetailOrEdit(ServiceOrder s) => Navigator.push(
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
    final text = 'Halo Admin Bantuan & Aduan 2S Service HP$info, saya ingin bertanya atau menyampaikan aduan terkait layanan 2S Member.';
    await launchUrl(Uri.parse('https://wa.me/${AppConfig.businessWaNumber}?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  }

  Future<void> _handleMenuTap(String id) async {
    if (id == 'lainnya') {
      final picked = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const AllServicesMenuPage()));
      if (mounted && picked != null) await _handleMenuTap(picked);
      return;
    }
    if (id == 'service') { Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceHistoryPage(ctrl: widget.ctrl))); return; }
    if (id == 'lokasi') { Navigator.push(context, MaterialPageRoute(builder: (_) => const BranchesTemplatePage())); return; }
    if (id == 'affiliasi') { Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: widget.ctrl))); return; }
    if (id == 'voucher') return setState(() { _selectedCategory = 'Voucher'; _navIndex = 1; });
    if (id == 'store') return setState(() { _selectedCategory = 'Semua'; _navIndex = 1; });
    if (id == 'mini_game') return setState(() { _selectedCategory = 'Game'; _navIndex = 1; });
    if (id == 'checkin_misi') return setState(() { _selectedCategory = 'Misi'; _navIndex = 1; });
    if (id == 'peringkat') return _showLeaderboardSheet();
    if (id == 'point_saya') return _showMyPointsSheet();
  }

  void _handleSmartBack(bool didPop, dynamic result) {
    if (didPop) return;
    if (_searchQuery.isNotEmpty) {
      setState(() { _searchQuery = ''; _searchC.clear(); });
      return;
    }
    if (_storeQuery.isNotEmpty) {
      setState(() { _storeQuery = ''; _storeSearchC.clear(); });
      return;
    }
    if (_navIndex == 1 && _selectedCategory != 'Voucher') {
      setState(() => _selectedCategory = 'Voucher');
      return;
    }
    if (_navIndex != 0) {
      setState(() => _navIndex = 0);
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressTime == null || now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Tekan sekali lagi untuk keluar dari aplikasi', textAlign: TextAlign.center),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          margin: const EdgeInsets.fromLTRB(28, 0, 28, 80),
        ),
      );
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final screens = [_buildHomeScreen(), _buildCategoriesScreen(), _buildProfileScreen()];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _handleSmartBack,
      child: Scaffold(
        body: JpBackdrop(topFuji: _navIndex == 0, bottomFuji: true, child: SafeArea(child: screens[_navIndex])),
        bottomNavigationBar: _buildBottomBar(),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(color: Colors.white, border: const Border(top: BorderSide(color: DashTheme.border, width: 1.2)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -3))]),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(Icons.home_outlined, Icons.home_rounded, 'Beranda', _navIndex == 0, () => setState(() => _navIndex = 0)),
          _navItem(Icons.build_outlined, Icons.build_rounded, 'Service', false, () => _handleMenuTap('service')),
          GestureDetector(
            onTap: _onCenter2STap,
            child: Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [Color(0xFFFFE066), Color(0xFFFFB300), Color(0xFFFF7A00)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [BoxShadow(color: JpColors.orange.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 3))],
              ),
              child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.workspace_premium, color: JpColors.navy, size: 16),
                Text('2S', style: TextStyle(color: JpColors.navy, fontWeight: FontWeight.w900, fontSize: 13.5, height: 1.0)),
              ]),
            ),
          ),
          _navItem(Icons.confirmation_number_outlined, Icons.confirmation_number_rounded, 'Voucher', _navIndex == 1, () => setState(() { _selectedCategory = 'Voucher'; _navIndex = 1; })),
          _navItem(Icons.person_outline_rounded, Icons.person_rounded, 'Profil', _navIndex == 2, () => setState(() => _navIndex = 2)),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, IconData activeIcon, String label, bool active, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 60,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(active ? activeIcon : icon, color: active ? DashTheme.primary : JpColors.navy, size: 23),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10.5, fontWeight: active ? FontWeight.w800 : FontWeight.w600, color: active ? DashTheme.primary : JpColors.navy)),
          ]),
        ),
      );

  Widget _buildHomeScreen() {
    final ctrl = widget.ctrl;
    final u = ctrl.currentUser;
    final myServices = ctrl.isGuest ? <ServiceOrder>[] : (ctrl.isAdminMode ? ctrl.services : ctrl.services.where((s) => s.customerPhone == u!.phone).toList());
    final filteredServices = _searchQuery.isEmpty
        ? myServices.take(3).toList()
        : myServices.where((s) => s.id.toLowerCase().contains(_searchQuery) || s.invoiceNo.toLowerCase().contains(_searchQuery) || s.fullDeviceName.toLowerCase().contains(_searchQuery) || s.replacedPart.toLowerCase().contains(_searchQuery) || s.customerName.toLowerCase().contains(_searchQuery)).toList();

    final recommendedProds = _searchQuery.isEmpty
        ? ctrl.products
        : ctrl.products.where((p) => p.name.toLowerCase().contains(_searchQuery) || p.category.toLowerCase().contains(_searchQuery)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Column(children: [
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: JpColors.gold, width: 2.5), color: Colors.white),
                  clipBehavior: Clip.antiAlias,
                  child: (u?.photoUrl ?? '').isNotEmpty
                      ? Image.network(u!.photoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person, color: JpColors.navy, size: 30))
                      : const Icon(Icons.person, color: JpColors.navy, size: 30),
                ),
                if (u != null) Positioned(top: -10, left: -4, child: JpTierCrown(tier: u.tier, size: 22)),
              ]),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(10)),
                child: Text(u == null ? 'Mode Tamu' : '${u.tier} Member', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: JpColors.navy)),
              ),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(u?.name ?? 'Tamu 2S Member', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: JpColors.navy))),
                  if (u?.isWaVerified == true) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, color: Color(0xFF2D8CFF), size: 17)),
                ]),
                if (u != null) ...[
                  GestureDetector(
                    onTap: () { Clipboard.setData(ClipboardData(text: u.referralCode)); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ID Member disalin!'))); },
                    child: Row(children: [
                      Text('ID Member : ${u.referralCode}', style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 4),
                      const Icon(Icons.copy, size: 12, color: JpColors.navyMuted),
                    ]),
                  ),
                  const SizedBox(height: 3),
                  GestureDetector(
                    onTap: _showMyPointsSheet,
                    child: Row(children: [
                      const Icon(Icons.stars_rounded, color: JpColors.gold, size: 19),
                      const SizedBox(width: 4),
                      Text('${u.points} Poin >', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: JpColors.navy)),
                    ]),
                  ),
                ] else
                  GestureDetector(
                    onTap: () => _openAuth(tab: 0),
                    child: const Text('Login / Daftar untuk dapatkan +150 Poin >', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.orange)),
                  ),
              ]),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => u == null ? _openAuth(tab: 0) : showMemberQrDialog(context, u),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: JpColors.gold, width: 1.5), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6)]),
                child: Column(children: [
                  u != null
                      ? QrImageView(data: '2SMEMBER|${u.phone}', version: QrVersions.auto, size: 42, padding: EdgeInsets.zero)
                      : const Icon(Icons.qr_code_2, size: 40, color: JpColors.navy),
                  const Text('QR Profil', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: JpColors.navy)),
                ]),
              ),
            ),
          ],
        ),
        if (ctrl.canUseAdmin) ...[
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            const Text('Mode Kasir / Admin', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: JpColors.navy)),
            Switch(activeColor: DashTheme.primary, value: ctrl.isAdminMode, onChanged: (v) => setState(() => ctrl.isAdminMode = v)),
          ]),
        ],
        const SizedBox(height: 14),

        Container(
          height: 46,
          padding: const EdgeInsets.only(left: 14, right: 4),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.96), borderRadius: BorderRadius.circular(24), border: Border.all(color: DashTheme.border, width: 1.3), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))]),
          child: Row(children: [
            const Icon(Icons.search, color: JpColors.navyMuted, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchC,
                onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                style: const TextStyle(fontSize: 13, color: JpColors.navy),
                decoration: const InputDecoration(border: InputBorder.none, hintText: 'Cari menu, promo, layanan, atau produk...', hintStyle: TextStyle(color: JpColors.navyMuted, fontSize: 12.5)),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _searchC.clear(); setState(() => _searchQuery = ''); }),
            Container(
              width: 38, height: 38,
              decoration: const BoxDecoration(color: Color(0xFF1E56A0), shape: BoxShape.circle),
              child: const Icon(Icons.search, color: Colors.white, size: 19),
            ),
          ]),
        ),
        const SizedBox(height: 16),

        if (_searchQuery.isEmpty) ...[
          HomePromoCarousel(ctrl: ctrl, primaryColor: DashTheme.primary, textDark: DashTheme.textDark, textMuted: DashTheme.textMuted, onNavigateInternal: _handleMenuTap),
          const SizedBox(height: 16),
          ServiceMenuGrid5(primaryColor: DashTheme.primary, cardColor: DashTheme.card, borderColor: DashTheme.border, textDark: DashTheme.textDark, onSelectMenu: _handleMenuTap),
          const SizedBox(height: 16),
        ],

        if (ctrl.isAdminMode && ctrl.canUseAdmin && _searchQuery.isEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: _cardDeco(color: const Color(0xFFFFF8E6), border: JpColors.gold),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Kas Service (Kasir)', style: TextStyle(fontWeight: FontWeight.w900, color: JpColors.navy)),
                TextButton.icon(onPressed: _openCreateNota, icon: const Icon(Icons.add, size: 17), label: const Text('Buat Nota')),
              ]),
              Text('Masuk Kas: ${ctrl.formatRupiah(ctrl.totalCashInFromCustomers)} • Sparepart Kas: ${ctrl.formatRupiah(ctrl.totalSparepartFromCash)} • TF Owner: ${ctrl.formatRupiah(ctrl.totalSparepartFromOwner)}', style: const TextStyle(fontSize: 11.5)),
              Text('Bersih Kas Toko: ${ctrl.formatRupiah(ctrl.netStoreCash)}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF1E8E3E))),
            ]),
          ),
          const SizedBox(height: 14),
        ],

        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Row(children: [
                  const Icon(Icons.history, color: JpColors.navy, size: 19),
                  const SizedBox(width: 6),
                  Text(_searchQuery.isEmpty ? 'Riwayat Service Terakhir' : 'Hasil Service (${filteredServices.length})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
                ]),
                GestureDetector(
                  onTap: () => _handleMenuTap('service'),
                  child: const Text('Lihat Semua >', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1E56A0))),
                ),
              ]),
              const SizedBox(height: 10),
              if (ctrl.isGuest)
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Login untuk melihat riwayat service asli Anda, atau buka mode Preview di Riwayat Service.', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
                  const SizedBox(height: 8),
                  Row(children: [
                    FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: () => _openAuth(tab: 0), child: const Text('Login')),
                    const SizedBox(width: 8),
                    OutlinedButton(onPressed: () => _handleMenuTap('service'), child: const Text('Preview Service')),
                  ]),
                ])
              else if (filteredServices.isEmpty)
                const Text('Belum ada transaksi service.', style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted))
              else
                ...filteredServices.map(_homeServiceRow),
            ],
          ),
        ),
        const SizedBox(height: 16),

        const Row(children: [
          Icon(Icons.star, color: JpColors.gold, size: 20),
          SizedBox(width: 6),
          Text('Rekomendasi Kamu', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
        ]),
        const SizedBox(height: 10),
        _buildRecommendationBanner(recommendedProds),
      ],
    );
  }

  Widget _homeServiceRow(ServiceOrder s) {
    final lower = s.status.toLowerCase();
    final isDone = lower == 'selesai' || lower == 'diambil';
    final isCancel = lower == 'dibatalkan' || lower == 'batal';
    final bg = isDone ? const Color(0xFFE6F6EC) : (isCancel ? const Color(0xFFFDECEC) : const Color(0xFFFFF0DB));
    final fg = isDone ? const Color(0xFF1E8E3E) : (isCancel ? const Color(0xFFD32F2F) : const Color(0xFFE65100));
    final icon = isDone ? Icons.check_circle : (isCancel ? Icons.cancel : Icons.schedule);

    return InkWell(
      onTap: () => _openServiceDetailOrEdit(s),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(10), border: Border.all(color: DashTheme.border)),
            clipBehavior: Clip.antiAlias,
            child: s.beforePhotoUrl.isNotEmpty
                ? Image.network(s.beforePhotoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.smartphone, color: JpColors.navy))
                : const Icon(Icons.smartphone_rounded, color: JpColors.navy),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.fullDeviceName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: JpColors.navy)),
              Text(s.replacedPart, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
              Text('No. ${s.invoiceNo} • ${widget.ctrl.formatDateTime(s.createdAt).split("•").first.trim()}', style: const TextStyle(fontSize: 10.5, color: JpColors.navyMuted)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 12, color: fg), const SizedBox(width: 4), Text(s.status, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: fg))]),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, color: JpColors.navyMuted, size: 18),
        ]),
      ),
    );
  }

  Widget _buildRecommendationBanner(List<StoreProduct> prods) {
    final prod = prods.isNotEmpty ? prods.first : null;
    return GestureDetector(
      onTap: () => prod != null ? (widget.ctrl.isGuest ? _promptLogin('membeli produk') : _showCheckoutDialog(prod)) : _handleMenuTap('store'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(colors: [Color(0xFFFFFFFF), Color(0xFFFFF4DC)]),
          border: Border.all(color: JpColors.gold, width: 1.4),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: Row(children: [
          Container(
            width: 68, height: 68,
            decoration: BoxDecoration(color: const Color(0xFFFFE8B3), borderRadius: BorderRadius.circular(14)),
            clipBehavior: Clip.antiAlias,
            child: (prod?.photoUrl ?? '').isNotEmpty
                ? Image.network(prod!.photoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.headphones, color: JpColors.navy, size: 32))
                : const Icon(Icons.devices_other_rounded, color: JpColors.navy, size: 34),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(prod?.name ?? 'Aksesoris HP & Laptop', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
              Text(prod != null ? '${widget.ctrl.formatRupiah(prod.finalPrice)} • Diskon ${prod.discountPercent}%' : 'Lengkap, Berkualitas, Harga Terbaik!', style: const TextStyle(fontSize: 12, color: JpColors.navyMuted)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(16)),
                child: const Text('Lihat Produk >', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _buildCategoriesScreen() {
    final ctrl = widget.ctrl;
    final cats = [
      {'label': 'Voucher', 'icon': Icons.confirmation_number_outlined, 'color': Colors.purple},
      {'label': 'Semua', 'icon': Icons.apps, 'color': DashTheme.primary},
      {'label': 'Aksesoris', 'icon': Icons.cable, 'color': Colors.blue},
      {'label': 'Charger', 'icon': Icons.battery_charging_full, 'color': Colors.orange},
      {'label': 'Audio', 'icon': Icons.headphones, 'color': Colors.teal},
      {'label': 'Pelindung', 'icon': Icons.security, 'color': Colors.indigo},
      {'label': 'Misi', 'icon': Icons.flag_outlined, 'color': Colors.amber},
      {'label': 'Game', 'icon': Icons.casino_outlined, 'color': Colors.red},
    ];
    final byCat = _selectedCategory == 'Semua' ? ctrl.products : ctrl.products.where((p) => p.category.toLowerCase() == _selectedCategory.toLowerCase()).toList();
    final filteredProds = _storeQuery.isEmpty ? byCat : byCat.where((p) => p.name.toLowerCase().contains(_storeQuery) || p.category.toLowerCase().contains(_storeQuery)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Voucher, Store & Misi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
          if (ctrl.isAdminMode && ctrl.canUseAdmin)
            Row(children: [
              IconButton(tooltip: 'Tambah Produk', onPressed: _showAddProductDialog, icon: const Icon(Icons.add_box, color: DashTheme.primary)),
              IconButton(tooltip: 'Buat Voucher', onPressed: _showAddVoucherDialog, icon: const Icon(Icons.confirmation_number, color: Colors.orange)),
            ]),
        ]),
        const SizedBox(height: 10),
        Container(
          height: 44, padding: const EdgeInsets.symmetric(horizontal: 12), decoration: _cardDeco(r: 14),
          child: TextField(
            controller: _storeSearchC,
            onChanged: (v) => setState(() => _storeQuery = v.trim().toLowerCase()),
            decoration: InputDecoration(border: InputBorder.none, icon: const Icon(Icons.search, color: DashTheme.primary, size: 20), hintText: 'Cari produk atau kode voucher...', suffixIcon: _storeQuery.isNotEmpty ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _storeSearchC.clear(); setState(() => _storeQuery = ''); }) : null),
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: cats.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.92),
          itemBuilder: (_, i) {
            final c = cats[i], label = c['label'] as String, col = c['color'] as Color, sel = _selectedCategory == label;
            return GestureDetector(
              onTap: () => setState(() => _selectedCategory = label),
              child: Container(
                decoration: _cardDeco(color: sel ? DashTheme.primarySoft : DashTheme.card, border: sel ? JpColors.orange : DashTheme.border, r: 14),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  CircleAvatar(radius: 16, backgroundColor: col.withValues(alpha: 0.13), child: Icon(c['icon'] as IconData, color: col, size: 18)),
                  const SizedBox(height: 5),
                  Text(label, style: TextStyle(fontSize: 11, fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: JpColors.navy)),
                ]),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        if (_selectedCategory == 'Game') _buildSpinGameCard()
        else if (_selectedCategory == 'Misi') _buildMissionsAndCheckin()
        else if (_selectedCategory == 'Voucher') ...[
          const Text('Voucher Promo Aktif', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: JpColors.navy)),
          const SizedBox(height: 8),
          if (ctrl.extraStoreDiscount > 0) Card(color: Colors.amber.withValues(alpha: 0.2), child: ListTile(leading: const Icon(Icons.local_offer, color: Colors.orange), title: Text('Hadiah Spin Aktif: -${ctrl.formatRupiah(ctrl.extraStoreDiscount)}'))),
          ...ctrl.vouchers.where((v) => v.isActive && (_storeQuery.isEmpty || v.code.toLowerCase().contains(_storeQuery))).map((v) => Card(child: ListTile(leading: const Icon(Icons.confirmation_number, color: DashTheme.primary), title: Text(v.code, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Potongan ${ctrl.formatRupiah(v.discountAmount)} • Min. ${ctrl.formatRupiah(v.minSpend)}')))),
        ] else ...[
          Text('Katalog $_selectedCategory (${filteredProds.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: JpColors.navy)),
          const SizedBox(height: 8),
          ...filteredProds.map((p) => Container(
                margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), decoration: _cardDeco(),
                child: Row(children: [
                  Container(width: 58, height: 58, decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(12)), child: p.photoUrl.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(p.photoUrl, fit: BoxFit.cover)) : const Icon(Icons.shopping_bag, color: DashTheme.primary)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: JpColors.navy)),
                    Text('${p.category} • Diskon ${p.discountPercent}% • Stok ${p.stock}', style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
                    Text(ctrl.formatRupiah(p.finalPrice), style: const TextStyle(fontSize: 13.5, color: DashTheme.primary, fontWeight: FontWeight.w800)),
                  ])),
                  ctrl.isAdminMode
                      ? IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => ctrl.deleteProduct(p.id))
                      : FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: p.stock <= 0 ? null : () => ctrl.isGuest ? _promptLogin('membeli produk') : _showCheckoutDialog(p), child: Text(p.stock <= 0 ? 'Habis' : 'Beli')),
                ]),
              )),
          if (!ctrl.isGuest && ctrl.storeOrders.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(ctrl.isAdminMode ? 'Pesanan Masuk (Kasir)' : 'Pesanan Saya', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            ...(ctrl.isAdminMode ? ctrl.storeOrders : ctrl.storeOrders.where((o) => o.customerPhone == ctrl.currentUser?.phone)).map((o) => Card(child: ListTile(
                  title: Text('${o.orderNo} • ${o.productName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text('${o.customerName} • ${ctrl.formatRupiah(o.finalTotal)} (${o.deliveryType})', style: const TextStyle(fontSize: 12)),
                  trailing: ctrl.isAdminMode ? DropdownButton<String>(value: o.status, items: ['Menunggu', 'Diproses', 'Siap Diambil', 'Selesai'].map((st) => DropdownMenuItem(value: st, child: Text(st))).toList(), onChanged: (v) { if (v != null) ctrl.updateStoreOrderStatus(o, v); }) : Chip(label: Text(o.status, style: const TextStyle(fontSize: 11))),
                ))),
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
        const Text('Mini Game: Spin & Win 2S', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: JpColors.navy)),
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

  Widget _buildMissionsAndCheckin() {
    final ctrl = widget.ctrl, streak = ctrl.currentUser?.checkInStreak ?? 0;
    final defs = [
      {'id': 'm_email', 'title': 'Verifikasi Akun Gmail', 'desc': 'Verifikasi Gmail di menu Profil', 'pts': 50},
      {'id': 'm_checkin', 'title': 'Check-in Hari Ini', 'desc': 'Klaim check-in harian', 'pts': 30},
      {'id': 'm_spin', 'title': 'Putar Spin Wheel', 'desc': 'Mainkan mini game hari ini', 'pts': 25},
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: List.generate(7, (i) {
        final active = (i + 1) <= streak;
        return Container(width: 42, padding: const EdgeInsets.symmetric(vertical: 8), decoration: _cardDeco(color: active ? DashTheme.primary : DashTheme.card, border: active ? DashTheme.primary : DashTheme.border, r: 12), child: Column(children: [Text('H${i + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: active ? Colors.white : JpColors.navy)), Icon(active ? Icons.check_circle : Icons.circle_outlined, size: 14, color: active ? Colors.white : JpColors.navyMuted)]));
      })),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: ctrl.isGuest ? () => _promptLogin('check-in') : (ctrl.canCheckInToday() ? () async { final pts = await ctrl.performDailyCheckIn(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Check-in sukses! +$pts Poin'))); } : null), icon: const Icon(Icons.calendar_today, size: 18), label: Text(ctrl.isGuest ? 'Login untuk Check-in' : (ctrl.canCheckInToday() ? 'Klaim Check-in Hari Ini' : 'Sudah Check-in Hari Ini')))),
      const SizedBox(height: 14),
      ...defs.map((m) {
        final id = m['id'] as String, pts = m['pts'] as int, title = m['title'] as String;
        final claimed = ctrl.isMissionClaimed(id), completed = ctrl.isMissionCompleted(id);
        return Card(child: ListTile(title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('${m['desc']} (+$pts pts)'), trailing: claimed ? const Chip(label: Text('Selesai')) : FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: ctrl.isGuest ? () => _promptLogin('klaim Misi') : (completed ? () => ctrl.claimMission(id, pts, title) : null), child: Text(completed ? 'Klaim' : 'Belum'))));
      }),
    ]);
  }

  // ==========================================================================
  // PROFIL: VERIFIKASI GMAIL 1-TAP + AFILIASI + SPLASH + KASIR
  // ==========================================================================
  Widget _buildProfileScreen() {
    final ctrl = widget.ctrl, u = ctrl.currentUser;
    if (u == null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.account_circle, size: 80, color: JpColors.navyMuted),
        const SizedBox(height: 12),
        const Text('Belum Login', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: () => _openAuth(tab: 0), child: const Text('Login Sekarang')),
        TextButton(onPressed: () => _openAuth(tab: 1), child: const Text('Daftar Akun Baru')),
        OutlinedButton.icon(onPressed: _openHelpAndComplaintsWa, icon: const Icon(Icons.support_agent, color: Colors.green), label: const Text('Bantuan & Aduan (WhatsApp)')),
      ])));
    }

    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
      const Center(child: Text('Profil Member', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy))),
      const SizedBox(height: 14),
      Row(children: [
        Container(width: 74, height: 74, decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(18), border: Border.all(color: JpColors.gold, width: 2)), clipBehavior: Clip.antiAlias, child: u.photoUrl.isNotEmpty ? Image.network(u.photoUrl, fit: BoxFit.cover) : const Icon(Icons.person, color: JpColors.navy, size: 36)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(u.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: JpColors.navy)),
          Text('WA: ${u.phone}', style: const TextStyle(fontSize: 12.5, color: JpColors.navyMuted)),
          const SizedBox(height: 8),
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
      const SizedBox(height: 16),
      Row(children: [_statCard(Icons.stars, JpColors.gold, '${u.points}', 'Poin'), const SizedBox(width: 10), _statCard(Icons.workspace_premium, Colors.blue, u.tier, 'Tier'), const SizedBox(width: 10), _statCard(Icons.local_fire_department, Colors.deepOrange, '${u.checkInStreak} Hr', 'Streak')]),
      if (ctrl.isAdminMode && ctrl.canUseAdmin) ...[
        const SizedBox(height: 12),
        Card(color: DashTheme.primarySoft, child: ListTile(leading: const Icon(Icons.local_offer, color: DashTheme.primary), title: const Text('Kelola Banner Promo (Admin)', style: TextStyle(fontWeight: FontWeight.bold)), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromoListPage(ctrl: ctrl, primaryColor: DashTheme.primary, onNavigateInternal: _handleMenuTap))))),
        Card(color: DashTheme.primarySoft, child: ListTile(leading: const Icon(Icons.wallpaper, color: DashTheme.primary), title: const Text('Kelola Splash Screen (Admin)', style: TextStyle(fontWeight: FontWeight.bold)), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SplashAdminPage(ctrl: ctrl))))),
      ],
      const SizedBox(height: 10),
      Card(child: ListTile(leading: const Icon(Icons.support_agent, color: Colors.green), title: const Text('Bantuan & Aduan', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: const Text('Hubungi Admin 2S Service via WhatsApp'), trailing: const Icon(Icons.chevron_right), onTap: _openHelpAndComplaintsWa)),
      const SizedBox(height: 10),
      Container(padding: const EdgeInsets.all(14), decoration: _cardDeco(r: 16), child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Program Afiliasi 2S', style: TextStyle(fontWeight: FontWeight.w800)), Text('${u.referralCode} • Komisi 10%', style: const TextStyle(fontSize: 12, color: DashTheme.primary, fontWeight: FontWeight.w700))])),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6A1B9A)), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: ctrl))), child: const Text('Buka')),
      ])),
      const SizedBox(height: 12),

      // KARTU VERIFIKASI GMAIL 1-TAP (GOOGLE SIGN-IN)
      Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDeco(r: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Verifikasi Gmail (+50 Poin)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: JpColors.navy)),
            const SizedBox(height: 6),
            if (u.isEmailVerified && u.email.isNotEmpty)
              Row(
                children: [
                  const Icon(Icons.check_circle, color: Color(0xFF1E8E3E), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Terverifikasi: ${u.email}', style: const TextStyle(color: Color(0xFF1E8E3E), fontWeight: FontWeight.w800, fontSize: 13)),
                  ),
                ],
              )
            else ...[
              const Text('Cukup tekan tombol di bawah untuk verifikasi akun Gmail Anda via Google Sign-In secara instan.', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _verifyingGoogle
                      ? null
                      : () async {
                          setState(() => _verifyingGoogle = true);
                          final err = await ctrl.verifyEmailWithGoogle();
                          if (!mounted) return;
                          setState(() => _verifyingGoogle = false);
                          if (err != null) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Selamat! Akun Gmail Anda berhasil diverifikasi (+50 Poin).')));
                          }
                        },
                  child: _verifyingGoogle
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Text('G', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFDB4437))),
                            SizedBox(width: 8),
                            Text('Verifikasi dengan Gmail / Google', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: JpColors.navy)),
                          ],
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      const Text('Peringkat Member (Top 10)', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
      const SizedBox(height: 8),
      ...List.generate(ctrl.leaderboard.length, (i) {
        final item = ctrl.leaderboard[i];
        return Card(child: ListTile(dense: true, leading: CircleAvatar(backgroundColor: DashTheme.primarySoft, child: Text('#${i + 1}', style: const TextStyle(color: DashTheme.primary, fontWeight: FontWeight.bold))), title: Text(item['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Tier: ${item['tier']}'), trailing: Text('${item['points']} pts', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber))));
      }),
    ]);
  }

  void _showLeaderboardSheet() => showModalBottomSheet(context: context, builder: (_) => Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Peringkat Member 2S (Top 10)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Flexible(child: ListView.builder(shrinkWrap: true, itemCount: widget.ctrl.leaderboard.length, itemBuilder: (_, i) { final item = widget.ctrl.leaderboard[i]; return ListTile(dense: true, leading: CircleAvatar(backgroundColor: DashTheme.primarySoft, child: Text('#${i + 1}')), title: Text(item['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('Tier: ${item['tier']}'), trailing: Text('${item['points']} pts', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber))); })),
      ])));

  void _showMyPointsSheet() {
    final u = widget.ctrl.currentUser;
    if (u == null) return _promptLogin('melihat Point Saya');
    showModalBottomSheet(context: context, builder: (_) => Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Point Saya: ${u.points} Poin (${u.tier})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: DashTheme.primary)),
          const SizedBox(height: 8),
          Flexible(child: widget.ctrl.pointHistories.isEmpty ? const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada riwayat poin.')) : ListView.builder(shrinkWrap: true, itemCount: widget.ctrl.pointHistories.length, itemBuilder: (_, i) { final h = widget.ctrl.pointHistories[i]; return ListTile(dense: true, title: Text(h.title), trailing: Text('${h.amount >= 0 ? "+" : ""}${h.amount} pts', style: TextStyle(fontWeight: FontWeight.bold, color: h.amount >= 0 ? Colors.green : Colors.red))); })),
        ])));
  }

  void _showEditPhoneDialog(ServiceOrder s) {
    final phoneC = TextEditingController(text: s.customerPhone.startsWith('TEMP-') ? '' : s.customerPhone);
    showDialog(context: context, builder: (ctx) => AlertDialog(title: Text('Edit No. HP (${s.invoiceNo})'), content: TextField(controller: phoneC, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Nomor WA Benar', border: OutlineInputBorder())), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')), FilledButton(onPressed: () async { final err = await widget.ctrl.updateServiceCustomerPhone(s, phoneC.text); if (ctx.mounted) Navigator.pop(ctx); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Nomor HP diperbarui!'))); }, child: const Text('Simpan'))]));
  }

  void _showCheckoutDialog(StoreProduct p) {
    bool usePts = true; String delivery = 'Ambil di Toko'; final voucherC = TextEditingController();
    showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDlg) => AlertDialog(
      title: Text('Beli ${p.name}'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Harga: ${widget.ctrl.formatRupiah(p.finalPrice)}', style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8), TextField(controller: voucherC, decoration: const InputDecoration(labelText: 'Kode Voucher (Opsional)', border: OutlineInputBorder())),
        const SizedBox(height: 8), DropdownButtonFormField<String>(value: delivery, decoration: const InputDecoration(labelText: 'Pengambilan', border: OutlineInputBorder()), items: ['Ambil di Toko', 'Kirim Kurir'].map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(), onChanged: (v) => setDlg(() => delivery = v ?? 'Ambil di Toko')),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text('Tukar Poin (${widget.ctrl.currentUser!.points} pts)'), value: usePts, onChanged: (v) => setDlg(() => usePts = v ?? true)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')), FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: () async { final msg = await widget.ctrl.checkoutProduct(p, usePoints: usePts, voucherCode: voucherC.text, deliveryType: delivery); if (ctx.mounted) Navigator.pop(ctx); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg))); }, child: const Text('Konfirmasi Beli'))],
    )));
  }

  void _showAddProductDialog() {
    final nameC = TextEditingController(), catC = TextEditingController(text: 'Aksesoris'), priceC = TextEditingController(text: '50000'), discC = TextEditingController(text: '10'), stockC = TextEditingController(text: '10');
    String photoUrl = ''; bool uploading = false;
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
