import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_config.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class AffiliateWalletPage extends StatefulWidget {
  final AppDataController ctrl;
  const AffiliateWalletPage({super.key, required this.ctrl});

  @override
  State<AffiliateWalletPage> createState() => _AffiliateWalletPageState();
}

class _AffiliateWalletPageState extends State<AffiliateWalletPage> with SingleTickerProviderStateMixin {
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

  void _showWithdrawSheet() {
    final u = widget.ctrl.currentUser;
    if (u == null) return;

    final balance = widget.ctrl.effectiveAffiliateBalance;
    if (balance < 20000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimal penarikan saldo adalah Rp 20.000.')),
      );
      return;
    }

    final amountC = TextEditingController(text: balance.toString());
    final accountNumC = TextEditingController();
    final holderNameC = TextEditingController(text: u.name);
    String selectedMethod = 'DANA';
    bool requesting = false;

    final methods = [
      {'name': 'DANA', 'category': 'E-Wallet', 'icon': Icons.account_balance_wallet},
      {'name': 'GoPay', 'category': 'E-Wallet', 'icon': Icons.account_balance_wallet},
      {'name': 'ShopeePay', 'category': 'E-Wallet', 'icon': Icons.account_balance_wallet},
      {'name': 'OVO', 'category': 'E-Wallet', 'icon': Icons.account_balance_wallet},
      {'name': 'Bank BCA', 'category': 'Bank', 'icon': Icons.account_balance},
      {'name': 'Bank BRI', 'category': 'Bank', 'icon': Icons.account_balance},
      {'name': 'Bank BNI', 'category': 'Bank', 'icon': Icons.account_balance},
      {'name': 'Bank Mandiri', 'category': 'Bank', 'icon': Icons.account_balance},
      {'name': 'SeaBank', 'category': 'Bank', 'icon': Icons.account_balance},
      {'name': 'Bank Jago', 'category': 'Bank', 'icon': Icons.account_balance},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Icon(Icons.payments_rounded, color: Color(0xFF7B1FA2), size: 24),
                    SizedBox(width: 8),
                    Text('Tarik Saldo Komisi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Saldo komisi tersedia: ${widget.ctrl.formatRupiah(balance)}', style: const TextStyle(fontSize: 12.5, color: JpColors.navyMuted, fontWeight: FontWeight.w600)),
                const Divider(height: 20),

                // METODE PENCAIRAN
                DropdownButtonFormField<String>(
                  value: selectedMethod,
                  decoration: const InputDecoration(labelText: 'Tujuan Pencairan (E-Wallet / Bank)', border: OutlineInputBorder()),
                  items: methods.map((m) {
                    final name = m['name'] as String;
                    final cat = m['category'] as String;
                    return DropdownMenuItem(value: name, child: Text('$name ($cat)'));
                  }).toList(),
                  onChanged: (v) => setDlg(() => selectedMethod = v ?? 'DANA'),
                ),
                const SizedBox(height: 12),

                // NOMOR REKENING / NO HP
                TextField(
                  controller: accountNumC,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: selectedMethod.contains('Bank') ? 'Nomor Rekening Bank' : 'Nomor HP E-Wallet ($selectedMethod)',
                    hintText: selectedMethod.contains('Bank') ? 'Contoh: 1234567890' : 'Contoh: 081234567890',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.credit_card, size: 20),
                  ),
                ),
                const SizedBox(height: 12),

                // ATAS NAMA PEMILIK
                TextField(
                  controller: holderNameC,
                  decoration: const InputDecoration(
                    labelText: 'Nama Lengkap Pemilik Rekening / E-Wallet',
                    hintText: 'Pastikan sesuai nama terdaftar di bank/ewallet',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person, size: 20),
                  ),
                ),
                const SizedBox(height: 12),

                // NOMINAL PENARIKAN
                TextField(
                  controller: amountC,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal Penarikan (Rp)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.monetization_on, size: 20),
                  ),
                ),
                const SizedBox(height: 8),

                // TOMBOL QUICK NOMINAL
                Wrap(
                  spacing: 6,
                  children: [
                    ActionChip(label: const Text('Rp 50.000', style: TextStyle(fontSize: 11)), onPressed: () => setDlg(() => amountC.text = '50000')),
                    ActionChip(label: const Text('Rp 100.000', style: TextStyle(fontSize: 11)), onPressed: () => setDlg(() => amountC.text = '100000')),
                    ActionChip(label: const Text('Tarik Semua', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)), onPressed: () => setDlg(() => amountC.text = balance.toString())),
                  ],
                ),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF0DFC2))),
                  child: const Text('Admin akan memvalidasi dan mentransfer dana secara manual ke akun yang Anda isi dalam 1x24 jam kerja.', style: TextStyle(fontSize: 11, color: JpColors.navyMuted, height: 1.3)),
                ),
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7B1FA2)),
                    onPressed: requesting
                        ? null
                        : () async {
                            final amt = int.tryParse(amountC.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
                            final accNum = accountNumC.text.trim();
                            final accName = holderNameC.text.trim();

                            if (amt < 20000) {
                              ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Minimal penarikan adalah Rp 20.000.')));
                              return;
                            }
                            if (amt > balance) {
                              ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Saldo komisi tidak mencukupi.')));
                              return;
                            }
                            if (accNum.length < 5 || accName.length < 3) {
                              ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Nomor akun dan nama pemilik rekening wajib diisi dengan benar.')));
                              return;
                            }

                            setDlg(() => requesting = true);
                            final err = await widget.ctrl.requestAffiliateWithdrawal(
                              amount: amt,
                              paymentMethod: selectedMethod,
                              accountNumber: accNum,
                              accountHolderName: accName,
                            );

                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(err ?? 'Pengajuan penarikan Rp ${widget.ctrl.formatRupiah(amt)} berhasil diajukan ke Admin!'),
                                  backgroundColor: err == null ? const Color(0xFF1E8E3E) : Colors.red,
                                ),
                              );
                            }
                          },
                    child: requesting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Kirim Pengajuan Penarikan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  BoxDecoration _cardDeco({Color? bg, Color? border, double r = 18}) => BoxDecoration(
        color: (bg ?? Colors.white).withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: border ?? const Color(0xFFF0DFC2), width: 1.2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))],
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        final balance = ctrl.effectiveAffiliateBalance;
        final totalWithdrawn = ctrl.currentUser?.totalAffiliateWithdrawn ?? 0;
        final myWithdrawals = ctrl.myAffiliateWithdrawals;
        final commissionHistories = ctrl.myAffiliateCommissionTransactions;

        return Scaffold(
          body: JpBackdrop(
            topFuji: true,
            bottomFuji: true,
            child: SafeArea(
              child: Column(
                children: [
                  // APP BAR
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: Colors.white.withValues(alpha: 0.92),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                        const Expanded(
                          child: Text('Saldo & Komisi Afiliasi', textAlign: TextAlign.center, style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                        ),
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: Colors.white.withValues(alpha: 0.92),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: 'Bantuan WA',
                            icon: const Icon(Icons.support_agent, size: 20, color: Colors.green),
                            onPressed: () async {
                              final phone = AppConfig.businessWaNumber;
                              final msg = 'Halo Admin 2S Service, saya ingin menanyakan status saldo komisi afiliasi saya.';
                              await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),

                  // KARTU SALDO UTAMA
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF6A1B9A), Color(0xFF4A148C)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: JpColors.gold, width: 1.5),
                        boxShadow: [
                          BoxShadow(color: const Color(0xFF6A1B9A).withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 5)),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Saldo Komisi Siap Tarik', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                              Icon(Icons.account_balance_wallet, color: JpColors.gold, size: 22),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(ctrl.formatRupiah(balance), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Sudah Dicairkan: ${ctrl.formatRupiah(totalWithdrawn)}', style: const TextStyle(color: Color(0xFFFFE082), fontSize: 11, fontWeight: FontWeight.w600)),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: JpColors.gold,
                                  foregroundColor: JpColors.navy,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                onPressed: _showWithdrawSheet,
                                icon: const Icon(Icons.arrow_circle_up_rounded, size: 16),
                                label: const Text('Tarik Dana', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // TAB BAR
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFF0DFC2))),
                    child: TabBar(
                      controller: _tabCtrl,
                      indicatorColor: const Color(0xFF6A1B9A),
                      labelColor: const Color(0xFF6A1B9A),
                      unselectedLabelColor: JpColors.navyMuted,
                      labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                      tabs: [
                        Tab(text: 'Riwayat Penarikan (${myWithdrawals.length})'),
                        const Tab(text: 'Rincian Komisi Masuk'),
                      ],
                    ),
                  ),

                  // TAB CONTENT
                  Expanded(
                    child: TabBarView(
                      controller: _tabCtrl,
                      children: [
                        // TAB 1: RIWAYAT PENARIKAN DANA
                        myWithdrawals.isEmpty
                            ? const Center(child: Text('Belum ada riwayat penarikan dana.', style: TextStyle(color: JpColors.navyMuted)))
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                                itemCount: myWithdrawals.length,
                                itemBuilder: (_, i) => _withdrawalCard(myWithdrawals[i]),
                              ),

                        // TAB 2: RINCIAN KOMISI MASUK DARI TRANSAKSI REFERRAL
                        commissionHistories.isEmpty
                            ? const Center(child: Text('Belum ada komisi masuk dari transaksi teman.', style: TextStyle(color: JpColors.navyMuted)))
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                                itemCount: commissionHistories.length,
                                itemBuilder: (_, i) {
                                  final item = commissionHistories[i];
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    child: ListTile(
                                      leading: const CircleAvatar(
                                        backgroundColor: Color(0xFFE8F5E9),
                                        child: Icon(Icons.group_add, color: Color(0xFF2E7D32), size: 18),
                                      ),
                                      title: Text(item.description, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: JpColors.navy)),
                                      subtitle: Text(ctrl.formatDateTime(item.createdAt), style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                                      trailing: Text(
                                        '+${ctrl.formatRupiah(item.points * 100)}',
                                        style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF1E8E3E), fontSize: 13),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _withdrawalCard(AffiliateWithdrawal w) {
    Color statusBg = Colors.orange.withValues(alpha: 0.15);
    Color statusFg = Colors.deepOrange;
    IconData statusIcon = Icons.hourglass_top_rounded;

    if (w.isCompleted) {
      statusBg = const Color(0xFFE6F6EC);
      statusFg = const Color(0xFF1E8E3E);
      statusIcon = Icons.check_circle_rounded;
    } else if (w.isRejected) {
      statusBg = const Color(0xFFFDECEC);
      statusFg = Colors.red;
      statusIcon = Icons.cancel_rounded;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: _cardDeco(r: 16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(w.withdrawalNo, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: JpColors.navy)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 12, color: statusFg),
                      const SizedBox(width: 4),
                      Text(w.status, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: statusFg)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(widget.ctrl.formatRupiah(w.amount), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
            const SizedBox(height: 4),
            Text('Tujuan: ${w.paymentMethod} • ${w.accountNumber}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1E56A0))),
            Text('Atas Nama: ${w.accountHolderName}', style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
            const SizedBox(height: 4),
            Text('Waktu Diajukan: ${widget.ctrl.formatDateTime(w.createdAt)}', style: const TextStyle(fontSize: 10.5, color: JpColors.navyMuted)),
            if (w.adminNote.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)),
                child: Text('Catatan Admin: ${w.adminNote}', style: const TextStyle(fontSize: 11, color: JpColors.navy, fontWeight: FontWeight.w600)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
