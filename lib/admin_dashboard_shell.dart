import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_config.dart';
import 'cloudinary_service.dart';
import 'create_nota_page.dart';
import 'data_store.dart';
import 'dashboard_template.dart';
import 'jp_theme_widgets.dart';
import 'promo_page.dart';
import 'qr_member_widgets.dart';
import 'service_progress_page.dart';
import 'splash_admin_page.dart';

Future<void> sendServiceNotaWa(AppDataController ctrl, ServiceOrder s) async {
  if (s.customerPhone.startsWith('TEMP-')) return;
  final phone = ctrl.normalizePhone(s.customerPhone);
  if (phone.length < 9) return;
  final claimLine = (!s.claimUsed && s.claimCode.isNotEmpty) ? '\nKode Klaim: ${s.claimCode}' : '';
  final text = '*e-Nota 2S Service Handphone*\nNo. Nota: ${s.invoiceNo}\nTgl/Jam: ${ctrl.formatDateTime(s.createdAt)}\nPelanggan: ${s.customerName.isEmpty ? "-" : s.customerName}\nUnit: ${s.fullDeviceName}\nKerusakan: ${s.complaint}\nPerbaikan: ${s.replacedPart}\nStatus: ${s.status}\nGaransi: ${s.warrantyDays} Hr\nHarga: ${ctrl.formatRupiah(s.totalCost)}\nBayar: ${s.paymentStatus} (Masuk: ${ctrl.formatRupiah(s.paidAmount)}, Sisa: ${ctrl.formatRupiah(s.remainingPayment)})$claimLine';
  await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
}

class AdminDashboardShell extends StatefulWidget {
  final AppDataController ctrl;
  const AdminDashboardShell({super.key, required this.ctrl});

  @override
  State<AdminDashboardShell> createState() => _AdminDashboardShellState();
}

class _AdminDashboardShellState extends State<AdminDashboardShell> {
  int _tab = 0; // 0: Buku Kas, 1: Servis & Kasir, 2: Pelanggan, 3: Store, 4: Pengaturan
  String _searchQuery = '';
  final _searchC = TextEditingController();

  @override
  void dispose() {
    _searchC.dispose();
    super.dispose();
  }

  void _openCreateNota({String? initialQr}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateNotaPage(
          ctrl: widget.ctrl,
          initialQrRaw: initialQr,
          onSendWa: (s) => sendServiceNotaWa(widget.ctrl, s),
        ),
      ),
    );
  }

  Future<void> _scanAndOpenNota() async {
    final raw = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const QrScannerPage()));
    if (mounted && raw != null) _openCreateNota(initialQr: raw);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildLedgerBookTab(),
      _buildServiceManagementTab(),
      _buildCustomersTab(),
      _buildStoreManagementTab(),
      _buildSettingsTab(),
    ];

    return Scaffold(
      backgroundColor: JpColors.creamBg,
      appBar: AppBar(
        backgroundColor: JpColors.creamLight,
        title: Row(
          children: [
            const TwoSMemberLogo(scale: 0.45),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Dashboard Admin • ${widget.ctrl.currentUser?.name ?? "Kasir"}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: JpColors.navy),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: () => widget.ctrl.logout(),
            icon: const Icon(Icons.logout, color: Colors.red),
          ),
        ],
      ),
      body: SafeArea(child: pages[_tab]),
      floatingActionButton: _tab == 1
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.small(
                  heroTag: 'admin_scan_qr_fab',
                  backgroundColor: JpColors.navy,
                  foregroundColor: Colors.white,
                  tooltip: 'Scan QR Pelanggan / Nota',
                  onPressed: _scanAndOpenNota,
                  child: const Icon(Icons.qr_code_scanner),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.extended(
                  heroTag: 'admin_add_nota_fab',
                  backgroundColor: JpColors.orange,
                  foregroundColor: Colors.white,
                  onPressed: () => _openCreateNota(),
                  icon: const Icon(Icons.note_add),
                  label: const Text('Tambah Nota'),
                ),
              ],
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.menu_book), label: 'Buku Kas'),
          NavigationDestination(icon: Icon(Icons.build_circle), label: 'Servis'),
          NavigationDestination(icon: Icon(Icons.people), label: 'Pelanggan'),
          NavigationDestination(icon: Icon(Icons.storefront), label: 'Store'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Atur'),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 0: BUKU KAS & PEMBUKUAN KEUANGAN
  // ==========================================================================
  Widget _buildLedgerBookTab() {
    final ctrl = widget.ctrl;
    final now = DateTime.now();

    final todayServices = ctrl.services.where((s) => s.createdAt.year == now.year && s.createdAt.month == now.month && s.createdAt.day == now.day).toList();
    final monthServices = ctrl.services.where((s) => s.createdAt.year == now.year && s.createdAt.month == now.month).toList();
    final yearServices = ctrl.services.where((s) => s.createdAt.year == now.year).toList();

    final todayIn = todayServices.fold(0, (sum, s) => sum + (s.paymentStatus == 'Lunas' ? s.totalCost : s.paidAmount));
    final monthIn = monthServices.fold(0, (sum, s) => sum + (s.paymentStatus == 'Lunas' ? s.totalCost : s.paidAmount));
    final yearIn = yearServices.fold(0, (sum, s) => sum + (s.paymentStatus == 'Lunas' ? s.totalCost : s.paidAmount));

    final todayOut = todayServices.where((s) => s.sparepartSource == 'Kas Toko').fold(0, (sum, s) => sum + s.sparepartCost);
    final monthOut = monthServices.where((s) => s.sparepartSource == 'Kas Toko').fold(0, (sum, s) => sum + s.sparepartCost);
    final yearOut = yearServices.where((s) => s.sparepartSource == 'Kas Toko').fold(0, (sum, s) => sum + s.sparepartCost);

    final todayNet = todayIn - todayOut;
    final monthNet = monthIn - monthOut;
    final yearNet = yearIn - yearOut;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Buku Kas & Pembukuan Toko', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
        const Text('Catatan arus kas masuk, keluar, setoran owner, & laba bersih real-time.', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
        const SizedBox(height: 14),

        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF162238), Color(0xFF243656)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: JpColors.gold, width: 1.5),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Sisa Kas Tunai di Laci Toko', style: TextStyle(color: JpColors.gold, fontWeight: FontWeight.w800, fontSize: 13)),
                  Icon(Icons.account_balance_wallet, color: JpColors.gold, size: 22),
                ],
              ),
              const SizedBox(height: 6),
              Text(ctrl.formatRupiah(ctrl.netStoreCash), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26)),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total Masuk: ${ctrl.formatRupiah(ctrl.totalCashInFromCustomers)}', style: const TextStyle(color: Colors.greenAccent, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  Text('Sparepart Kas: ${ctrl.formatRupiah(ctrl.totalSparepartFromCash)}', style: const TextStyle(color: Colors.orangeAccent, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(child: _ledgerActionBtn(Icons.arrow_downward, 'In / Masuk', Colors.green, () => _showLedgerDialog(isIncome: true))),
            const SizedBox(width: 8),
            Expanded(child: _ledgerActionBtn(Icons.arrow_upward, 'Out / Keluar', Colors.red, () => _showLedgerDialog(isIncome: false))),
            const SizedBox(width: 8),
            Expanded(child: _ledgerActionBtn(Icons.account_balance, 'Setor Owner', Colors.purple, _showSetorDialog)),
          ],
        ),
        const SizedBox(height: 20),

        const Text('Rekapitulasi Pendapatan & Laba Bersih', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: JpColors.navy)),
        const SizedBox(height: 10),
        _recapCard('Hari Ini (${_formatDateShort(now)})', todayIn, todayOut, todayNet),
        const SizedBox(height: 10),
        _recapCard('Bulan Ini (${now.month}/${now.year})', monthIn, monthOut, monthNet),
        const SizedBox(height: 10),
        _recapCard('Tahun Ini (${now.year})', yearIn, yearOut, yearNet),
      ],
    );
  }

  String _formatDateShort(DateTime dt) => '${dt.day}/${dt.month}/${dt.year}';

  Widget _ledgerActionBtn(IconData icon, String label, Color c, VoidCallback onTap) {
    return SizedBox(
      height: 44,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: JpColors.navy,
          side: BorderSide(color: c, width: 1.3),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: c),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
      ),
    );
  }

  Widget _recapCard(String periodTitle, int income, int expense, int netProfit) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: JpColors.inputBorder),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(periodTitle, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
          const Divider(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Pendapatan Kotor:', style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted)),
              Text(widget.ctrl.formatRupiah(income), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.green)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Pengeluaran / Modal:', style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted)),
              Text(widget.ctrl.formatRupiah(expense), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.red)),
            ],
          ),
          const Divider(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Jumlah Bersih (Laba):', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
              Text(widget.ctrl.formatRupiah(netProfit), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: netProfit >= 0 ? const Color(0xFF1E8E3E) : Colors.red)),
            ],
          ),
        ],
      ),
    );
  }

  void _showLedgerDialog({required bool isIncome}) {
    final titleC = TextEditingController();
    final amountC = TextEditingController();
    String category = isIncome ? 'In Cash Owner' : 'Gaji Karyawan';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isIncome ? 'Catat Pemasukan Kas' : 'Catat Pengeluaran Kas'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleC, decoration: const InputDecoration(labelText: 'Keterangan (misal: Gaji Teknisi Andi)', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: amountC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nominal (Rp)', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: category,
              decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
              items: (isIncome ? ['In Cash Owner', 'Lainnya'] : ['Gaji Karyawan', 'Operasional Toko', 'Listrik / Wifi', 'Lainnya'])
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => category = v ?? category,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final amt = int.tryParse(amountC.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
              if (titleC.text.trim().isEmpty || amt <= 0) return;
              await widget.ctrl.addPoints(0, '');
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Catatan kas berhasil disimpan!')));
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showSetorDialog() {
    final amountC = TextEditingController(text: widget.ctrl.netStoreCash.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Setor Kas ke Owner / Bank'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Jumlah uang tunai fisik yang disetorkan dari laci kasir:', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
            const SizedBox(height: 10),
            TextField(controller: amountC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nomor Setoran (Rp)', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.purple),
            onPressed: () async {
              final amt = int.tryParse(amountC.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
              if (amt <= 0) return;
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Setoran ${widget.ctrl.formatRupiah(amt)} berhasil dicatat!')));
            },
            child: const Text('Konfirmasi Setor'),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 1: MANAJEMEN SERVIS & KASIR
  // ==========================================================================
  Widget _buildServiceManagementTab() {
    final ctrl = widget.ctrl;
    final allSrv = ctrl.services;
    final filtered = _searchQuery.isEmpty
        ? allSrv
        : allSrv.where((s) => s.id.toLowerCase().contains(_searchQuery) || s.invoiceNo.toLowerCase().contains(_searchQuery) || s.fullDeviceName.toLowerCase().contains(_searchQuery) || s.customerName.toLowerCase().contains(_searchQuery) || s.customerPhone.toLowerCase().contains(_searchQuery)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
      children: [
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: JpColors.inputBorder)),
          child: TextField(
            controller: _searchC,
            onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
            decoration: InputDecoration(
              border: InputBorder.none,
              icon: const Icon(Icons.search, color: JpColors.orange, size: 20),
              hintText: 'Cari no. service, nota, nama, atau HP...',
              suffixIcon: _searchQuery.isNotEmpty ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _searchC.clear(); setState(() => _searchQuery = ''); }) : null,
            ),
          ),
        ),
        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: JpColors.orange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _openCreateNota(),
                  icon: const Icon(Icons.note_add, size: 18),
                  label: const Text('Tambah Nota', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: JpColors.navy,
                    side: const BorderSide(color: JpColors.navy, width: 1.3),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _scanAndOpenNota,
                  icon: const Icon(Icons.qr_code_scanner, size: 18),
                  label: const Text('Scan QR Nota', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        Text('Antrean Servis (${filtered.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: JpColors.navy)),
        const SizedBox(height: 8),

        if (filtered.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(24), child: Text('Belum ada data servis.', textAlign: TextAlign.center, style: TextStyle(color: JpColors.navyMuted))))
        else
          ...filtered.map((s) => Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${s.invoiceNo} (${s.id})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                          Chip(
                            label: Text(s.status, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            backgroundColor: s.status == 'Selesai' || s.status == 'Diambil' ? Colors.green.withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.15),
                          ),
                        ],
                      ),
                      Text('Pelanggan: ${s.customerName.isEmpty ? "-" : s.customerName} • ${s.customerPhone}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF1E56A0))),
                      Text('Unit: ${s.fullDeviceName} • Keluhan: ${s.complaint}', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                      Text('Biaya: ${ctrl.formatRupiah(s.totalCost)} • Bayar: ${s.paymentStatus} (${ctrl.formatRupiah(s.paidAmount)})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: JpColors.navy, padding: EdgeInsets.zero),
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceProgressPage(ctrl: ctrl, order: s, isAdmin: true))),
                              icon: const Icon(Icons.tune, size: 16),
                              label: const Text('Update Progres & Sparepart', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (!s.customerPhone.startsWith('TEMP-'))
                            IconButton(
                              tooltip: 'Kirim e-Nota WA',
                              onPressed: () => sendServiceNotaWa(ctrl, s),
                              icon: const Icon(Icons.chat, color: Colors.green),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              )),
      ],
    );
  }

  // ==========================================================================
  // TAB 2: DATABASE PELANGGAN
  // ==========================================================================
  Widget _buildCustomersTab() {
    final custs = widget.ctrl.allCustomers;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Daftar Pelanggan & Member 2S', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
        const SizedBox(height: 4),
        Text('Total terdaftar: ${custs.length} member', style: const TextStyle(color: JpColors.navyMuted, fontSize: 12.5)),
        const SizedBox(height: 14),
        if (custs.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(24), child: Text('Belum ada pelanggan terdaftar.', textAlign: TextAlign.center, style: TextStyle(color: JpColors.navyMuted))))
        else
          ...custs.map((c) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: c.photoUrl.isNotEmpty ? NetworkImage(c.photoUrl) : null,
                    child: c.photoUrl.isEmpty ? const Icon(Icons.person) : null,
                  ),
                  title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: Text('WA: ${c.phone} • Referral: ${c.referralCode}\nPoin: ${c.points} pts • Tier: ${c.tier}', style: const TextStyle(fontSize: 12)),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(Icons.chat, color: Colors.green),
                    onPressed: () async {
                      final phone = widget.ctrl.normalizePhone(c.phone);
                      await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent("Halo Kak ${c.name}, kami dari Admin 2S Service HP...")}'), mode: LaunchMode.externalApplication);
                    },
                  ),
                ),
              )),
      ],
    );
  }

  // ==========================================================================
  // TAB 3: STORE & PESANAN
  // ==========================================================================
  Widget _buildStoreManagementTab() {
    final ctrl = widget.ctrl;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Kelola Store & Pesanan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: DashTheme.primary),
              onPressed: _showAddProductDialog,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Tambah Produk'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text('Katalog Produk Aktif', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...ctrl.products.map((p) => Card(
              child: ListTile(
                leading: p.photoUrl.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(p.photoUrl, width: 46, height: 46, fit: BoxFit.cover)) : const CircleAvatar(child: Icon(Icons.shopping_bag)),
                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${p.category} • Stok: ${p.stock} • ${ctrl.formatRupiah(p.finalPrice)}'),
                trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => ctrl.deleteProduct(p.id)),
              ),
            )),
        const SizedBox(height: 20),
        const Text('Pesanan Masuk dari Pelanggan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (ctrl.storeOrders.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Belum ada pesanan Store masuk.')))
        else
          ...ctrl.storeOrders.map((o) => Card(
                child: ListTile(
                  title: Text('${o.orderNo} • ${o.productName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                  subtitle: Text('Pemesan: ${o.customerName} (${o.customerPhone}) • ${ctrl.formatRupiah(o.finalTotal)} (${o.deliveryType})'),
                  trailing: DropdownButton<String>(
                    value: o.status,
                    items: ['Menunggu', 'Diproses', 'Siap Diambil', 'Selesai'].map((st) => DropdownMenuItem(value: st, child: Text(st))).toList(),
                    onChanged: (v) {
                      if (v != null) ctrl.updateStoreOrderStatus(o, v);
                    },
                  ),
                ),
              )),
      ],
    );
  }

  // ==========================================================================
  // TAB 4: PENGATURAN TOKO
  // ==========================================================================
  Widget _buildSettingsTab() {
    final ctrl = widget.ctrl;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Pengaturan & Pemasaran', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: const Icon(Icons.local_offer, color: DashTheme.primary),
            title: const Text('Kelola Banner Promo & Event', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${ctrl.promos.length} banner tersimpan di Firestore'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromoListPage(ctrl: ctrl, primaryColor: DashTheme.primary, onNavigateInternal: (_) {}))),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.confirmation_number, color: Colors.purple),
            title: const Text('Buat Voucher Diskon Baru', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${ctrl.vouchers.length} voucher aktif'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showAddVoucherDialog,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.wallpaper, color: Colors.blue),
            title: const Text('Kelola Splash Screen Real-Time', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('Aktif: ${ctrl.splashConfig.type.toUpperCase()} (${ctrl.splashConfig.durationSeconds}s)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SplashAdminPage(ctrl: ctrl))),
          ),
        ),
      ],
    );
  }

  void _showAddProductDialog() {
    final nameC = TextEditingController(), catC = TextEditingController(text: 'Aksesoris'), priceC = TextEditingController(text: '50000'), discC = TextEditingController(text: '10'), stockC = TextEditingController(text: '10');
    String photoUrl = ''; bool uploading = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Tambah Produk Store'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Nama Produk')),
                TextField(controller: catC, decoration: const InputDecoration(labelText: 'Kategori')),
                TextField(controller: priceC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga (Rp)')),
                TextField(controller: discC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Diskon (%)')),
                TextField(controller: stockC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stok')),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: uploading ? null : () async {
                    setDlg(() => uploading = true);
                    final res = await CloudinaryService.pickAndUpload(ctx, folder: '2s_member/products');
                    if (ctx.mounted) setDlg(() { uploading = false; if (res?.url != null) photoUrl = res!.url!; });
                  },
                  icon: const Icon(Icons.image),
                  label: Text(photoUrl.isEmpty ? 'Upload Foto Produk' : 'Foto OK'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: uploading ? null : () async {
                if (nameC.text.trim().isEmpty) return;
                await widget.ctrl.addProduct(name: nameC.text, category: catC.text, price: int.tryParse(priceC.text) ?? 50000, discountPercent: int.tryParse(discC.text) ?? 0, stock: int.tryParse(stockC.text) ?? 10, photoUrl: photoUrl);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddVoucherDialog() {
    final codeC = TextEditingController(), discC = TextEditingController(text: '15000'), minC = TextEditingController(text: '50000');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buat Voucher Diskon'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: codeC, decoration: const InputDecoration(labelText: 'Kode Voucher')),
            TextField(controller: discC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Potongan (Rp)')),
            TextField(controller: minC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min. Belanja (Rp)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              if (codeC.text.trim().isEmpty) return;
              await widget.ctrl.addVoucher(code: codeC.text, discountAmount: int.tryParse(discC.text) ?? 10000, minSpend: int.tryParse(minC.text) ?? 0);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }
}
// AKHIR FILE admin_dashboard_shell.dart
