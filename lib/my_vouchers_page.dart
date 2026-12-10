import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'auth_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class _VoucherCountdownBadge extends StatefulWidget {
  final DateTime expiresAt;
  const _VoucherCountdownBadge({required this.expiresAt});

  @override
  State<_VoucherCountdownBadge> createState() => _VoucherCountdownBadgeState();
}

class _VoucherCountdownBadgeState extends State<_VoucherCountdownBadge> {
  Timer? _timer;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    _recalc();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _recalc());
  }

  @override
  void didUpdateWidget(covariant _VoucherCountdownBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expiresAt != widget.expiresAt) _recalc();
  }

  void _recalc() {
    final diff = widget.expiresAt.difference(DateTime.now());
    if (!mounted) return;
    setState(() => _left = diff.isNegative ? Duration.zero : diff);
    if (diff.isNegative) _timer?.cancel();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_left <= Duration.zero) {
      return const Text('❌ Masa berlaku habis', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.red));
    }
    final d = _left.inDays;
    final h = (_left.inHours % 24).toString().padLeft(2, '0');
    final m = (_left.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_left.inSeconds % 60).toString().padLeft(2, '0');
    final urgent = d < 3;
    final col = urgent ? Colors.deepOrange : const Color(0xFF1E8E3E);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: col.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: col.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 12, color: col),
          const SizedBox(width: 4),
          Text(
            'Sisa: $d Hr $h:$m:$s',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: col),
          ),
        ],
      ),
    );
  }
}

class MyVouchersPage extends StatefulWidget {
  final AppDataController ctrl;
  final void Function(String category)? onGoToStore;

  const MyVouchersPage({super.key, required this.ctrl, this.onGoToStore});

  @override
  State<MyVouchersPage> createState() => _MyVouchersPageState();
}

class _MyVouchersPageState extends State<MyVouchersPage> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Kode voucher "$code" disalin!')),
    );
  }

  void _showVoucherQrDialog(UserVoucher v) {
    final phone = widget.ctrl.currentUser?.phone ?? '';
    final payload = '2SVOUCHER|$phone|${v.id}|${v.code}';
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Tunjukkan ke Kasir 2S', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: JpColors.navy)),
              const SizedBox(height: 4),
              Text(v.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: JpColors.orange)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: JpColors.gold, width: 2)),
                child: QrImageView(data: payload, version: QrVersions.auto, size: 185, backgroundColor: Colors.white),
              ),
              const SizedBox(height: 10),
              SelectableText(v.code, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1, color: Color(0xFF1E56A0))),
              const SizedBox(height: 6),
              Text('Potongan ${widget.ctrl.formatRupiah(v.discountAmount)} • Min. ${widget.ctrl.formatRupiah(v.minSpend)}', style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
              const SizedBox(height: 6),
              _VoucherCountdownBadge(expiresAt: v.expiresAt),
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup'))),
            ],
          ),
        ),
      ),
    );
  }

  String _fmtDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        if (ctrl.isGuest) {
          return Scaffold(
            backgroundColor: JpColors.creamBg,
            appBar: AppBar(
              backgroundColor: JpColors.creamLight,
              title: const Text('Voucher Saya', style: TextStyle(fontWeight: FontWeight.w900, color: JpColors.navy)),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.confirmation_number_outlined, size: 72, color: JpColors.navyMuted),
                    const SizedBox(height: 12),
                    const Text('Belum Login', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
                    const SizedBox(height: 6),
                    const Text('Login untuk melihat voucher diskon yang kamu miliki.', textAlign: TextAlign.center, style: TextStyle(color: JpColors.navyMuted)),
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: JpColors.orange),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AuthPage(ctrl: ctrl, initialTab: 0))),
                      child: const Text('Login Sekarang'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final allVouchers = ctrl.myUserVouchers;
        final availableVouchers = allVouchers.where((v) => v.isAvailable).toList();
        final historyVouchers = allVouchers.where((v) => !v.isAvailable).toList();

        return Scaffold(
          backgroundColor: JpColors.creamBg,
          appBar: AppBar(
            backgroundColor: JpColors.creamLight,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy),
              onPressed: () => Navigator.pop(context),
            ),
            title: const Text('Voucher Saya', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: JpColors.navy)),
            centerTitle: true,
            bottom: TabBar(
              controller: _tabCtrl,
              indicatorColor: JpColors.orange,
              labelColor: JpColors.orange,
              unselectedLabelColor: JpColors.navyMuted,
              labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              tabs: [
                Tab(text: 'Tersedia (${availableVouchers.length})'),
                Tab(text: 'Riwayat (${historyVouchers.length})'),
              ],
            ),
          ),
          body: JpBackdrop(
            topFuji: false,
            bottomFuji: true,
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                _buildAvailableTab(availableVouchers),
                _buildHistoryTab(historyVouchers),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAvailableTab(List<UserVoucher> list) {
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(color: const Color(0xFFFFF4DC), borderRadius: BorderRadius.circular(20), border: Border.all(color: JpColors.gold)),
                child: const Icon(Icons.confirmation_number_outlined, size: 38, color: JpColors.orange),
              ),
              const SizedBox(height: 14),
              const Text('Belum Ada Voucher Aktif', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: JpColors.navy)),
              const SizedBox(height: 6),
              const Text('Kumpulkan Member Point dan tukarkan dengan voucher diskon belanja atau servis di Store!', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: JpColors.navyMuted, height: 1.4)),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: JpColors.orange),
                onPressed: () {
                  Navigator.pop(context);
                  widget.onGoToStore?.call('Voucher');
                },
                icon: const Icon(Icons.storefront, size: 17),
                label: const Text('Tukar Poin di Store >'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      itemCount: list.length,
      itemBuilder: (_, i) => _voucherTicket(list[i], isHistory: false),
    );
  }

  Widget _buildHistoryTab(List<UserVoucher> list) {
    if (list.isEmpty) {
      return const Center(
        child: Text('Belum ada riwayat voucher yang terpakai / kadaluarsa.', style: TextStyle(color: JpColors.navyMuted)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      itemCount: list.length,
      itemBuilder: (_, i) => _voucherTicket(list[i], isHistory: true),
    );
  }

  Widget _voucherTicket(UserVoucher v, {required bool isHistory}) {
    final discountStr = widget.ctrl.formatRupiah(v.discountAmount);
    final minSpendStr = widget.ctrl.formatRupiah(v.minSpend);

    Color tagColor = const Color(0xFF1E8E3E);
    String tagLabel = 'Tersedia';

    if (v.isUsed) {
      tagColor = const Color(0xFF64748B);
      tagLabel = 'Sudah Digunakan';
    } else if (v.isExpired) {
      tagColor = const Color(0xFFD32F2F);
      tagLabel = 'Kadaluarsa';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isHistory ? const Color(0xFFF8FAFC) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHistory ? const Color(0xFFE2E8F0) : JpColors.gold,
          width: isHistory ? 1 : 1.3,
        ),
        boxShadow: isHistory
            ? []
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: isHistory ? const Color(0xFFE2E8F0) : const Color(0xFFFFF4DC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.confirmation_number_rounded,
                    color: isHistory ? Colors.grey : JpColors.orange,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: tagColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              tagLabel,
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: tagColor),
                            ),
                          ),
                          Text(
                            'Untuk ${v.applicableTo}',
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: JpColors.navyMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        v.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: isHistory ? Colors.grey[700] : JpColors.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Diskon $discountStr • Min. Belanja $minSpendStr',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isHistory ? Colors.grey : JpColors.orange,
                        ),
                      ),
                      if (!isHistory) ...[
                        const SizedBox(height: 5),
                        _VoucherCountdownBadge(expiresAt: v.expiresAt),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, indent: 14, endIndent: 14),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('Kode: ', style: TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                          SelectableText(
                            v.code,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                              color: isHistory ? Colors.grey[600] : const Color(0xFF1E56A0),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        v.isUsed
                            ? 'Dipakai: ${_fmtDate(v.usedAt ?? v.redeemedAt)}${v.usedRef.isNotEmpty ? " • ${v.usedRef}" : ""}'
                            : 'Berlaku s/d: ${_fmtDate(v.expiresAt)}',
                        style: const TextStyle(fontSize: 10, color: JpColors.navyMuted),
                      ),
                    ],
                  ),
                ),
                if (!isHistory) ...[
                  SizedBox(
                    height: 32,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: JpColors.orange),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => _copyCode(v.code),
                      child: const Text('Salin', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: JpColors.orange)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    height: 32,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: JpColors.navy,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: () => _showVoucherQrDialog(v),
                      icon: const Icon(Icons.qr_code_2, size: 15),
                      label: const Text('QR Kasir', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
