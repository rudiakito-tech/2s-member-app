import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'admin_affiliate_page.dart';
import 'admin_branches_page.dart';
import 'admin_loyalty_page.dart';
import 'app_config.dart';
import 'cloudinary_service.dart';
import 'create_nota_page.dart';
import 'data_store.dart';
import 'dashboard_template.dart' show DashTheme;
import 'home_header_admin_page.dart';
import 'jp_theme_widgets.dart';
import 'notification_page.dart';
import 'promo_page.dart';
import 'qr_member_widgets.dart';
import 'service_detail_page.dart';
import 'service_progress_page.dart';
import 'splash_admin_page.dart';

Future<void> sendServiceNotaWa(AppDataController ctrl, ServiceOrder s) async {
  if (s.customerPhone.startsWith('TEMP-')) return;
  final phone = ctrl.normalizePhone(s.customerPhone);
  if (phone.length < 9) return;
  final claimLine = (!s.claimUsed && s.claimCode.isNotEmpty) ? '\nKode Klaim: ${s.claimCode}' : '';
  final voucherLine = s.hasVoucher ? '\nVoucher: ${s.voucherCode} (-${ctrl.formatRupiah(s.voucherDiscount)})' : '';
  final text = '*e-Nota 2S Service Handphone*\nNo. Nota: ${s.invoiceNo}\nTgl/Jam: ${ctrl.formatDateTime(s.createdAt)}\nPelanggan: ${s.customerName.isEmpty ? "-" : s.customerName}\nUnit: ${s.fullDeviceName}\nKerusakan: ${s.complaint}\nPerbaikan: ${s.replacedPart}\nStatus: ${s.status}\nGaransi: ${s.warrantyDays} Hr$voucherLine\nHarga: ${ctrl.formatRupiah(s.totalCost)}\nBayar: ${s.paymentStatus} (Masuk: ${ctrl.formatRupiah(s.paidAmount)}, Sisa: ${ctrl.formatRupiah(s.remainingPayment)})$claimLine';
  await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
}

class _DailyAuditEntry {
  final DateTime date;
  final String title;
  final String subtitle;
  final String badge;
  final Color color;
  final int amount;
  final bool isPositive;
  final String categoryType;
  final String? ledgerId;

  const _DailyAuditEntry({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.color,
    required this.amount,
    required this.isPositive,
    required this.categoryType,
    this.ledgerId,
  });
}

class AdminDashboardShell extends StatefulWidget {
  final AppDataController ctrl;
  const AdminDashboardShell({super.key, required this.ctrl});

  @override
  State<AdminDashboardShell> createState() => _AdminDashboardShellState();
}

class _AdminDashboardShellState extends State<AdminDashboardShell> {
  int _tab = 0;
  String _searchQuery = '';
  String _serviceFilter = 'ALL'; // ALL | PROCESS | DONE | UNPAID | VOUCHER
  final _searchC = TextEditingController();

  String _ledgerFilterMode = 'today';
  String _ledgerTypeFilter = 'ALL';
  DateTime _selectedDate = DateTime.now();
  DateTimeRange? _selectedRange;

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
                  tooltip: 'Scan QR Pelanggan / Nota / Voucher',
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

  (DateTime?, DateTime?, String) _resolveFilterRange() {
    final now = DateTime.now();
    if (_ledgerFilterMode == 'today') {
      final d = DateTime(now.year, now.month, now.day);
      return (d, d, 'Hari Ini (${_formatDateShort(d)})');
    }
    if (_ledgerFilterMode == 'date') {
      final d = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
      return (d, d, 'Tanggal ${_formatDateShort(d)}');
    }
    if (_ledgerFilterMode == 'month') {
      final start = DateTime(now.year, now.month, 1);
      final end = DateTime(now.year, now.month + 1, 0);
      return (start, end, 'Bulan Ini (${now.month.toString().padLeft(2, '0')}/${now.year})');
    }
    if (_ledgerFilterMode == 'range' && _selectedRange != null) {
      final s = DateTime(_selectedRange!.start.year, _selectedRange!.start.month, _selectedRange!.start.day);
      final e = DateTime(_selectedRange!.end.year, _selectedRange!.end.month, _selectedRange!.end.day);
      return (s, e, '${_formatDateShort(s)} - ${_formatDateShort(e)}');
    }
    return (null, null, 'Semua Periode');
  }

  bool _isWithinRange(DateTime dt, DateTime? start, DateTime? end) {
    if (start != null && dt.isBefore(DateTime(start.year, start.month, start.day))) return false;
    if (end != null) {
      final endExcl = DateTime(end.year, end.month, end.day).add(const Duration(days: 1));
      if (!dt.isBefore(endExcl)) return false;
    }
    return true;
  }

  Future<void> _pickSingleDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2023),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _ledgerFilterMode = 'date';
      });
    }
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: _selectedRange ?? DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
    );
    if (picked != null) {
      setState(() {
        _selectedRange = picked;
        _ledgerFilterMode = 'range';
      });
    }
  }

  List<_DailyAuditEntry> _buildAuditEntries(DateTime? start, DateTime? end) {
    final ctrl = widget.ctrl;
    final items = <_DailyAuditEntry>[];

    for (final s in ctrl.services) {
      if (!_isWithinRange(s.createdAt, start, end)) continue;
      final paid = ctrl.servicePaidAmount(s);
      final nonCash = ctrl.isNonCashPayment(s.paymentMethod);

      if (paid > 0) {
        items.add(_DailyAuditEntry(
          date: s.createdAt,
          title: 'Servis ${s.invoiceNo} • ${s.fullDeviceName}',
          subtitle: '${s.customerName.isEmpty ? s.customerPhone : s.customerName} • ${s.paymentStatus} (${s.paymentMethod})',
          badge: nonCash ? 'NON-TUNAI' : 'TUNAI SERVIS',
          color: nonCash ? Colors.blue : Colors.green,
          amount: paid,
          isPositive: true,
          categoryType: 'SERVICE',
        ));
      }

      if (s.sparepartCost > 0) {
        final fromOwner = s.sparepartSource == 'TF dari Owner';
        items.add(_DailyAuditEntry(
          date: s.createdAt,
          title: 'Modal Part ${s.invoiceNo} • ${s.replacedPart}',
          subtitle: 'Sumber: ${s.sparepartSource}${s.sparepartNote.isNotEmpty ? " • ${s.sparepartNote}" : ""}',
          badge: fromOwner ? 'PART OWNER' : 'PART KAS',
          color: fromOwner ? Colors.indigo : Colors.deepOrange,
          amount: s.sparepartCost,
          isPositive: false,
          categoryType: 'SERVICE',
        ));
      }
    }

    for (final l in ctrl.cashLedgers) {
      if (!_isWithinRange(l.createdAt, start, end)) continue;
      final isIn = l.type == 'IN';
      final isOwner = l.type == 'OWNER';
      final isSetor = l.type == 'SETOR';

      Color col = Colors.red;
      String badge = 'KAS KELUAR';
      bool pos = false;
      if (isIn) {
        col = Colors.green;
        badge = 'KAS MASUK';
        pos = true;
      } else if (isOwner) {
        col = Colors.teal;
        badge = 'MODAL OWNER';
        pos = true;
      } else if (isSetor) {
        col = Colors.purple;
        badge = 'SETOR OWNER';
        pos = false;
      }

      items.add(_DailyAuditEntry(
        date: l.createdAt,
        title: l.title,
        subtitle: '${l.category}${l.note.isNotEmpty ? " • ${l.note}" : ""}',
        badge: badge,
        color: col,
        amount: l.amount,
        isPositive: pos,
        categoryType: l.type,
        ledgerId: l.id,
      ));
    }

    items.sort((a, b) => b.date.compareTo(a.date));

    if (_ledgerTypeFilter == 'SERVICE') {
      return items.where((e) => e.categoryType == 'SERVICE').toList();
    }
    if (_ledgerTypeFilter == 'IN') {
      return items.where((e) => e.categoryType == 'IN').toList();
    }
    if (_ledgerTypeFilter == 'OUT') {
      return items.where((e) => e.categoryType == 'OUT').toList();
    }
    if (_ledgerTypeFilter == 'OWNER_SETOR') {
      return items.where((e) => e.categoryType == 'OWNER' || e.categoryType == 'SETOR').toList();
    }
    return items;
  }

  Widget _buildLedgerBookTab() {
    final ctrl = widget.ctrl;
    final (start, end, periodLabel) = _resolveFilterRange();
    final summary = ctrl.calculateFinancialSummary(startDate: start, endDate: end);
    final auditEntries = _buildAuditEntries(start, end);

    final totalCashInAllTime = ctrl.totalCashInFromCustomers + ctrl.totalLedgerIn + ctrl.totalOwnerCashIn;
    final totalCashOutAllTime = ctrl.totalSparepartFromCash + ctrl.totalLedgerOut + ctrl.totalSetorToOwner;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        const Text('Buku Kas & Pembukuan Toko', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
        const Text('Pemisahan akurat antara uang fisik di laci, non-tunai, setoran owner, & laba bersih.', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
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
                  Text('Sisa Kas Tunai di Laci Toko (Real-Time)', style: TextStyle(color: JpColors.gold, fontWeight: FontWeight.w800, fontSize: 13)),
                  Icon(Icons.account_balance_wallet, color: JpColors.gold, size: 22),
                ],
              ),
              const SizedBox(height: 6),
              Text(ctrl.formatRupiah(ctrl.netStoreCash), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26)),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total Masuk Laci: ${ctrl.formatRupiah(totalCashInAllTime)}', style: const TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.w600)),
                  Text('Total Keluar Laci: ${ctrl.formatRupiah(totalCashOutAllTime)}', style: const TextStyle(color: Colors.orangeAccent, fontSize: 11, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Transfer / QRIS: ${ctrl.formatRupiah(ctrl.totalNonCashInFromCustomers)}', style: const TextStyle(color: Colors.lightBlueAccent, fontSize: 11, fontWeight: FontWeight.w600)),
                  Text('Total Disetor: ${ctrl.formatRupiah(ctrl.totalSetorToOwner)}', style: const TextStyle(color: Colors.purpleAccent, fontSize: 11, fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        Row(
          children: [
            Expanded(child: _ledgerActionBtn(Icons.arrow_downward, 'In / Masuk', Colors.green, () => _showLedgerDialog(isIncome: true))),
            const SizedBox(width: 8),
            Expanded(child: _ledgerActionBtn(Icons.arrow_upward, 'Out / Keluar', Colors.red, () => _showLedgerDialog(isIncome: false))),
            const SizedBox(width: 8),
            Expanded(child: _ledgerActionBtn(Icons.account_balance, 'Setor Owner', Colors.purple, _showSetorDialog)),
          ],
        ),
        const SizedBox(height: 18),

        const Text('Filter Laporan Per Hari / Periode', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip('Hari Ini', _ledgerFilterMode == 'today', () => setState(() => _ledgerFilterMode = 'today')),
              const SizedBox(width: 6),
              _filterChip(_ledgerFilterMode == 'date' ? 'Tgl: ${_formatDateShort(_selectedDate)}' : 'Pilih Tanggal', _ledgerFilterMode == 'date', _pickSingleDate),
              const SizedBox(width: 6),
              _filterChip('Bulan Ini', _ledgerFilterMode == 'month', () => setState(() => _ledgerFilterMode = 'month')),
              const SizedBox(width: 6),
              _filterChip(_ledgerFilterMode == 'range' && _selectedRange != null ? '${_formatDateShort(_selectedRange!.start)}-${_formatDateShort(_selectedRange!.end)}' : 'Rentang Tgl', _ledgerFilterMode == 'range', _pickDateRange),
              const SizedBox(width: 6),
              _filterChip('Semua', _ledgerFilterMode == 'all', () => setState(() => _ledgerFilterMode = 'all')),
            ],
          ),
        ),
        const SizedBox(height: 12),

        _detailedSummaryCard(periodLabel, summary),
        const SizedBox(height: 16),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Rincian Transaksi (${auditEntries.length})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
            Text(periodLabel, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: JpColors.orange)),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip('Semua', _ledgerTypeFilter == 'ALL', () => setState(() => _ledgerTypeFilter = 'ALL')),
              const SizedBox(width: 6),
              _filterChip('Servis', _ledgerTypeFilter == 'SERVICE', () => setState(() => _ledgerTypeFilter = 'SERVICE')),
              const SizedBox(width: 6),
              _filterChip('Kas Masuk', _ledgerTypeFilter == 'IN', () => setState(() => _ledgerTypeFilter = 'IN')),
              const SizedBox(width: 6),
              _filterChip('Kas Keluar', _ledgerTypeFilter == 'OUT', () => setState(() => _ledgerTypeFilter = 'OUT')),
              const SizedBox(width: 6),
              _filterChip('Setor / Modal', _ledgerTypeFilter == 'OWNER_SETOR', () => setState(() => _ledgerTypeFilter = 'OWNER_SETOR')),
            ],
          ),
        ),
        const SizedBox(height: 10),

        if (auditEntries.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Belum ada transaksi pada periode & filter ini.', textAlign: TextAlign.center, style: TextStyle(color: JpColors.navyMuted)),
            ),
          )
        else
          ...auditEntries.map((item) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: item.color.withValues(alpha: 0.14),
                    child: Icon(item.isPositive ? Icons.arrow_downward : Icons.arrow_upward, color: item.color, size: 18),
                  ),
                  title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: JpColors.navy)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: item.color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(6)),
                            child: Text(item.badge, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: item.color)),
                          ),
                          const SizedBox(width: 6),
                          Text(ctrl.formatDateTime(item.date), style: const TextStyle(fontSize: 10.5, color: JpColors.navyMuted)),
                        ],
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${item.isPositive ? "+" : "-"}${ctrl.formatRupiah(item.amount)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: item.color)),
                      if (item.ledgerId != null)
                        IconButton(
                          tooltip: 'Hapus catatan kas',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                          onPressed: () => _confirmDeleteLedger(item.ledgerId!, item.title),
                        ),
                    ],
                  ),
                ),
              )),
      ],
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: selected ? Colors.white : JpColors.navy)),
      selected: selected,
      selectedColor: JpColors.orange,
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? JpColors.orange : JpColors.inputBorder),
      onSelected: (_) => onTap(),
    );
  }

  Widget _detailedSummaryCard(String periodTitle, Map<String, int> m) {
    final ctrl = widget.ctrl;
    final netProfit = m['netProfit'] ?? 0;
    final cashDelta = m['cashDrawerDelta'] ?? 0;

    Widget rowLine(String label, int val, {Color color = JpColors.navy, bool bold = false, String prefix = ''}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: bold ? 13 : 12, fontWeight: bold ? FontWeight.w900 : FontWeight.w600, color: bold ? JpColors.navy : JpColors.navyMuted))),
            Text('$prefix${ctrl.formatRupiah(val)}', style: TextStyle(fontSize: bold ? 13.5 : 12.5, fontWeight: bold ? FontWeight.w900 : FontWeight.w700, color: color)),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.98),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: JpColors.inputBorder, width: 1.2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Rekap & Hitungan Laba Bersih', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: JpColors.orange.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                child: Text(periodTitle, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: JpColors.orange)),
              ),
            ],
          ),
          const Divider(height: 16),
          rowLine('• Servis Tunai (Cash)', m['srvCashIn'] ?? 0, color: Colors.green),
          rowLine('• Servis Non-Tunai (TF / QRIS)', m['srvNonCashIn'] ?? 0, color: Colors.blue),
          rowLine('• Pemasukan Kas Lainnya [IN]', m['ledIn'] ?? 0, color: Colors.green),
          rowLine('Total Pendapatan Kotor', m['grossIncome'] ?? 0, color: Colors.green, bold: true),
          const Divider(height: 14),
          rowLine('• Sparepart (dari Kas Toko)', m['spCash'] ?? 0, color: Colors.red),
          rowLine('• Sparepart (TF dari Owner)', m['spOwner'] ?? 0, color: Colors.indigo),
          rowLine('• Pengeluaran Ops / Gaji [OUT]', m['ledOut'] ?? 0, color: Colors.red),
          rowLine('Total Modal & Beban Usaha', m['totalExpense'] ?? 0, color: Colors.red, bold: true),
          const Divider(height: 16),
          rowLine('LABA BERSIH USAHA', netProfit, color: netProfit >= 0 ? const Color(0xFF1E8E3E) : Colors.red, bold: true),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFF6F8FC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE1E8F2))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Mutasi Kas Fisik Laci (Periode Terpilih)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                const SizedBox(height: 4),
                rowLine('+ Uang Masuk Laci (Servis Tunai + IN + Modal)', m['cashInDrawer'] ?? 0, color: Colors.teal),
                rowLine('  (Modal Owner masuk: ${ctrl.formatRupiah(m['ledOwner'] ?? 0)})', m['ledOwner'] ?? 0, color: Colors.teal),
                rowLine('- Uang Keluar Laci (Part Kas + OUT + Setor)', m['cashOutDrawer'] ?? 0, color: Colors.deepOrange),
                rowLine('  (Setor ke Owner: ${ctrl.formatRupiah(m['ledSetor'] ?? 0)})', m['ledSetor'] ?? 0, color: Colors.purple),
                const Divider(height: 10),
                rowLine('Selisih Kas Laci Periode Ini', cashDelta, color: cashDelta >= 0 ? JpColors.navy : Colors.red, bold: true, prefix: cashDelta > 0 ? '+' : ''),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateShort(DateTime dt) => '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  Widget _ledgerActionBtn(IconData icon, String label, Color c, VoidCallback onTap) {
    return SizedBox(
      height: 44,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: JpColors.navy,
          side: BorderSide(color: c, width: 1.3),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: c),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
      ),
    );
  }

  void _showLedgerDialog({required bool isIncome}) {
    final titleC = TextEditingController();
    final amountC = TextEditingController();
    final noteC = TextEditingController();
    String category = isIncome ? 'Penjualan / Jasa Non-Nota' : 'Gaji Karyawan';
    String ledgerType = isIncome ? 'IN' : 'OUT';
    DateTime pickedDate = DateTime.now();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isIncome ? 'Catat Kas Masuk' : 'Catat Kas Keluar'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isIncome) ...[
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'IN', label: Text('Pemasukan Usaha')),
                      ButtonSegment(value: 'OWNER', label: Text('Modal Owner')),
                    ],
                    selected: {ledgerType},
                    onSelectionChanged: (v) => setDlg(() {
                      ledgerType = v.first;
                      category = ledgerType == 'OWNER' ? 'In Cash Owner' : 'Penjualan / Jasa Non-Nota';
                    }),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    ledgerType == 'IN' ? 'Menambah Kas Laci & dihitung sebagai Pendapatan/Laba.' : 'Menambah Kas Laci saja (tidak dihitung omzet/laba).',
                    style: const TextStyle(fontSize: 11, color: JpColors.navyMuted),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: titleC,
                  decoration: InputDecoration(labelText: isIncome ? 'Keterangan (misal: Jual Tempered Glass)' : 'Keterangan (misal: Gaji Teknisi Andi)', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(controller: amountC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nominal (Rp)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
                  items: (isIncome
                          ? (ledgerType == 'OWNER' ? ['In Cash Owner', 'Tambahan Modal Kasir'] : ['Penjualan / Jasa Non-Nota', 'Pendapatan Lainnya'])
                          : ['Gaji Karyawan', 'Operasional Toko', 'Listrik / Wifi', 'Beli Alat / Perlengkapan', 'Lainnya'])
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setDlg(() => category = v ?? category),
                ),
                const SizedBox(height: 8),
                TextField(controller: noteC, decoration: const InputDecoration(labelText: 'Catatan (Opsional)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Tanggal: ${_formatDateShort(pickedDate)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    TextButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(context: ctx, initialDate: pickedDate, firstDate: DateTime(2023), lastDate: DateTime.now().add(const Duration(days: 7)));
                        if (d != null) setDlg(() => pickedDate = DateTime(d.year, d.month, d.day, DateTime.now().hour, DateTime.now().minute));
                      },
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: const Text('Ubah Tgl'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                final amt = int.tryParse(amountC.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
                if (titleC.text.trim().isEmpty || amt <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Isi keterangan dan nominal > 0 terlebih dahulu.')));
                  return;
                }
                await widget.ctrl.addCashLedger(title: titleC.text, type: ledgerType, amount: amt, category: category, note: noteC.text, createdAt: pickedDate);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Catatan kas berhasil disimpan ke Firestore!')));
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSetorDialog() {
    final currentCash = widget.ctrl.netStoreCash;
    final amountC = TextEditingController(text: currentCash > 0 ? currentCash.toString() : '');
    final noteC = TextEditingController();
    String tujuan = 'Setor Tunai ke Owner';
    DateTime pickedDate = DateTime.now();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Setor Kas ke Owner / Bank'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sisa kas tunai laci saat ini: ${widget.ctrl.formatRupiah(currentCash)}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: JpColors.navy)),
                const SizedBox(height: 4),
                const Text('Setor mengurangi kas tunai laci, tetapi TIDAK mengurangi laba bersih usaha.', style: TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                const SizedBox(height: 10),
                TextField(
                  controller: amountC,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Nominal Setoran (Rp)',
                    border: const OutlineInputBorder(),
                    suffixIcon: currentCash > 0 ? TextButton(onPressed: () => setDlg(() => amountC.text = currentCash.toString()), child: const Text('Semua', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold))) : null,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: tujuan,
                  decoration: const InputDecoration(labelText: 'Tujuan Setoran', border: OutlineInputBorder()),
                  items: ['Setor Tunai ke Owner', 'Setor ke Rekening Bank', 'Setor Brankas Toko'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) => setDlg(() => tujuan = v ?? tujuan),
                ),
                const SizedBox(height: 8),
                TextField(controller: noteC, decoration: const InputDecoration(labelText: 'Catatan (Opsional)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Tanggal: ${_formatDateShort(pickedDate)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    TextButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(context: ctx, initialDate: pickedDate, firstDate: DateTime(2023), lastDate: DateTime.now().add(const Duration(days: 7)));
                        if (d != null) setDlg(() => pickedDate = DateTime(d.year, d.month, d.day, DateTime.now().hour, DateTime.now().minute));
                      },
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: const Text('Ubah Tgl'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.purple),
              onPressed: () async {
                final amt = int.tryParse(amountC.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
                if (amt <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Masukkan nominal setoran > 0.')));
                  return;
                }
                if (amt > currentCash) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Nominal setor melebihi sisa kas laci (${widget.ctrl.formatRupiah(currentCash)}).')));
                  return;
                }
                await widget.ctrl.addCashLedger(title: tujuan, type: 'SETOR', amount: amt, category: 'Setoran', note: noteC.text, createdAt: pickedDate);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Setoran ${widget.ctrl.formatRupiah(amt)} berhasil dicatat!')));
              },
              child: const Text('Konfirmasi Setor'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteLedger(String id, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Catatan Kas?'),
        content: Text('Yakin hapus "$title"? Saldo kas & laporan akan otomatis dihitung ulang.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) {
      await widget.ctrl.deleteCashLedger(id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Catatan kas dihapus.')));
    }
  }

  Widget _buildServiceManagementTab() {
    final ctrl = widget.ctrl;
    final allSrv = ctrl.services;

    final filteredByChip = allSrv.where((s) {
      if (_serviceFilter == 'PROCESS') {
        return s.status != 'Selesai' && s.status != 'Diambil' && s.status != 'Dibatalkan';
      }
      if (_serviceFilter == 'DONE') {
        return s.status == 'Selesai' || s.status == 'Diambil';
      }
      if (_serviceFilter == 'UNPAID') {
        return s.paymentStatus != 'Lunas' && s.status != 'Dibatalkan';
      }
      if (_serviceFilter == 'VOUCHER') {
        return s.hasVoucher;
      }
      return true;
    }).toList();

    final filtered = _searchQuery.isEmpty
        ? filteredByChip
        : filteredByChip.where((s) =>
            s.id.toLowerCase().contains(_searchQuery) ||
            s.invoiceNo.toLowerCase().contains(_searchQuery) ||
            s.fullDeviceName.toLowerCase().contains(_searchQuery) ||
            s.customerName.toLowerCase().contains(_searchQuery) ||
            s.customerPhone.toLowerCase().contains(_searchQuery) ||
            s.voucherCode.toLowerCase().contains(_searchQuery) ||
            s.voucherTitle.toLowerCase().contains(_searchQuery)).toList();

    final voucherCount = allSrv.where((s) => s.hasVoucher).length;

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
              hintText: 'Cari nota, HP, nama, atau kode voucher...',
              suffixIcon: _searchQuery.isNotEmpty ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _searchC.clear(); setState(() => _searchQuery = ''); }) : null,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip('Semua (${allSrv.length})', _serviceFilter == 'ALL', () => setState(() => _serviceFilter = 'ALL')),
              const SizedBox(width: 6),
              _filterChip('Proses', _serviceFilter == 'PROCESS', () => setState(() => _serviceFilter = 'PROCESS')),
              const SizedBox(width: 6),
              _filterChip('Selesai', _serviceFilter == 'DONE', () => setState(() => _serviceFilter = 'DONE')),
              const SizedBox(width: 6),
              _filterChip('Belum Lunas', _serviceFilter == 'UNPAID', () => setState(() => _serviceFilter = 'UNPAID')),
              const SizedBox(width: 6),
              _filterChip('Pakai Voucher ($voucherCount)', _serviceFilter == 'VOUCHER', () => setState(() => _serviceFilter = 'VOUCHER')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: JpColors.orange, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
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
                  style: OutlinedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: JpColors.navy, side: const BorderSide(color: JpColors.navy, width: 1.3), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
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
          const Card(child: Padding(padding: EdgeInsets.all(24), child: Text('Belum ada data servis yang cocok.', textAlign: TextAlign.center, style: TextStyle(color: JpColors.navyMuted))))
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
                          Expanded(child: Text('${s.invoiceNo} (${s.id})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy))),
                          Chip(label: Text(s.status, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)), backgroundColor: s.status == 'Selesai' || s.status == 'Diambil' ? Colors.green.withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.15)),
                        ],
                      ),
                      Text('Pelanggan: ${s.customerName.isEmpty ? "-" : s.customerName} • ${s.customerPhone}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF1E56A0))),
                      Text('Unit: ${s.fullDeviceName} • Keluhan: ${s.complaint}', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                      Text('Biaya: ${ctrl.formatRupiah(s.totalCost)} • Bayar: ${s.paymentStatus} (${ctrl.formatRupiah(s.paidAmount)}) • ${s.paymentMethod}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      if (s.hasVoucher)
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (s.voucherKind == 'event' ? const Color(0xFF0F766E) : const Color(0xFF7B1FA2)).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '🎟️ ${s.voucherKind == "event" ? "Event" : "Voucher"}: ${s.voucherCode} (-${ctrl.formatRupiah(s.voucherDiscount)})',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: s.voucherKind == 'event' ? const Color(0xFF0F766E) : const Color(0xFF7B1FA2)),
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: JpColors.navy, padding: EdgeInsets.zero),
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceProgressPage(ctrl: ctrl, order: s, isAdmin: true))),
                              icon: const Icon(Icons.tune, size: 16),
                              label: const Text('Update & Voucher', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: 'Lihat Detail Service',
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceDetailPage(ctrl: ctrl, order: s))),
                            icon: const Icon(Icons.visibility_outlined, color: JpColors.orange),
                          ),
                          if (!s.customerPhone.startsWith('TEMP-'))
                            IconButton(tooltip: 'Kirim e-Nota WA', onPressed: () => sendServiceNotaWa(ctrl, s), icon: const Icon(Icons.chat, color: Colors.green)),
                        ],
                      ),
                    ],
                  ),
                ),
              )),
      ],
    );
  }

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
                  leading: CircleAvatar(backgroundImage: c.photoUrl.isNotEmpty ? NetworkImage(c.photoUrl) : null, child: c.photoUrl.isEmpty ? const Icon(Icons.person) : null),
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

  Widget _buildStoreManagementTab() {
    final ctrl = widget.ctrl;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Kelola Store & Pesanan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
            FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: DashTheme.primary), onPressed: _showAddProductDialog, icon: const Icon(Icons.add, size: 16), label: const Text('Tambah Produk')),
          ],
        ),
        const SizedBox(height: 14),
        const Text('Katalog Produk Aktif', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...ctrl.products.map((p) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: p.photoUrl.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(p.photoUrl, width: 46, height: 46, fit: BoxFit.cover)) : const CircleAvatar(child: Icon(Icons.shopping_bag)),
                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${p.category} • Stok: ${p.stock} • ${ctrl.formatRupiah(p.finalPrice)}'),
                trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => ctrl.deleteProduct(p.id)),
              ),
            )),
        const SizedBox(height: 16),
        const Text('Pesanan Masuk dari Pelanggan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (ctrl.storeOrders.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Belum ada pesanan Store masuk.')))
        else
          ...ctrl.storeOrders.map((o) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${o.orderNo} • ${o.productName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                  subtitle: Text('Pemesan: ${o.customerName} (${o.customerPhone}) • ${ctrl.formatRupiah(o.finalTotal)} (${o.deliveryType})'),
                  trailing: DropdownButton<String>(
                    value: o.status,
                    items: ['Menunggu', 'Diproses', 'Siap Diambil', 'Selesai'].map((st) => DropdownMenuItem(value: st, child: Text(st))).toList(),
                    onChanged: (v) { if (v != null) ctrl.updateStoreOrderStatus(o, v); },
                  ),
                ),
              )),
      ],
    );
  }

  Widget _buildSettingsTab() {
    final ctrl = widget.ctrl;
    final activeEventCount = ctrl.eventVouchers.where((e) => e.isCurrentlyValid).length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Pengaturan & Pemasaran', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
        const SizedBox(height: 14),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.notifications_active, color: JpColors.orange),
            title: const Text('Kirim Notifikasi & Promo', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Broadcast ke semua member atau kirim ke nomor tertentu'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminSendNotificationPage(ctrl: ctrl))),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.panorama, color: JpColors.orange),
            title: const Text('Kelola Header Promo Beranda (Ala DANA)', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(ctrl.homeHeaderConfig.hasActiveBanner
                ? 'Aktif • Jarak ${ctrl.homeHeaderConfig.spacerHeight} px'
                : 'Nonaktif • Upload banner promo landscape dengan validasi ukuran'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HomeHeaderAdminPage(ctrl: ctrl))),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.payments_rounded, color: Color(0xFF7B1FA2)),
            title: const Text('Validasi Penarikan Komisi', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${ctrl.pendingWithdrawalsCount} pengajuan menunggu validasi transfer'),
            trailing: ctrl.pendingWithdrawalsCount > 0
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: Colors.deepOrange, borderRadius: BorderRadius.circular(12)),
                    child: Text('${ctrl.pendingWithdrawalsCount}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11.5)),
                  )
                : const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminAffiliatePage(ctrl: ctrl))),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.edit_location_alt, color: Colors.redAccent),
            title: const Text('Kelola Lokasi Cabang & Peta', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${ctrl.branches.length} cabang • OpenStreetMap, Rute & Google Maps'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminBranchesPage(ctrl: ctrl))),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.stars_rounded, color: JpColors.gold),
            title: const Text('Kelola Misi, Check-in & Member Point', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${ctrl.missionConfigs.length} misi • Tabel Sen–Min & Ledger'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminLoyaltyPage(ctrl: ctrl))),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.local_offer, color: DashTheme.primary),
            title: const Text('Kelola Banner Promo & Event', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${ctrl.promos.length} banner tersimpan di Firestore'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromoListPage(ctrl: ctrl, primaryColor: DashTheme.primary, onNavigateInternal: (_) {}))),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.local_activity, color: Color(0xFF0F766E)),
            title: const Text('Kelola Kode Voucher Diskon Event', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${ctrl.eventVouchers.length} kode promo event ($activeEventCount aktif) • Langsung input/scan'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showEventVouchersManager,
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.confirmation_number, color: Colors.purple),
            title: const Text('Buat Voucher Diskon / Tukar Poin Baru', style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${ctrl.vouchers.length} voucher aktif di katalog Store'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showAddVoucherDialog,
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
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

  void _showEventVouchersManager() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => ListenableBuilder(
        listenable: widget.ctrl,
        builder: (ctx, _) {
          final list = widget.ctrl.eventVouchers;
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.78,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Voucher Diskon Event', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: JpColors.navy)),
                              Text('Kode langsung tanpa harus ada di akun member', style: TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                          onPressed: () => _showUpsertEventVoucherDialog(),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Buat Kode', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: list.isEmpty
                          ? const Center(child: Text('Belum ada kode voucher event. Tap "Buat Kode" di atas.', style: TextStyle(color: JpColors.navyMuted)))
                          : ListView.builder(
                              itemCount: list.length,
                              itemBuilder: (_, i) {
                                final ev = list[i];
                                final quotaText = ev.quota < 0 ? 'Kuota ∞ (Dipakai ${ev.usedCount}x)' : 'Terpakai ${ev.usedCount}/${ev.quota}';
                                final expText = ev.expiresAt != null ? 's/d ${_formatDateShort(ev.expiresAt!)}' : 'Tanpa kadaluarsa';
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: ev.isCurrentlyValid ? const Color(0xFF0F766E).withValues(alpha: 0.45) : Colors.grey.shade300)),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(color: const Color(0xFF0F766E).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                                              child: Text(ev.code, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFF0F766E), letterSpacing: 0.6)),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(child: Text(ev.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5))),
                                            Switch(
                                              value: ev.isActive,
                                              onChanged: (_) async {
                                                final err = await widget.ctrl.toggleEventVoucherAdmin(ev);
                                                if (err != null && mounted) {
                                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                                                }
                                              },
                                            ),
                                          ],
                                        ),
                                        Text('Potongan ${widget.ctrl.formatRupiah(ev.discountAmount)} • Min. ${widget.ctrl.formatRupiah(ev.minSpend)} • ${ev.applicableTo}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.orange)),
                                        Text('$quotaText • Maks ${ev.maxPerUser < 0 ? "∞" : "${ev.maxPerUser}x"}/akun • $expText', style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            TextButton.icon(
                                              onPressed: () {
                                                Clipboard.setData(ClipboardData(text: ev.code));
                                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kode "${ev.code}" disalin!')));
                                              },
                                              icon: const Icon(Icons.copy, size: 15),
                                              label: const Text('Salin', style: TextStyle(fontSize: 11.5)),
                                            ),
                                            TextButton.icon(
                                              onPressed: () => _showEventQrDialog(ev),
                                              icon: const Icon(Icons.qr_code_2, size: 16),
                                              label: const Text('QR Event', style: TextStyle(fontSize: 11.5)),
                                            ),
                                            TextButton.icon(
                                              onPressed: () => _showUpsertEventVoucherDialog(existing: ev),
                                              icon: const Icon(Icons.edit, size: 15),
                                              label: const Text('Edit', style: TextStyle(fontSize: 11.5)),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showEventQrDialog(EventVoucher ev) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('QR Promo: ${ev.code}', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            QrImageView(
              data: '2SEVENT|${ev.code}',
              version: QrVersions.auto,
              size: 190,
              backgroundColor: Colors.white,
            ),
            const SizedBox(height: 8),
            Text(ev.title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('Diskon ${widget.ctrl.formatRupiah(ev.discountAmount)} • Min. ${widget.ctrl.formatRupiah(ev.minSpend)}', style: const TextStyle(fontSize: 12, color: JpColors.navyMuted)),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup'))],
      ),
    );
  }

  void _showUpsertEventVoucherDialog({EventVoucher? existing}) {
    final titleC = TextEditingController(text: existing?.title ?? 'Promo Servis Spesial');
    final codeC = TextEditingController(text: existing?.code ?? '');
    final discC = TextEditingController(text: (existing?.discountAmount ?? 25000).toString());
    final minC = TextEditingController(text: (existing?.minSpend ?? 80000).toString());
    final quotaC = TextEditingController(text: (existing?.quota ?? 100).toString());
    final maxUserC = TextEditingController(text: (existing?.maxPerUser ?? 1).toString());
    final validDaysC = TextEditingController(text: existing == null ? '30' : '0');
    final termsC = TextEditingController(text: existing?.terms ?? 'Berlaku selama periode event.');
    String applicableTo = existing?.applicableTo ?? 'Servis';
    bool memberOnly = existing?.memberOnly ?? false;
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Buat Voucher Diskon Event' : 'Edit Voucher Event'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleC, decoration: const InputDecoration(labelText: 'Nama Event / Promo', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: codeC, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Kode Promo (misal: PROMO2S)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: discC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Potongan (Rp)', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: minC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min. Transaksi', border: OutlineInputBorder()))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: quotaC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Kuota Total (-1=∞)', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: maxUserC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Maks/Pelanggan', border: OutlineInputBorder()))),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: validDaysC,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: existing == null ? 'Masa Berlaku (Hari)' : 'Perpanjang Hari (0 = Tetap)',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: ['Semua', 'Servis', 'Store'].contains(applicableTo) ? applicableTo : 'Servis',
                  decoration: const InputDecoration(labelText: 'Berlaku Untuk', border: OutlineInputBorder()),
                  items: ['Servis', 'Semua', 'Store'].map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                  onChanged: (v) => setDlg(() => applicableTo = v ?? 'Servis'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Khusus Pelanggan Bernomor HP (Tolak TEMP)', style: TextStyle(fontSize: 12)),
                  value: memberOnly,
                  onChanged: (v) => setDlg(() => memberOnly = v),
                ),
                TextField(controller: termsC, maxLines: 2, decoration: const InputDecoration(labelText: 'Ketentuan', border: OutlineInputBorder())),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
              onPressed: saving
                  ? null
                  : () async {
                      if (codeC.text.trim().isEmpty) return;
                      setDlg(() => saving = true);
                      final days = int.tryParse(validDaysC.text.trim()) ?? 0;
                      final payload = <String, dynamic>{
                        if (existing != null) 'id': existing.id,
                        'title': titleC.text.trim(),
                        'code': codeC.text.trim().toUpperCase(),
                        'discountAmount': int.tryParse(discC.text.trim()) ?? 0,
                        'minSpend': int.tryParse(minC.text.trim()) ?? 0,
                        'quota': int.tryParse(quotaC.text.trim()) ?? -1,
                        'maxPerUser': int.tryParse(maxUserC.text.trim()) ?? 1,
                        'applicableTo': applicableTo,
                        'memberOnly': memberOnly,
                        'terms': termsC.text.trim(),
                        'isActive': existing?.isActive ?? true,
                        if (days > 0) 'validDays': days else if (existing?.expiresAt != null) 'expiresAtMs': existing!.expiresAt!.millisecondsSinceEpoch,
                      };
                      final err = await widget.ctrl.upsertEventVoucherAdmin(payload);
                      if (ctx.mounted) setDlg(() => saving = false);
                      if (err != null) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err), backgroundColor: Colors.red));
                        return;
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kode voucher event berhasil disimpan!'), backgroundColor: Colors.green));
                    },
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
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
                  onPressed: uploading
                      ? null
                      : () async {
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
              onPressed: uploading
                  ? null
                  : () async {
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
    final titleC = TextEditingController(text: 'Voucher Diskon Rp 20.000');
    final codeC = TextEditingController(text: 'DISKON20K');
    final discC = TextEditingController(text: '20000');
    final minC = TextEditingController(text: '60000');
    final pointCostC = TextEditingController(text: '200');
    final validDaysC = TextEditingController(text: '30');
    final quotaC = TextEditingController(text: '100');
    final maxUserC = TextEditingController(text: '2');
    final termsC = TextEditingController(text: 'Berlaku 30 hari sejak penukaran.');
    String applicableTo = 'Semua';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Buat Voucher Diskon Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleC, decoration: const InputDecoration(labelText: 'Nama / Judul Voucher', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: codeC, decoration: const InputDecoration(labelText: 'Kode Voucher (misal: DISKON20K)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: discC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Potongan (Rp)', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: minC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min. Belanja (Rp)', border: OutlineInputBorder()))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: pointCostC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Biaya Poin (Tukar)', border: OutlineInputBorder(), helperText: '0 = Gratis/Klaim'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: validDaysC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Masa Berlaku (Hari)', border: OutlineInputBorder()))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: quotaC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total Kuota Voucher', border: OutlineInputBorder(), helperText: '-1 = Tanpa Batas'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: maxUserC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Maks Tukar / User', border: OutlineInputBorder()))),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: applicableTo,
                  decoration: const InputDecoration(labelText: 'Berlaku Khusus Transaksi', border: OutlineInputBorder()),
                  items: ['Semua', 'Store', 'Servis'].map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                  onChanged: (v) => setDlg(() => applicableTo = v ?? 'Semua'),
                ),
                const SizedBox(height: 8),
                TextField(controller: termsC, maxLines: 2, decoration: const InputDecoration(labelText: 'Ketentuan Voucher', border: OutlineInputBorder())),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                if (codeC.text.trim().isEmpty) return;
                await widget.ctrl.addVoucher(
                  title: titleC.text.trim(),
                  code: codeC.text.trim().toUpperCase(),
                  discountAmount: int.tryParse(discC.text) ?? 20000,
                  minSpend: int.tryParse(minC.text) ?? 0,
                  pointCost: int.tryParse(pointCostC.text) ?? 0,
                  validDays: int.tryParse(validDaysC.text) ?? 30,
                  quota: int.tryParse(quotaC.text) ?? -1,
                  maxPerUser: int.tryParse(maxUserC.text) ?? 1,
                  applicableTo: applicableTo,
                  terms: termsC.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Voucher baru berhasil ditambahkan ke katalog Store!')),
                  );
                }
              },
              child: const Text('Simpan Voucher'),
            ),
          ],
        ),
      ),
    );
  }
}
