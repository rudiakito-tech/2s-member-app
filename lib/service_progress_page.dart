import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'photo_viewer_page.dart';
import 'qr_member_widgets.dart';
import 'service_nota_page.dart';

class ServiceProgressPage extends StatefulWidget {
  final AppDataController ctrl;
  final ServiceOrder order;
  final bool isAdmin;

  const ServiceProgressPage({
    super.key,
    required this.ctrl,
    required this.order,
    required this.isAdmin,
  });

  @override
  State<ServiceProgressPage> createState() => _ServiceProgressPageState();
}

class _ServiceProgressPageState extends State<ServiceProgressPage> {
  late String _status, _paymentStatus, _paymentMethod, _sparepartSource, _beforePhotoUrl, _afterPhotoUrl;
  late bool _isCostConfirmed;
  DateTime? _estimatedAt;
  late List<WarrantyPartItem> _warranties;
  UserVoucher? _selectedUserVoucher;

  late final TextEditingController _techC, _damageC, _repairC, _techNoteC, _partsC, _laborC, _discC, _paidC, _warrantyC, _spCostC, _spNoteC;
  bool _uploadingBefore = false, _uploadingAfter = false, _saving = false;

  @override
  void initState() {
    super.initState();
    final s = widget.order;
    _status = widget.ctrl.normalizeStage(s.status);
    _paymentStatus = {'Lunas', 'DP', 'Belum Bayar'}.contains(s.paymentStatus) ? s.paymentStatus : 'Belum Bayar';
    _paymentMethod = ['Cash / Tunai', 'Transfer SeaBank', 'Transfer Bank', 'QRIS'].contains(s.paymentMethod) ? s.paymentMethod : 'Cash / Tunai';
    _sparepartSource = s.sparepartSource == 'TF dari Owner' ? 'TF dari Owner' : 'Kas Toko';
    _beforePhotoUrl = s.beforePhotoUrl;
    _afterPhotoUrl = s.afterPhotoUrl;
    _isCostConfirmed = s.isCostConfirmed;
    _estimatedAt = s.estimatedCompletionAt;
    _warranties = List<WarrantyPartItem>.from(s.warrantyItems);

    final initLabor = (s.laborCost == 0 && s.customerPartsCost == 0 && s.totalCost > 0) ? s.totalCost : s.laborCost;
    _techC = TextEditingController(text: s.technician);
    _damageC = TextEditingController(text: s.complaint);
    _repairC = TextEditingController(text: s.replacedPart);
    _techNoteC = TextEditingController(text: s.techNote);
    _partsC = TextEditingController(text: s.customerPartsCost.toString());
    _laborC = TextEditingController(text: initLabor.toString());
    _discC = TextEditingController(text: s.discount.toString());
    _paidC = TextEditingController(text: s.paidAmount.toString());
    _warrantyC = TextEditingController(text: s.warrantyDays.toString());
    _spCostC = TextEditingController(text: s.sparepartCost.toString());
    _spNoteC = TextEditingController(text: s.sparepartNote);
  }

  @override
  void dispose() {
    for (final c in [_techC, _damageC, _repairC, _techNoteC, _partsC, _laborC, _discC, _paidC, _warrantyC, _spCostC, _spNoteC]) {
      c.dispose();
    }
    super.dispose();
  }

  int _num(TextEditingController c) => int.tryParse(c.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
  int get _subtotalCalc => (_num(_partsC) + _num(_laborC)).clamp(0, 999999999);

  int get _calcTotal {
    int sub = _subtotalCalc;
    int disc = _num(_discC);
    if (_selectedUserVoucher != null) {
      disc += _selectedUserVoucher!.discountAmount;
    }
    return (sub - disc).clamp(0, 999999999);
  }

  Future<void> _scanOrSelectVoucher() async {
    final s = widget.order;
    if (s.customerPhone.startsWith('TEMP-')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pelanggan memakai ID Sementara (TEMP), belum ada akun voucher.')));
      return;
    }

    final vouchers = await widget.ctrl.fetchUserVouchersDirect(s.customerPhone);
    final available = vouchers.where((v) => v.isAvailable && (v.applicableTo == 'Semua' || v.applicableTo == 'Servis')).toList();

    if (!mounted) return;
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pelanggan ini tidak memiliki voucher Servis / Semua yang aktif.')));
      return;
    }

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Voucher ${s.customerName.isEmpty ? s.customerPhone : s.customerName}'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: available.length,
            itemBuilder: (_, i) {
              final v = available[i];
              return Card(
                child: ListTile(
                  title: Text(v.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text('Potongan ${widget.ctrl.formatRupiah(v.discountAmount)} • Min. ${widget.ctrl.formatRupiah(v.minSpend)}'),
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: JpColors.orange),
                    onPressed: () {
                      if (_subtotalCalc < v.minSpend) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Subtotal servis belum mencapai minimal belanja ${widget.ctrl.formatRupiah(v.minSpend)}')));
                        return;
                      }
                      setState(() => _selectedUserVoucher = v);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Pakai'),
                  ),
                ),
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup'))],
      ),
    );
  }

  Future<void> _uploadPhoto({required bool isBefore}) async {
    setState(() => isBefore ? _uploadingBefore = true : _uploadingAfter = true);
    final res = await CloudinaryService.pickAndUpload(context, folder: '2s_member/services');
    if (!mounted) return;
    setState(() {
      if (isBefore) {
        _uploadingBefore = false;
        if (res?.url != null) _beforePhotoUrl = res!.url!;
      } else {
        _uploadingAfter = false;
        if (res?.url != null) _afterPhotoUrl = res!.url!;
      }
    });
    if (res?.error != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res!.error!)));
  }

  Future<void> _addExtraWarrantyDialog() async {
    final compC = TextEditingController(), durC = TextEditingController(text: '7'), termC = TextEditingController(text: 'Berlaku khusus kerusakan atau komponen yang sama.');
    final item = await showDialog<WarrantyPartItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Garansi Komponen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: compC, decoration: const InputDecoration(labelText: 'Komponen (LCD / Mesin)', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: durC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Durasi (Hari)', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: termC, maxLines: 2, decoration: const InputDecoration(labelText: 'Syarat Garansi', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () {
              if (compC.text.trim().isNotEmpty) {
                Navigator.pop(ctx, WarrantyPartItem(componentName: compC.text.trim(), durationDays: int.tryParse(durC.text.trim()) ?? 7, terms: termC.text.trim()));
              }
            },
            child: const Text('Tambah'),
          ),
        ],
      ),
    );
    if (item != null && mounted) setState(() => _warranties.add(item));
  }

  Future<void> _saveUpdate() async {
    final total = _calcTotal;
    final paid = _paymentStatus == 'Lunas' ? total : (_paymentStatus == 'DP' ? _num(_paidC) : 0);
    final wDays = _warrantyC.text.trim() == '0' ? 0 : (_num(_warrantyC) == 0 ? 30 : _num(_warrantyC));
    final finalWarr = _warranties.isNotEmpty ? _warranties : (wDays > 0 ? [WarrantyPartItem(componentName: _repairC.text.trim(), durationDays: wDays)] : <WarrantyPartItem>[]);

    setState(() => _saving = true);
    await widget.ctrl.updateServiceProgress(
      widget.order,
      status: _status,
      complaint: _damageC.text,
      repairAction: _repairC.text,
      totalCost: total,
      warrantyDays: wDays,
      paymentStatus: _paymentStatus,
      paidAmount: paid,
      beforePhotoUrl: _beforePhotoUrl,
      afterPhotoUrl: _afterPhotoUrl,
      sparepartCost: _num(_spCostC),
      sparepartSource: _sparepartSource,
      sparepartNote: _spNoteC.text,
      techNote: _techNoteC.text,
      technician: _techC.text,
      laborCost: _num(_laborC),
      customerPartsCost: _num(_partsC),
      discount: _num(_discC) + (_selectedUserVoucher?.discountAmount ?? 0),
      isCostConfirmed: _isCostConfirmed,
      paymentMethod: _paymentMethod,
      estimatedCompletionAt: _estimatedAt,
      warrantyItems: finalWarr,
    );

    if (_selectedUserVoucher != null && !widget.order.customerPhone.startsWith('TEMP-')) {
      await widget.ctrl.useUserVoucher(_selectedUserVoucher!, usedRef: widget.order.invoiceNo, targetType: 'Servis');
    }

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Detail & progres service berhasil diperbarui!')));
    Navigator.pop(context);
  }

  Future<void> _contactCustomerWa(String type) async {
    final s = widget.order;
    if (s.customerPhone.startsWith('TEMP-')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pelanggan memakai ID TEMP (belum ada No. WA).')));
      return;
    }
    final phone = widget.ctrl.normalizePhone(s.customerPhone);
    if (phone.length < 9) return;
    final nama = s.customerName.isEmpty ? 'Kak' : s.customerName;
    final total = _calcTotal;
    final paid = _paymentStatus == 'Lunas' ? total : (_paymentStatus == 'DP' ? _num(_paidC) : 0);
    final sisa = (total - paid) < 0 ? 0 : (total - paid);
    final noteLine = _techNoteC.text.trim().isNotEmpty ? '\nCatatan Teknisi: ${_techNoteC.text.trim()}' : '';

    String msg;
    if (type == 'status') {
      msg = 'Halo $nama, update servis unit *${s.fullDeviceName}* (Nota: ${s.invoiceNo}) dari *2S Service HP*:\n\nStatus Saat Ini: *$_status*$noteLine\n\nTerima kasih!';
    } else if (type == 'redeal') {
      msg = 'Halo $nama, hasil pengecekan unit *${s.fullDeviceName}* (Nota: ${s.invoiceNo}):\n\nKerusakan: ${_damageC.text.trim()}$noteLine\nPerbaikan: ${_repairC.text.trim()}\nFix Biaya: *${widget.ctrl.formatRupiah(total)}*\nGaransi: ${_warrantyC.text.trim()} Hari\n\nMohon konfirmasinya apakah lanjut dikerjakan ya Kak?';
    } else {
      final claimLine = (!s.claimUsed && s.claimCode.isNotEmpty) ? '\nKode Klaim: ${s.claimCode}' : '';
      msg = '*e-Nota & Update 2S Service HP*\nNo. Nota: ${s.invoiceNo}\nPelanggan: $nama\nUnit: ${s.fullDeviceName}\nStatus: *$_status*\nTotal: *${widget.ctrl.formatRupiah(total)}*\nBayar: $_paymentStatus (Masuk: ${widget.ctrl.formatRupiah(paid)}, Sisa: ${widget.ctrl.formatRupiah(sisa)})$claimLine';
    }
    await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.order;
    final total = _calcTotal;
    final paid = _paymentStatus == 'Lunas' ? total : (_paymentStatus == 'DP' ? _num(_paidC) : 0);
    final sisa = (total - paid) < 0 ? 0 : (total - paid);
    final grossProfit = total - _num(_spCostC);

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
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.white.withValues(alpha: 0.9),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        widget.isAdmin ? 'Update Detail Service' : 'Progres Service',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w900, color: JpColors.navy),
                      ),
                    ),
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.white.withValues(alpha: 0.9),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        tooltip: 'Lihat Nota',
                        icon: const Icon(Icons.receipt_long, size: 18, color: JpColors.navy),
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceNotaPage(ctrl: widget.ctrl, order: s))),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: JpColors.navy,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4)),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(s.fullDeviceName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16.5)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(10)),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.lock_outline, color: JpColors.gold, size: 12),
                                    SizedBox(width: 4),
                                    Text('Data Baku', style: TextStyle(color: JpColors.gold, fontSize: 10.5, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('ID: ${s.id} • Nota: ${s.invoiceNo}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          Text('Masuk: ${widget.ctrl.formatDateTime(s.createdAt)} • ${s.branchName}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          Text('Pelanggan: ${s.customerName.isEmpty ? "-" : s.customerName} (${s.customerPhone})', style: const TextStyle(color: JpColors.gold, fontSize: 12.5, fontWeight: FontWeight.w700)),
                          if (widget.isAdmin) ...[
                            const SizedBox(height: 12),
                            const Text('Update Status Progres:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: AppDataController.serviceStages.map((st) {
                                final sel = _status == st;
                                return ChoiceChip(
                                  label: Text(st, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: sel ? JpColors.navy : Colors.black87)),
                                  selected: sel,
                                  selectedColor: st == 'Dibatalkan' ? const Color(0xFFFFCDD2) : JpColors.gold,
                                  onSelected: (_) => setState(() => _status = st),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    _whiteCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Foto Before & After (Tap foto untuk Zoom)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: _photoBox('Foto Before', _beforePhotoUrl, _uploadingBefore, () => _uploadPhoto(isBefore: true))),
                              const SizedBox(width: 10),
                              Expanded(child: _photoBox('Foto After', _afterPhotoUrl, _uploadingAfter, () => _uploadPhoto(isBefore: false))),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (widget.isAdmin) ...[
                      _whiteCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Teknisi, Estimasi & Detail Perbaikan', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
                            const SizedBox(height: 10),
                            TextField(controller: _techC, decoration: const InputDecoration(labelText: 'Nama Teknisi', border: OutlineInputBorder())),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              children: [
                                ActionChip(label: const Text('Est: +2 Jam', style: TextStyle(fontSize: 11)), onPressed: () => setState(() => _estimatedAt = DateTime.now().add(const Duration(hours: 2)))),
                                ActionChip(label: const Text('Est: Besok', style: TextStyle(fontSize: 11)), onPressed: () => setState(() => _estimatedAt = DateTime.now().add(const Duration(days: 1)))),
                                ActionChip(label: const Text('Est: +3 Hari', style: TextStyle(fontSize: 11)), onPressed: () => setState(() => _estimatedAt = DateTime.now().add(const Duration(days: 3)))),
                              ],
                            ),
                            if (_estimatedAt != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text('Estimasi Selesai: ${widget.ctrl.formatDateTime(_estimatedAt!)}', style: const TextStyle(fontSize: 12, color: JpColors.orange, fontWeight: FontWeight.w700)),
                              ),
                            const SizedBox(height: 8),
                            TextField(controller: _damageC, maxLines: 2, decoration: const InputDecoration(labelText: 'Keluhan / Kerusakan Ditemukan', border: OutlineInputBorder())),
                            const SizedBox(height: 8),
                            TextField(controller: _techNoteC, maxLines: 2, decoration: const InputDecoration(labelText: 'Hasil Cek / Catatan Re-deal Pelanggan', border: OutlineInputBorder())),
                            const SizedBox(height: 8),
                            TextField(controller: _repairC, maxLines: 2, decoration: const InputDecoration(labelText: 'Tindakan Perbaikan / Komponen Diganti', border: OutlineInputBorder())),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      _whiteCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Rincian Biaya, Garansi & Pembayaran', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(child: TextField(controller: _partsC, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Sparepart Pelanggan', border: OutlineInputBorder()))),
                                const SizedBox(width: 8),
                                Expanded(child: TextField(controller: _laborC, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Biaya Jasa', border: OutlineInputBorder()))),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(child: TextField(controller: _discC, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Diskon Manual (Rp)', border: OutlineInputBorder()))),
                                const SizedBox(width: 8),
                                SizedBox(width: 110, child: TextField(controller: _warrantyC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Garansi (Hr)', border: OutlineInputBorder()))),
                              ],
                            ),
                            const SizedBox(height: 8),

                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: const Color(0xFFFFFBF2), borderRadius: BorderRadius.circular(12), border: Border.all(color: JpColors.gold)),
                              child: Row(
                                children: [
                                  const Icon(Icons.confirmation_number, color: Color(0xFF7B1FA2), size: 22),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Voucher Pelanggan (Opsional)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: JpColors.navy)),
                                        Text(
                                          _selectedUserVoucher != null ? '${_selectedUserVoucher!.title} (-${widget.ctrl.formatRupiah(_selectedUserVoucher!.discountAmount)})' : 'Belum ada voucher dipilih',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _selectedUserVoucher != null ? Colors.green[800] : JpColors.navyMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (_selectedUserVoucher != null)
                                    IconButton(icon: const Icon(Icons.close, color: Colors.red, size: 18), onPressed: () => setState(() => _selectedUserVoucher = null))
                                  else
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7B1FA2), padding: const EdgeInsets.symmetric(horizontal: 10)),
                                      onPressed: _scanOrSelectVoucher,
                                      icon: const Icon(Icons.search, size: 15),
                                      label: const Text('Pilih', style: TextStyle(fontSize: 11.5)),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),

                            ActionChip(avatar: const Icon(Icons.add, size: 15), label: const Text('Tambah Multi-Garansi Komponen', style: TextStyle(fontSize: 11.5)), onPressed: _addExtraWarrantyDialog),
                            if (_warranties.isNotEmpty)
                              Wrap(
                                spacing: 6,
                                children: _warranties.map((w) => Chip(
                                  label: Text('${w.componentName}: ${w.durationDays} Hr', style: const TextStyle(fontSize: 11.5)),
                                  onDeleted: () => setState(() => _warranties.remove(w)),
                                )).toList(),
                              ),
                            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Biaya Sudah Dikonfirmasi (Final)', style: TextStyle(fontSize: 13)), value: _isCostConfirmed, onChanged: (v) => setState(() => _isCostConfirmed = v)),
                            Text('Total Fix Pelanggan: ${widget.ctrl.formatRupiah(total)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: JpColors.navy)),
                            const SizedBox(height: 8),
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'Lunas', label: Text('Lunas')),
                                ButtonSegment(value: 'DP', label: Text('DP')),
                                ButtonSegment(value: 'Belum Bayar', label: Text('Belum')),
                              ],
                              selected: {_paymentStatus},
                              onSelectionChanged: (v) => setState(() => _paymentStatus = v.first),
                            ),
                            if (_paymentStatus == 'DP') ...[
                              const SizedBox(height: 8),
                              TextField(controller: _paidC, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Sudah Dibayar / DP (Rp)', border: OutlineInputBorder())),
                            ],
                            if (_paymentStatus != 'Belum Bayar') ...[
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                value: _paymentMethod,
                                decoration: const InputDecoration(labelText: 'Metode Pembayaran', border: OutlineInputBorder()),
                                items: ['Cash / Tunai', 'Transfer SeaBank', 'Transfer Bank', 'QRIS'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                                onChanged: (v) => setState(() => _paymentMethod = v ?? 'Cash / Tunai'),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text('Masuk Kas Toko: ${widget.ctrl.formatRupiah(paid)} • Sisa: ${widget.ctrl.formatRupiah(sisa)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E56A0), fontSize: 12.5)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: const Color(0xFFFFF8E6), borderRadius: BorderRadius.circular(18), border: Border.all(color: JpColors.gold)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Modal Sparepart & Sumber Dana (Internal)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
                            const SizedBox(height: 10),
                            TextField(controller: _spCostC, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Modal Beli Sparepart (Rp)', border: OutlineInputBorder(), filled: true, fillColor: Colors.white)),
                            const SizedBox(height: 8),
                            TextField(controller: _spNoteC, decoration: const InputDecoration(labelText: 'Catatan Pembelian Sparepart', border: OutlineInputBorder(), filled: true, fillColor: Colors.white)),
                            const SizedBox(height: 10),
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'Kas Toko', label: Text('Kas Toko')),
                                ButtonSegment(value: 'TF dari Owner', label: Text('TF dari Owner')),
                              ],
                              selected: {_sparepartSource},
                              onSelectionChanged: (v) => setState(() => _sparepartSource = v.first),
                            ),
                            const SizedBox(height: 8),
                            Text('Estimasi Laba Kotor: ${widget.ctrl.formatRupiah(grossProfit)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: grossProfit >= 0 ? Colors.green[800] : Colors.red)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      _whiteCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Hubungi / Kabari Pelanggan (WhatsApp)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(onPressed: () => _contactCustomerWa('status'), icon: const Icon(Icons.notifications_active, color: Colors.blue), label: const Text('Kabari Status Terakhir')),
                            const SizedBox(height: 6),
                            OutlinedButton.icon(onPressed: () => _contactCustomerWa('redeal'), icon: const Icon(Icons.handshake, color: Colors.orange), label: const Text('Konfirmasi Kerusakan & Deal Harga Baru')),
                            const SizedBox(height: 6),
                            OutlinedButton.icon(onPressed: () => _contactCustomerWa('nota'), icon: const Icon(Icons.chat, color: Colors.green), label: const Text('Kirim e-Nota & Status Pembayaran')),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      JpOrangeButton(
                        label: _saving ? 'Menyimpan...' : 'Simpan Update Service',
                        icon: Icons.save,
                        loading: _saving || _uploadingBefore || _uploadingAfter,
                        onTap: _saveUpdate,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _whiteCard({required Widget child}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF0DFC2)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: child,
      );

  Widget _photoBox(String title, String url, bool uploading, VoidCallback onUpload) => Column(
        children: [
          GestureDetector(
            onTap: url.isNotEmpty ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => PhotoViewerPage(title: title, imageUrl: url, order: widget.order))) : null,
            child: Container(
              height: 115,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8EC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: url.isNotEmpty ? JpColors.gold : JpColors.inputBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: url.isNotEmpty
                  ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image)))
                  : const Center(child: Icon(Icons.image_not_supported_outlined, color: JpColors.navyMuted, size: 30)),
            ),
          ),
          Text(title, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: JpColors.navy)),
          if (widget.isAdmin)
            TextButton.icon(
              onPressed: uploading ? null : onUpload,
              icon: uploading ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.camera_alt, size: 15),
              label: Text(url.isEmpty ? 'Upload' : 'Ganti', style: const TextStyle(fontSize: 12)),
            ),
        ],
      );
}
