import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'auth_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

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
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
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
                if (!isHistory)
                  SizedBox(
                    height: 32,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: JpColors.orange),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: () => _copyCode(v.code),
                      icon: const Icon(Icons.copy, size: 13, color: JpColors.orange),
                      label: const Text('Salin', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: JpColors.orange)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
