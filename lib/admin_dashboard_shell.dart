import 'package:flutter/material.dart';
import 'app_config.dart';
import 'create_nota_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'promo_page.dart';
import 'qr_member_widgets.dart';
import 'service_progress_page.dart';
import 'splash_admin_page.dart';

class AdminDashboardShell extends StatefulWidget {
  final AppDataController ctrl;
  const AdminDashboardShell({super.key, required this.ctrl});

  @override
  State<AdminDashboardShell> createState() => _AdminDashboardShellState();
}

class _AdminDashboardShellState extends State<AdminDashboardShell> {
  int _tab = 0; // 0: Servis (Antrean & Kas), 1: Pelanggan, 2: Store & Pesanan, 3: Pengaturan Toko (Promo/Splash)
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
            Text(
              'Dashboard Admin • ${widget.ctrl.currentUser?.name ?? "Kasir"}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: JpColors.navy),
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
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              backgroundColor: JpColors.orange,
              foregroundColor: Colors.white,
              onPressed: _scanAndOpenNota,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Scan QR / Nota'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.build_circle), label: 'Servis & Kas'),
          NavigationDestination(icon: Icon(Icons.people), label: 'Pelanggan'),
          NavigationDestination(icon: Icon(Icons.storefront), label: 'Store & Order'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Pengaturan'),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 1: MANAJEMEN SERVIS, PEMBUKUAN KAS & ANTRIAN WORKSHOP
  // ==========================================================================
  Widget _buildServiceManagementTab() {
    final ctrl = widget.ctrl;
    final allSrv = ctrl.services;
    final filtered = _searchQuery.isEmpty
        ? allSrv
        : allSrv.where((s) => s.id.toLowerCase().contains(_searchQuery) || s.invoiceNo.toLowerCase().contains(_searchQuery) || s.fullDeviceName.toLowerCase().contains(_searchQuery) || s.customerName.toLowerCase().contains(_searchQuery) || s.customerPhone.toLowerCase().contains(_searchQuery)).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // KARTU PEMBUKUAN & KAS TOKO REAL-TIME
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: JpColors.navy,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Pembukaan Kas Toko', style: TextStyle(color: JpColors.gold, fontWeight: FontWeight.w900, fontSize: 16)),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: JpColors.orange, foregroundColor: Colors.white),
                    onPressed: () => _openCreateNota(),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Buat Nota'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _bookRow('Uang Masuk dari Pelanggan', ctrl.formatRupiah(ctrl.totalCashInFromCustomers), Colors.greenAccent),
              _bookRow('Belanja Sparepart (Kas Toko)', ctrl.formatRupiah(ctrl.totalSparepartFromCash), Colors.orangeAccent),
              _bookRow('Belanja Sparepart (TF Owner)', ctrl.formatRupiah(ctrl.totalSparepartFromOwner), Colors.blueAccent),
              const Divider(color: Colors.white24, height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Sisa Kas Bersih Toko:', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                  Text(ctrl.formatRupiah(ctrl.netStoreCash), style: const TextStyle(color: JpColors.gold, fontWeight: FontWeight.w900, fontSize: 16)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // SEARCH BAR SERVIS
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
        const SizedBox(height: 14),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Daftar Antrean Servis (${filtered.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: JpColors.navy)),
            TextButton.icon(
              onPressed: _scanAndOpenNota,
              icon: const Icon(Icons.qr_code_scanner, size: 18),
              label: const Text('Scan QR Nota'),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (filtered.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(24), child: Text('Belum ada data servis atau pencarian tidak ditemukan.', textAlign: TextAlign.center, style: TextStyle(color: JpColors.navyMuted))))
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

  Widget _bookRow(String label, String val, Color c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          Text(val, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 13)),
        ]),
      );

  // ==========================================================================
  // TAB 2: DATABASE & DAFTAR PELANGGAN MEMBER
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
  // TAB 3: KATALOG STORE, STOK & PESANAN MASUK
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
  // TAB 4: PENGATURAN TOKO (PROMO, VOUCHER & SPLASH SCREEN)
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
// AKHIR FILE admin_dashboard_shell.dart
