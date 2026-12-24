import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'affiliate_page.dart';
import 'app_config.dart';
import 'auth_page.dart';
import 'checkin_mission_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'leaderboard_page.dart';
import 'menu_layanan_page.dart';
import 'mission_detail_page.dart';
import 'my_vouchers_page.dart';
import 'notification_page.dart';
import 'point_history_page.dart';
import 'profile_settings_page.dart';
import 'promo_page.dart';
import 'qr_member_widgets.dart';
import 'service_detail_page.dart';
import 'service_history_page.dart';

class DashTheme {
  static const Color bg = JpColors.creamBg;
  static const Color card = Colors.white;
  static const Color primary = JpColors.orange;
  static const Color primarySoft = Color(0xFFFFF4DC);
  static const Color textDark = JpColors.navy;
  static const Color textMuted = JpColors.navyMuted;
  static const Color border = Color(0xFFF0DFC2);
  static const double cardRadius = 18.0;
}

Future<void> sendServiceNotaWa(AppDataController ctrl, ServiceOrder s) async {
  if (s.customerPhone.startsWith('TEMP-')) return;
  final phone = ctrl.normalizePhone(s.customerPhone);
  if (phone.length < 9) return;
  final claimLine = (!s.claimUsed && s.claimCode.isNotEmpty) ? '\nKode Klaim: ${s.claimCode}' : '';
  final voucherLine = s.hasVoucher ? '\nVoucher: ${s.voucherCode} (-${ctrl.formatRupiah(s.voucherDiscount)})' : '';
  final text = '*e-Nota 2S Service Handphone*\nNo. Nota: ${s.invoiceNo}\nTgl/Jam: ${ctrl.formatDateTime(s.createdAt)}\nPelanggan: ${s.customerName.isEmpty ? "-" : s.customerName}\nUnit: ${s.fullDeviceName}\nKerusakan: ${s.complaint}\nPerbaikan: ${s.replacedPart}\nStatus: ${s.status}\nGaransi: ${s.warrantyDays} Hr$voucherLine\nHarga: ${ctrl.formatRupiah(s.totalCost)}\nBayar: ${s.paymentStatus} (Masuk: ${ctrl.formatRupiah(s.paidAmount)}, Sisa: ${ctrl.formatRupiah(s.remainingPayment)})$claimLine';
  await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
}

class MainDashboardShell extends StatefulWidget {
  final AppDataController ctrl;
  const MainDashboardShell({super.key, required this.ctrl});
  @override
  State<MainDashboardShell> createState() => _MainDashboardShellState();
}

class _MainDashboardShellState extends State<MainDashboardShell> {
  int _navIndex = 0; // 0: Beranda, 1: Voucher/Store, 2: Profil
  String _selectedCategory = 'Voucher';
  String _searchQuery = '', _storeQuery = '';
  double _spinTurns = 0;
  bool _spinning = false, _checkingIn = false;
  DateTime? _lastBackPressTime;

  final _searchC = TextEditingController(), _storeSearchC = TextEditingController();

  @override
  void dispose() {
    _searchC.dispose();
    _storeSearchC.dispose();
    super.dispose();
  }

  BoxDecoration _cardDeco({Color? color, Color? bg, Color? border, double r = DashTheme.cardRadius}) => BoxDecoration(
        color: (bg ?? color ?? DashTheme.card).withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: border ?? DashTheme.border, width: 1.2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))],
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

  void _openMyVouchersPage() {
    if (widget.ctrl.isGuest) return _promptLogin('melihat Voucher Saya');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MyVouchersPage(
          ctrl: widget.ctrl,
          onGoToStore: (cat) => setState(() {
            _selectedCategory = cat;
            _navIndex = 1;
          }),
        ),
      ),
    );
  }

  void _openProfileSettings() {
    if (widget.ctrl.isGuest) return _promptLogin('membuka Pengaturan Akun');
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileSettingsPage(ctrl: widget.ctrl)));
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text('Anda harus login kembali untuk mengecek nota servis, poin, dan voucher.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.ctrl.logout();
      if (mounted) setState(() => _navIndex = 0);
    }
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
            ListTile(leading: const Icon(Icons.qr_code_2, color: JpColors.navy), title: const Text('QR Profil Saya'), onTap: () { Navigator.pop(ctx); showMemberQrDialog(context, u); }),
            ListTile(leading: const Icon(Icons.confirmation_number_outlined, color: Color(0xFF7B1FA2)), title: const Text('Voucher Saya (Milikmu)'), onTap: () { Navigator.pop(ctx); _openMyVouchersPage(); }),
            ListTile(leading: const Icon(Icons.fact_check_outlined, color: Color(0xFF3D9680)), title: const Text('Check-in Harian & Misi'), onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInMissionPage(ctrl: widget.ctrl))); }),
            ListTile(leading: const Icon(Icons.emoji_events_rounded, color: JpColors.gold), title: const Text('Peringkat Member 2S'), onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => LeaderboardPage(ctrl: widget.ctrl))); }),
            ListTile(leading: const Icon(Icons.location_on_outlined, color: Colors.redAccent), title: const Text('Lokasi Cabang & Rute'), onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => BranchesTemplatePage(ctrl: widget.ctrl))); }),
            ListTile(leading: const Icon(Icons.group_add, color: Colors.purple), title: const Text('Program Afiliasi (Komisi 10%)'), onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: widget.ctrl))); }),
            ListTile(leading: const Icon(Icons.casino, color: Colors.red), title: const Text('Mini Game Spin & Win'), onTap: () { Navigator.pop(ctx); setState(() { _selectedCategory = 'Game'; _navIndex = 1; }); }),
          ]),
        ),
      ),
    );
  }

  void _openServiceDetailOrEdit(ServiceOrder s) => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceDetailPage(ctrl: widget.ctrl, order: s)));

  Future<void> _openHelpAndComplaintsWa() async {
    final u = widget.ctrl.currentUser;
    final info = u != null ? ' (Member: ${u.name} - ${u.phone})' : '';
    final text = 'Halo Admin Bantuan & Aduan 2S Service HP$info, saya ingin bertanya atau menyampaikan aduan terkait layanan 2S Member.';
    await launchUrl(Uri.parse('https://wa.me/${AppConfig.businessWaNumber}?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  }

  void _openPointHistory() {
    if (widget.ctrl.isGuest) return _promptLogin('melihat Riwayat Member Point');
    Navigator.push(context, MaterialPageRoute(builder: (_) => PointHistoryPage(ctrl: widget.ctrl)));
  }

  Future<void> _handleHeaderPromoTap(HomeHeaderConfig cfg) async {
    if (cfg.actionType == 'internal' && cfg.actionTarget.trim().isNotEmpty) {
      await _handleMenuTap(cfg.actionTarget.trim());
    } else if (cfg.actionType == 'url' && cfg.actionTarget.trim().startsWith('http')) {
      await launchUrl(Uri.parse(cfg.actionTarget.trim()), mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _handleMenuTap(String id) async {
    if (id == 'lainnya') {
      final picked = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => const AllServicesMenuPage(
            bgColor: DashTheme.bg,
            primaryColor: DashTheme.primary,
            cardColor: DashTheme.card,
            borderColor: DashTheme.border,
            textDark: DashTheme.textDark,
            textMuted: DashTheme.textMuted,
          ),
        ),
      );
      if (mounted && picked != null) await _handleMenuTap(picked);
      return;
    }
    if (id == 'service') { Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceHistoryPage(ctrl: widget.ctrl))); return; }
    if (id == 'lokasi') { Navigator.push(context, MaterialPageRoute(builder: (_) => BranchesTemplatePage(ctrl: widget.ctrl))); return; }
    if (id == 'affiliasi') { Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: widget.ctrl))); return; }
    if (id == 'checkin_misi') { Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInMissionPage(ctrl: widget.ctrl))); return; }
    if (id == 'peringkat') { Navigator.push(context, MaterialPageRoute(builder: (_) => LeaderboardPage(ctrl: widget.ctrl))); return; }
    if (id == 'voucher') { _openMyVouchersPage(); return; }
    if (id == 'store') { setState(() { _selectedCategory = 'Semua'; _navIndex = 1; }); return; }
    if (id == 'mini_game') { setState(() { _selectedCategory = 'Game'; _navIndex = 1; }); return; }
    if (id == 'point_saya') { _openPointHistory(); return; }
  }

  void _handleSmartBack(bool didPop, dynamic result) {
    if (didPop) return;
    if (_searchQuery.isNotEmpty) { setState(() { _searchQuery = ''; _searchC.clear(); }); return; }
    if (_storeQuery.isNotEmpty) { setState(() { _storeQuery = ''; _storeSearchC.clear(); }); return; }
    if (_navIndex == 1 && _selectedCategory != 'Voucher') { setState(() => _selectedCategory = 'Voucher'); return; }
    if (_navIndex != 0) { setState(() => _navIndex = 0); return; }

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

  Future<void> _confirmRedeemVoucher(VoucherItem v) async {
    final ctrl = widget.ctrl;
    if (ctrl.isGuest) return _promptLogin('menukar voucher dengan poin');

    final curPoints = ctrl.currentUser?.points ?? 0;
    if (curPoints < v.pointCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Member Point Anda (${curPoints} pts) tidak mencukupi untuk menukar voucher ini (butuh ${v.pointCost} pts).')),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tukar ${v.pointCost} Poin?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(v.displayTitle, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 6),
            Text('Diskon: ${ctrl.formatRupiah(v.discountAmount)} • Min. Belanja: ${ctrl.formatRupiah(v.minSpend)}'),
            Text('Masa Berlaku: ${v.validDays} Hari • Berlaku untuk: ${v.applicableTo}'),
            if (v.terms.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Ketentuan: ${v.terms}', style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted)),
            ],
            const Divider(height: 16),
            Text('Poin Anda akan berkurang ${v.pointCost} poin dan voucher akan otomatis masuk ke "Voucher Saya".', style: const TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: DashTheme.primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Konfirmasi Tukar'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final err = await ctrl.redeemStoreVoucher(v);
      if (mounted) {
        if (err == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Berhasil menukar ${v.pointCost} poin! Voucher "${v.displayTitle}" masuk ke Voucher Saya.'),
              backgroundColor: const Color(0xFF1E8E3E),
              action: SnackBarAction(
                label: 'Lihat',
                textColor: Colors.white,
                onPressed: _openMyVouchersPage,
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err), backgroundColor: Colors.red[700]),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [_buildHomeScreen(), _buildCategoriesScreen(), _buildProfileScreen()];
    final hasPromoHeader = _navIndex == 0 && widget.ctrl.homeHeaderConfig.hasActiveBanner;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _handleSmartBack,
      child: Scaffold(
        body: JpBackdrop(
          topFuji: _navIndex == 0 && !hasPromoHeader,
          bottomFuji: true,
          child: SafeArea(child: screens[_navIndex]),
        ),
        bottomNavigationBar: _buildBottomBar(),
      ),
    );
  }

  // BOTTOM NAVIGATION BAR: DILENGKAPI SAFEAREA ADAPTIF AGAR TIDAK NABRAK NAVIGASI BAWAAN HP
  Widget _buildBottomBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: DashTheme.border, width: 1.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navItem(Icons.home_outlined, Icons.home_rounded, 'Beranda', _navIndex == 0, () => setState(() => _navIndex = 0)),
              _navItem(Icons.build_outlined, Icons.build_rounded, 'Service', false, () => _handleMenuTap('service')),
              GestureDetector(
                onTap: _onCenter2STap,
                child: Container(
                  width: 54, height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [Color(0xFFFFE066), Color(0xFFFFB300), Color(0xFFFF7A00)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: [BoxShadow(color: JpColors.orange.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 3))],
                  ),
                  child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.workspace_premium, color: DashTheme.textDark, size: 16),
                    Text('2S', style: TextStyle(color: DashTheme.textDark, fontWeight: FontWeight.w900, fontSize: 13.5, height: 1.0)),
                  ]),
                ),
              ),
              _navItem(Icons.confirmation_number_outlined, Icons.confirmation_number_rounded, 'Voucher', _navIndex == 1, () => setState(() { _selectedCategory = 'Voucher'; _navIndex = 1; })),
              _navItem(Icons.person_outline_rounded, Icons.person_rounded, 'Profil', _navIndex == 2, () => setState(() => _navIndex = 2)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(IconData icon, IconData activeIcon, String label, bool active, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 60,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(active ? activeIcon : icon, color: active ? DashTheme.primary : DashTheme.textDark, size: 23),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10.5, fontWeight: active ? FontWeight.w800 : FontWeight.w600, color: active ? DashTheme.primary : DashTheme.textDark)),
          ]),
        ),
      );

  Widget _buildHeadProfileRow(MemberUser? u) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 56, height: 56,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: JpColors.gold, width: 2.5), color: Colors.white),
                clipBehavior: Clip.antiAlias,
                child: (u?.photoUrl ?? '').isNotEmpty
                    ? Image.network(u!.photoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person, color: DashTheme.textDark, size: 30))
                    : const Icon(Icons.person, color: DashTheme.textDark, size: 30),
              ),
              if (u != null) Positioned(top: -10, left: -4, child: JpTierCrown(tier: u.tier, size: 22)),
            ]),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(10)),
              child: Text(u == null ? 'Mode Tamu' : '${u.tier} Member', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
            ),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(u?.name ?? 'Tamu 2S Member', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: DashTheme.textDark))),
                if (u?.isWaVerified == true) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, color: Color(0xFF2D8CFF), size: 17)),
              ]),
              if (u != null) ...[
                GestureDetector(
                  onTap: () { Clipboard.setData(ClipboardData(text: u.referralCode)); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ID Member disalin!'))); },
                  child: Row(children: [
                    Text('ID Member : ${u.referralCode}', style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 4),
                    const Icon(Icons.copy, size: 12, color: DashTheme.textMuted),
                  ]),
                ),
                const SizedBox(height: 3),
                GestureDetector(
                  onTap: _openPointHistory,
                  child: Row(children: [
                    const Icon(Icons.stars_rounded, color: JpColors.gold, size: 19),
                    const SizedBox(width: 4),
                    Text('${u.points} Poin >', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
                  ]),
                ),
              ] else
                GestureDetector(
                  onTap: () => _openAuth(tab: 0),
                  child: const Text('Login / Daftar untuk dapatkan +150 Poin >', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: DashTheme.primary)),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          if (u != null)
            GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationInboxPage(ctrl: widget.ctrl))),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: JpColors.gold, width: 1.5),
                    ),
                    child: const Icon(Icons.notifications, color: DashTheme.textDark),
                  ),
                  if (widget.ctrl.unreadNotificationCount > 0)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                        child: Text(
                          widget.ctrl.unreadNotificationCount > 99 ? '99+' : '${widget.ctrl.unreadNotificationCount}',
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (u != null) const SizedBox(width: 8),
          GestureDetector(
            onTap: () => u == null ? _openAuth(tab: 0) : showMemberQrDialog(context, u),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: JpColors.gold, width: 1.5), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6)]),
              child: Column(children: [
                u != null
                    ? QrImageView(data: '2SMEMBER|${u.phone}', version: QrVersions.auto, size: 42, padding: EdgeInsets.zero)
                    : const Icon(Icons.qr_code_2, size: 40, color: DashTheme.textDark),
                const Text('QR Profil', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
              ]),
            ),
          ),
        ],
      );

  Widget _buildSearchBar({bool isGlass = false}) {
    final bar = Container(
      height: 46,
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: isGlass ? Colors.white.withValues(alpha: 0.64) : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isGlass ? Colors.white.withValues(alpha: 0.80) : DashTheme.border,
          width: 1.3,
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Row(children: [
        Icon(Icons.search, color: isGlass ? DashTheme.textDark : DashTheme.textMuted, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _searchC,
            onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DashTheme.textDark),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: 'Cari menu, promo, layanan, atau produk...',
              hintStyle: TextStyle(
                color: isGlass ? DashTheme.textDark.withValues(alpha: 0.72) : DashTheme.textMuted,
                fontSize: 12.5,
              ),
            ),
          ),
        ),
        if (_searchQuery.isNotEmpty)
          IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _searchC.clear(); setState(() => _searchQuery = ''); }),
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFF1E56A0).withValues(alpha: isGlass ? 0.88 : 1.0),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.search, color: Colors.white, size: 19),
        ),
      ]),
    );

    if (!isGlass) return bar;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 7, sigmaY: 7),
        child: bar,
      ),
    );
  }

  Widget _buildDanaPromoHeader(MemberUser? u, HomeHeaderConfig headerCfg) {
    final canTap = headerCfg.actionType != 'none' && headerCfg.actionTarget.trim().isNotEmpty;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      child: Container(
        decoration: BoxDecoration(
          color: DashTheme.primarySoft,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.network(
                headerCfg.imageUrl,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, __, ___) => Container(color: DashTheme.primarySoft),
              ),
            ),
            // Gradient halus di atas supaya Head Profil tetap tajam dan jelas terbaca
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 118,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFFFFF8EC).withValues(alpha: 0.92),
                      const Color(0xFFFFF8EC).withValues(alpha: 0.72),
                      const Color(0xFFFFF8EC).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeadProfileRow(u),
                  GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: canTap ? () => _handleHeaderPromoTap(headerCfg) : null,
                    child: SizedBox(
                      height: headerCfg.spacerHeight.toDouble(),
                      child: headerCfg.title.trim().isNotEmpty
                          ? Align(
                              alignment: Alignment.bottomRight,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.62),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: Text(
                                  headerCfg.title.trim(),
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                  _buildSearchBar(isGlass: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeScreen() {
    final ctrl = widget.ctrl;
    final u = ctrl.currentUser;
    final headerCfg = ctrl.homeHeaderConfig;
    final hasPromoHeader = headerCfg.hasActiveBanner;
    final eval = ctrl.getCurrentWeekEvaluation();
    final myServices = ctrl.isGuest ? <ServiceOrder>[] : ctrl.services.where((s) => s.customerPhone == u!.phone).toList();
    final filteredServices = _searchQuery.isEmpty
        ? myServices.take(3).toList()
        : myServices.where((s) => s.id.toLowerCase().contains(_searchQuery) || s.invoiceNo.toLowerCase().contains(_searchQuery) || s.fullDeviceName.toLowerCase().contains(_searchQuery) || s.replacedPart.toLowerCase().contains(_searchQuery) || s.customerName.toLowerCase().contains(_searchQuery)).toList();

    final recommendedProds = _searchQuery.isEmpty
        ? ctrl.products
        : ctrl.products.where((p) => p.name.toLowerCase().contains(_searchQuery) || p.category.toLowerCase().contains(_searchQuery)).toList();

    return ListView(
      padding: EdgeInsets.only(top: hasPromoHeader ? 0 : 12, bottom: 28),
      children: [
        if (hasPromoHeader)
          _buildDanaPromoHeader(u, headerCfg)
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _buildHeadProfileRow(u),
                const SizedBox(height: 14),
                _buildSearchBar(isGlass: false),
              ],
            ),
          ),
        const SizedBox(height: 16),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_searchQuery.isEmpty) ...[
                HomePromoCarousel(ctrl: ctrl, primaryColor: DashTheme.primary, textDark: DashTheme.textDark, textMuted: DashTheme.textMuted, onNavigateInternal: _handleMenuTap),
                const SizedBox(height: 16),
                ServiceMenuGrid5(primaryColor: DashTheme.primary, cardColor: DashTheme.card, borderColor: DashTheme.border, textDark: DashTheme.textDark, onSelectMenu: _handleMenuTap),
                const SizedBox(height: 12),

                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInMissionPage(ctrl: ctrl))),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: _cardDeco(color: const Color(0xFFFFFBF2), border: JpColors.gold, r: 16),
                    child: Row(
                      children: [
                        Container(
                          width: 42, height: 42,
                          decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: JpColors.gold)),
                          child: Icon(eval.alreadyCheckedInToday ? Icons.event_available : Icons.calendar_today, color: DashTheme.primary, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text('Check-in Harian & Misi', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: DashTheme.textDark)),
                            Text(
                              ctrl.isGuest
                                  ? 'Login untuk klaim streak Senin–Minggu hingga +310 Poin!'
                                  : (eval.alreadyCheckedInToday ? 'Check-in hari ini selesai ✓ • Lihat kalender & misi' : 'Klaim +${eval.rewardIfCheckInNow} Poin hari ini sekarang!'),
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: eval.alreadyCheckedInToday ? const Color(0xFF1E8E3E) : DashTheme.primary),
                            ),
                          ]),
                        ),
                        const Icon(Icons.chevron_right, color: DashTheme.textDark),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              Text(ctrl.isGuest ? 'Gabung Member 2S' : (_searchQuery.isNotEmpty ? 'Hasil Servis (${filteredServices.length})' : 'Riwayat Service Terakhir'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
              const SizedBox(height: 10),
              if (ctrl.isGuest)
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
                Container(padding: const EdgeInsets.all(16), decoration: _cardDeco(), child: const Text('Belum ada transaksi service.', style: TextStyle(color: DashTheme.textMuted)))
              else ...[
                ...filteredServices.map(_homeServiceRow),
              ],

              if (recommendedProds.isNotEmpty) ...[
                const SizedBox(height: 20),
                _sectionHeader('Rekomendasi Kamu', onSeeAll: () => setState(() { _selectedCategory = 'Semua'; _navIndex = 1; })),
                const SizedBox(height: 10),
                Row(children: recommendedProds.take(2).map((p) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: p == recommendedProds.first ? 6 : 0, left: p == recommendedProds.first ? 0 : 6),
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
          ),
        ),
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

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: _cardDeco(),
      child: InkWell(
        borderRadius: BorderRadius.circular(DashTheme.cardRadius),
        onTap: () => _openServiceDetailOrEdit(s),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(10), border: Border.all(color: DashTheme.border)),
              clipBehavior: Clip.antiAlias,
              child: s.beforePhotoUrl.isNotEmpty
                  ? Image.network(s.beforePhotoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.smartphone, color: DashTheme.textDark))
                  : const Icon(Icons.smartphone_rounded, color: DashTheme.textDark),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.fullDeviceName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: DashTheme.textDark)),
                Text(s.replacedPart, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted)),
                Text('No. ${s.invoiceNo} • ${widget.ctrl.formatDateTime(s.createdAt).split("•").first.trim()}', style: const TextStyle(fontSize: 10.5, color: DashTheme.textMuted)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 12, color: fg), const SizedBox(width: 4), Text(s.status, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: fg))]),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: DashTheme.textMuted, size: 18),
          ]),
        ),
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const Text('Voucher & Store', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
        const SizedBox(height: 10),
        Container(
          height: 44, padding: const EdgeInsets.symmetric(horizontal: 12), decoration: _cardDeco(r: 14),
          child: TextField(
            controller: _storeSearchC,
            onChanged: (v) => setState(() => _storeQuery = v.trim().toLowerCase()),
            decoration: InputDecoration(border: InputBorder.none, icon: const Icon(Icons.search, color: DashTheme.primary, size: 20), hintText: 'Cari produk atau voucher...', suffixIcon: _storeQuery.isNotEmpty ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _storeSearchC.clear(); setState(() => _storeQuery = ''); }) : null),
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
                  Text(label, style: TextStyle(fontSize: 11, fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: DashTheme.textDark)),
                ]),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        if (_selectedCategory == 'Game') _buildSpinGameCard()
        else if (_selectedCategory == 'Misi') _buildMissionsAndCheckin()
        else if (_selectedCategory == 'Voucher') ...[
          // BANNER UTAMA UNTUK MEMBUKA HALAMAN "VOUCHER SAYA" (VOUCHER YANG DIMILIKI USER)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _cardDeco(color: const Color(0xFFFFFBF2), border: const Color(0xFF7B1FA2), r: 16),
            child: Row(
              children: [
                const Icon(Icons.confirmation_number_rounded, color: Color(0xFF7B1FA2), size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Voucher Milik Saya', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: JpColors.navy)),
                      Text(
                        ctrl.isGuest
                            ? 'Login untuk melihat voucher diskon milikmu'
                            : '${ctrl.myUserVouchers.where((v) => v.isAvailable).length} voucher tersedia • Siap digunakan',
                        style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7B1FA2)),
                  onPressed: _openMyVouchersPage,
                  child: const Text('Buka'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // KATALOG VOUCHER YANG DIJUAL DI STORE DENGAN MENUKARKAN MEMBER POINT
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Katalog Voucher Store (Tukar Poin)', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
              if (!ctrl.isGuest)
                Text('Poin: ${ctrl.currentUser?.points ?? 0}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: DashTheme.primary)),
            ],
          ),
          const SizedBox(height: 8),

          if (ctrl.extraStoreDiscount > 0)
            Card(color: Colors.amber.withValues(alpha: 0.2), child: ListTile(leading: const Icon(Icons.local_offer, color: Colors.orange), title: Text('Hadiah Spin Aktif: -${ctrl.formatRupiah(ctrl.extraStoreDiscount)}'))),

          ...ctrl.vouchers.where((v) => v.isActive && (_storeQuery.isEmpty || v.code.toLowerCase().contains(_storeQuery) || v.title.toLowerCase().contains(_storeQuery))).map((v) {
            final ownedCount = ctrl.myUserVouchers.where((uv) => uv.voucherId == v.id).length;
            final isMaxReached = v.maxPerUser > 0 && ownedCount >= v.maxPerUser;
            final isOutOfStock = !v.hasQuota;
            final canRedeem = !isMaxReached && !isOutOfStock;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: _cardDeco(r: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: JpColors.gold)),
                        child: const Icon(Icons.confirmation_number, color: DashTheme.primary, size: 24),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(v.displayTitle, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                            const SizedBox(height: 2),
                            Text(
                              'Diskon ${ctrl.formatRupiah(v.discountAmount)} • Min. Belanja ${ctrl.formatRupiah(v.minSpend)}',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: DashTheme.primary),
                            ),
                            Text(
                              'Berlaku ${v.validDays} Hari • Untuk ${v.applicableTo}${v.quota >= 0 ? " • Kuota sisa ${v.quota - v.redeemedCount}" : ""}',
                              style: const TextStyle(fontSize: 10.5, color: DashTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.stars_rounded, color: JpColors.gold, size: 18),
                          const SizedBox(width: 4),
                          Text(
                            v.pointCost > 0 ? '${v.pointCost} Poin' : 'Gratis',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: JpColors.navy),
                          ),
                        ],
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: canRedeem ? DashTheme.primary : Colors.grey,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        ),
                        onPressed: canRedeem ? () => _confirmRedeemVoucher(v) : null,
                        child: Text(
                          isOutOfStock
                              ? 'Habis'
                              : (isMaxReached ? 'Sudah Ditukar' : (v.pointCost > 0 ? 'Tukar Poin' : 'Klaim')),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ] else ...[
          Text('Katalog $_selectedCategory (${filteredProds.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
          const SizedBox(height: 8),
          ...filteredProds.map((p) => Container(
                margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), decoration: _cardDeco(),
                child: Row(children: [
                  Container(width: 58, height: 58, decoration: BoxDecoration(color: DashTheme.primarySoft, borderRadius: BorderRadius.circular(12)), child: p.photoUrl.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(p.photoUrl, fit: BoxFit.cover)) : const Icon(Icons.shopping_bag, color: DashTheme.primary)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: DashTheme.textDark)),
                    Text('${p.category} • Diskon ${p.discountPercent}% • Stok ${p.stock}', style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted)),
                    Text(ctrl.formatRupiah(p.finalPrice), style: const TextStyle(fontSize: 13.5, color: DashTheme.primary, fontWeight: FontWeight.w800)),
                  ])),
                  FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: p.stock <= 0 ? null : () => ctrl.isGuest ? _promptLogin('membeli produk') : _showCheckoutDialog(p), child: Text(p.stock <= 0 ? 'Habis' : 'Beli')),
                ]),
              )),
          if (!ctrl.isGuest && ctrl.storeOrders.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Pesanan Saya', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            ...(ctrl.storeOrders.where((o) => o.customerPhone == ctrl.currentUser?.phone)).map((o) => Card(child: ListTile(
                  title: Text('${o.orderNo} • ${o.productName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text('${ctrl.formatRupiah(o.finalTotal)} (${o.deliveryType})', style: const TextStyle(fontSize: 12)),
                  trailing: Chip(label: Text(o.status, style: const TextStyle(fontSize: 11))),
                ))),
          ],
        ],
      ],
    );
  }

  Widget _buildSpinGameCard() {
    final ctrl = widget.ctrl;
    final gameCoins = ctrl.currentUser?.gameCoins ?? 100;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDeco(),
      child: Column(children: [
        const Text('Mini Game: Spin & Win 2S', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        const SizedBox(height: 4),
        Text('Game Coin Saya: $gameCoins Coin (Terpisah dari Member Point)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.deepOrange)),
        const SizedBox(height: 14),
        AnimatedRotation(turns: _spinTurns, duration: const Duration(seconds: 2), curve: Curves.easeOutCubic, child: const CircleAvatar(radius: 50, backgroundColor: Colors.amber, child: Icon(Icons.casino, size: 52, color: Colors.deepOrange))),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: DashTheme.primary),
          onPressed: _spinning
              ? null
              : () async {
                  if (ctrl.isGuest) return _promptLogin('memutar Mini Game');
                  setState(() { _spinning = true; _spinTurns += 3 + Random().nextDouble(); });
                  await Future.delayed(const Duration(seconds: 2));
                  final res = await ctrl.spinWheelReward();
                  if (mounted) {
                    setState(() => _spinning = false);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res)));
                  }
                },
          child: Text(ctrl.canSpinFreeToday() || ctrl.isGuest ? 'Putar GRATIS Hari Ini!' : 'Putar Lagi (20 Game Coin)'),
        ),
      ]),
    );
  }

  Widget _buildMissionsAndCheckin() {
    final ctrl = widget.ctrl;
    final eval = ctrl.getCurrentWeekEvaluation();
    final missions = ctrl.buildMissionViewItems();
    const dayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(7, (i) {
          final d = i + 1;
          final checked = eval.checkedDays.contains(d);
          final isToday = d == eval.dayOfWeek;
          return Container(
            width: 42,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: _cardDeco(color: checked ? const Color(0xFF2E9E49) : (isToday ? DashTheme.primarySoft : DashTheme.card), border: checked ? const Color(0xFF2E9E49) : (isToday ? JpColors.orange : DashTheme.border), r: 12),
            child: Column(children: [
              Text(dayLabels[i], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: checked ? Colors.white : DashTheme.textDark)),
              Icon(checked ? Icons.check_circle : Icons.stars_rounded, size: 14, color: checked ? Colors.white : JpColors.gold),
              Text('+${checked ? (eval.earnedByDay[d] ?? 0) : (eval.isStreakBroken ? ctrl.checkInConfig.brokenStreakReward : ctrl.checkInConfig.weeklyRewards[i])}', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: checked ? Colors.white : DashTheme.textMuted)),
            ]),
          );
        }),
      ),
      const SizedBox(height: 10),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: DashTheme.primary),
          onPressed: ctrl.isGuest
              ? () => _promptLogin('check-in')
              : (eval.canCheckInToday && !_checkingIn
                  ? () async {
                      setState(() => _checkingIn = true);
                      final res = await ctrl.performDailyCheckInV2();
                      if (mounted) {
                        setState(() => _checkingIn = false);
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
                      }
                    }
                  : null),
          icon: const Icon(Icons.calendar_today, size: 18),
          label: Text(ctrl.isGuest ? 'Login untuk Check-in' : (eval.canCheckInToday ? 'Check-in Hari Ini (+${eval.rewardIfCheckInNow} Poin)' : 'Sudah Check-in Hari Ini ✓')),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInMissionPage(ctrl: ctrl))),
          icon: const Icon(Icons.calendar_month, size: 18),
          label: const Text('Buka Kalender Check-in & Detail Misi >'),
        ),
      ),
      const SizedBox(height: 12),
      ...missions.map((item) => Card(
            child: ListTile(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MissionDetailPage(ctrl: ctrl, missionId: item.config.missionId))),
              title: Text(item.config.title, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${item.config.category} • +${item.config.rewardAmount} pts'),
              trailing: item.isClaimed
                  ? const Chip(label: Text('Selesai ✓'))
                  : FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: item.isClaimable ? const Color(0xFF2E9E49) : DashTheme.primary),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MissionDetailPage(ctrl: ctrl, missionId: item.config.missionId))),
                      child: Text(item.isClaimable ? 'Klaim' : 'Detail'),
                    ),
            ),
          )),
    ]);
  }

  Widget _profileSectionLabel(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
        child: Text(
          title.toUpperCase(),
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 0.7, color: DashTheme.textMuted),
        ),
      );

  Widget _profileGroupCard(List<Widget> tiles) {
    final rows = <Widget>[];
    for (int i = 0; i < tiles.length; i++) {
      rows.add(tiles[i]);
      if (i < tiles.length - 1) {
        rows.add(const Divider(height: 1, thickness: 1, indent: 56, endIndent: 14, color: Color(0xFFF3E9D8)));
      }
    }
    return Container(
      decoration: _cardDeco(r: 18),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }

  Widget _profileMenuTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    Widget? badge,
    required VoidCallback onTap,
  }) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null) ...[badge, const SizedBox(width: 6)],
            const Icon(Icons.chevron_right, size: 19, color: DashTheme.textMuted),
          ],
        ),
        onTap: onTap,
      );

  Widget _buildProfileScreen() {
    final ctrl = widget.ctrl, u = ctrl.currentUser;

    // TAMPILAN PROFIL MODE TAMU (RAPI & TERSTRUKTUR)
    if (u == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          const Center(child: Text('Profil Saya', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DashTheme.textDark))),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: _cardDeco(color: const Color(0xFFFFFBF2), border: JpColors.gold, r: 20),
            child: Column(
              children: [
                const CircleAvatar(radius: 34, backgroundColor: DashTheme.primarySoft, child: Icon(Icons.person_outline_rounded, size: 38, color: DashTheme.textDark)),
                const SizedBox(height: 10),
                const Text('Masuk ke 2S Member', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
                const SizedBox(height: 4),
                const Text('Cek progres servis, e-Nota, garansi digital, & kumpulkan poin belanja.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: DashTheme.textMuted)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: () => _openAuth(tab: 0), child: const Text('Login', style: TextStyle(fontWeight: FontWeight.bold)))),
                    const SizedBox(width: 10),
                    Expanded(child: OutlinedButton(onPressed: () => _openAuth(tab: 1), child: const Text('Daftar Akun'))),
                  ],
                ),
              ],
            ),
          ),
          _profileSectionLabel('Layanan & Bantuan'),
          _profileGroupCard([
            _profileMenuTile(
              icon: Icons.emoji_events_rounded,
              iconColor: JpColors.gold,
              title: 'Peringkat Member (Top 50)',
              subtitle: 'Lihat leaderboard member aktif 2S',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LeaderboardPage(ctrl: ctrl))),
            ),
            _profileMenuTile(
              icon: Icons.location_on_outlined,
              iconColor: Colors.redAccent,
              title: 'Lokasi Cabang & Rute Peta',
              subtitle: 'OpenStreetMap & jarak GPS ke cabang terdekat',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BranchesTemplatePage(ctrl: ctrl))),
            ),
            _profileMenuTile(
              icon: Icons.support_agent,
              iconColor: const Color(0xFF1E8E3E),
              title: 'Bantuan & Aduan',
              subtitle: 'Hubungi Admin 2S Service HP via WhatsApp',
              onTap: _openHelpAndComplaintsWa,
            ),
          ]),
        ],
      );
    }

    final profileOk = LoyaltyEngine.validateProfileCompleteness(
      name: u.name,
      phone: u.phone,
      isWaVerified: u.isWaVerified,
      birthDate: u.birthDateParsed,
      cityOrAddress: u.city,
    ).ok;
    final emailVerified = u.isEmailVerified && u.email.isNotEmpty;
    final availVoucherCount = ctrl.myUserVouchers.where((v) => v.isAvailable).length;
    final rank = ctrl.myLeaderboardRank;

    int pendingBonusPts = 0;
    if (!profileOk && !ctrl.isMissionClaimed('perm_complete_profile')) pendingBonusPts += 30;
    if (!emailVerified && !ctrl.isMissionClaimed('perm_verify_email')) pendingBonusPts += 50;
    if (u.photoUrl.isEmpty && !ctrl.isMissionClaimed('perm_profile_photo')) pendingBonusPts += 20;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(width: 36),
            const Text('Profil Saya', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
            IconButton(
              tooltip: 'Pengaturan Akun',
              onPressed: _openProfileSettings,
              icon: const Icon(Icons.settings_outlined, color: DashTheme.textDark),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // KARTU IDENTITAS MEMBER
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDeco(color: const Color(0xFFFFFBF2), border: JpColors.gold, r: 20),
          child: Column(
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: _openProfileSettings,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: DashTheme.primarySoft,
                            border: Border.all(color: JpColors.gold, width: 2.5),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: u.photoUrl.isNotEmpty
                              ? Image.network(u.photoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person, color: DashTheme.textDark, size: 34))
                              : const Icon(Icons.person, color: DashTheme.textDark, size: 34),
                        ),
                        Positioned(top: -10, left: -4, child: JpTierCrown(tier: u.tier, size: 22)),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(color: DashTheme.primary, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                            child: const Icon(Icons.edit, color: Colors.white, size: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                u.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: DashTheme.textDark),
                              ),
                            ),
                            if (u.isWaVerified)
                              const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, color: Color(0xFF2D8CFF), size: 17)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text('WA: ${u.phone}', style: const TextStyle(fontSize: 12, color: DashTheme.textMuted, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                              decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(10)),
                              child: Text('${u.tier} Member', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: u.referralCode));
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ID Member disalin!')));
                              },
                              child: Row(
                                children: [
                                  Text(u.referralCode, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF6A1B9A))),
                                  const SizedBox(width: 3),
                                  const Icon(Icons.copy, size: 12, color: Color(0xFF6A1B9A)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => showMemberQrDialog(context, u),
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: JpColors.gold)),
                      child: const Column(
                        children: [
                          Icon(Icons.qr_code_2, size: 28, color: DashTheme.textDark),
                          Text('QR Saya', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: DashTheme.textDark)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 22, color: Color(0xFFEBDCBE)),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _openPointHistory,
                      child: Column(
                        children: [
                          Text('${u.points} pts', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: DashTheme.primary)),
                          const Text('Member Poin >', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: DashTheme.textMuted)),
                        ],
                      ),
                    ),
                  ),
                  Container(width: 1, height: 28, color: const Color(0xFFEBDCBE)),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LeaderboardPage(ctrl: ctrl))),
                      child: Column(
                        children: [
                          Text(rank != null ? '#$rank' : 'Top 50', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
                          const Text('Peringkat >', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: DashTheme.textMuted)),
                        ],
                      ),
                    ),
                  ),
                  Container(width: 1, height: 28, color: const Color(0xFFEBDCBE)),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInMissionPage(ctrl: ctrl))),
                      child: Column(
                        children: [
                          Text('${u.totalCheckIns}x', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF1E8E3E))),
                          const Text('Check-in >', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: DashTheme.textMuted)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // BANNER RINGKAS JIKA MASIH ADA DATA PROFIL / VERIFIKASI YANG BELUM LENGKAP
        if (!profileOk || !emailVerified) ...[
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _openProfileSettings,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF93C5FD)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_outlined, color: Color(0xFF1E56A0), size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Lengkapi Profil & Verifikasi Akun', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: JpColors.navy)),
                        Text(
                          pendingBonusPts > 0
                              ? 'Selesaikan di Pengaturan untuk klaim hingga +$pendingBonusPts Poin!'
                              : 'Lengkapi data diri & Gmail Anda di menu Pengaturan.',
                          style: const TextStyle(fontSize: 11.5, color: DashTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const Text('Atur >', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: Color(0xFF1E56A0))),
                ],
              ),
            ),
          ),
        ],

        _profileSectionLabel('Aktivitas & Keuntungan'),
        _profileGroupCard([
          _profileMenuTile(
            icon: Icons.confirmation_number_outlined,
            iconColor: const Color(0xFF7B1FA2),
            title: 'Voucher Saya',
            subtitle: availVoucherCount > 0 ? '$availVoucherCount voucher aktif siap digunakan' : 'Lihat riwayat & tukar voucher',
            badge: availVoucherCount > 0
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFF7B1FA2).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                    child: Text('$availVoucherCount', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF7B1FA2))),
                  )
                : null,
            onTap: _openMyVouchersPage,
          ),
          _profileMenuTile(
            icon: Icons.stars_rounded,
            iconColor: JpColors.gold,
            title: 'Riwayat Member Point',
            subtitle: 'Catatan poin masuk dari servis, check-in, & misi',
            onTap: _openPointHistory,
          ),
          _profileMenuTile(
            icon: Icons.fact_check_outlined,
            iconColor: const Color(0xFF3D9680),
            title: 'Check-in & Misi Harian',
            subtitle: 'Kalender streak mingguan & daftar misi poin',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInMissionPage(ctrl: ctrl))),
          ),
          _profileMenuTile(
            icon: Icons.group_add_outlined,
            iconColor: const Color(0xFF6A1B9A),
            title: 'Program Afiliasi & Dompet',
            subtitle: 'Ajak teman & tarik komisi 10% ke e-Wallet/Bank',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: ctrl))),
          ),
          _profileMenuTile(
            icon: Icons.emoji_events_outlined,
            iconColor: Colors.amber[800]!,
            title: 'Peringkat Member (Top 50)',
            subtitle: rank != null ? 'Posisi Anda saat ini: Peringkat #$rank' : 'Lihat leaderboard member 2S',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LeaderboardPage(ctrl: ctrl))),
          ),
        ]),

        _profileSectionLabel('Layanan & Toko'),
        _profileGroupCard([
          _profileMenuTile(
            icon: Icons.build_circle_outlined,
            iconColor: DashTheme.primary,
            title: 'Riwayat Service & Garansi',
            subtitle: 'Cek progres servis, foto Before/After & e-Nota',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceHistoryPage(ctrl: ctrl))),
          ),
          _profileMenuTile(
            icon: Icons.location_on_outlined,
            iconColor: Colors.redAccent,
            title: 'Lokasi Cabang & Rute Peta',
            subtitle: 'OpenStreetMap, jarak GPS & petunjuk arah',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BranchesTemplatePage(ctrl: ctrl))),
          ),
        ]),

        _profileSectionLabel('Pengaturan & Bantuan'),
        _profileGroupCard([
          _profileMenuTile(
            icon: Icons.manage_accounts_outlined,
            iconColor: const Color(0xFF1E56A0),
            title: 'Pengaturan Akun & Profil',
            subtitle: 'Data diri, foto profil, verifikasi Gmail & password',
            onTap: _openProfileSettings,
          ),
          _profileMenuTile(
            icon: Icons.support_agent_outlined,
            iconColor: const Color(0xFF1E8E3E),
            title: 'Bantuan & Aduan',
            subtitle: 'Hubungi Admin 2S Service HP via WhatsApp',
            onTap: _openHelpAndComplaintsWa,
          ),
        ]),

        const SizedBox(height: 18),
        SizedBox(
          height: 46,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.red[700],
              side: BorderSide(color: Colors.red.shade200, width: 1.2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Keluar dari Akun', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader(String title, {VoidCallback? onSeeAll}) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
          if (onSeeAll != null)
            GestureDetector(onTap: onSeeAll, child: const Text('Lihat Semua >', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: DashTheme.primary))),
        ],
      );

  Widget _statCard(IconData icon, Color color, String value, String label) => Expanded(child: _statCardInner(icon, color, value, label));

  Widget _statCardInner(IconData icon, Color color, String value, String label) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: _cardDeco(r: 14),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: DashTheme.textDark)),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: DashTheme.textMuted)),
        ]),
      );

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
}
