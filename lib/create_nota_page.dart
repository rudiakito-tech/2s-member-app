import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'qr_member_widgets.dart';

class CreateNotaPage extends StatefulWidget {
  final AppDataController ctrl;
  final String? initialQrRaw;
  final Future<void> Function(ServiceOrder created)? onSendWa;

  const CreateNotaPage({super.key, required this.ctrl, this.initialQrRaw, this.onSendWa});

  @override
  State<CreateNotaPage> createState() => _CreateNotaPageState();
}

class _CreateNotaPageState extends State<CreateNotaPage> {
  final _phoneC = TextEditingController(), _nameC = TextEditingController(), _techC = TextEditingController();
  final _brandC = TextEditingController(), _typeC = TextEditingController(), _damageC = TextEditingController(), _repairC = TextEditingController();
  final _laborC = TextEditingController(text: '0'), _partsC = TextEditingController(text: '0'), _discC = TextEditingController(text: '0');
  final _dpC = TextEditingController(), _warrantyC = TextEditingController(text: '30');

  late DateTime _createdAt;
  DateTime? _estimatedAt;
  MemberUser? _foundMember;
  List<MemberUser> _suggestions = [];
  bool _isTempMode = false, _saving = false, _uploadingBefore = false, _uploadingAfter = false, _isCostConfirmed = true;
  String _beforePhotoUrl = '', _afterPhotoUrl = '', _paymentStatus = 'Belum Bayar', _paymentMethod = 'Cash / Tunai', _branch = '2S Service Pusat';

  // VOUCHER PELANGGAN YANG DIPILIH ADMIN
  UserVoucher? _selectedUserVoucher;

  final List<WarrantyPartItem> _extraWarranties = [];
  final _quickBrands = ['Samsung', 'iPhone', 'Xiaomi', 'OPPO', 'Vivo', 'Realme', 'Infinix'];
  final _quickWarranties = ['0', '7', '14', '30', '90'];

  @override
  void initState() {
    super.initState();
    _createdAt = DateTime.now();
    _estimatedAt = _createdAt.add(const Duration(hours: 3));
    if ((widget.initialQrRaw ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _lookupExactCustomer(widget.initialQrRaw!));
    }
  }

  @override
  void dispose() {
    for (final c in [_phoneC, _nameC, _techC, _brandC, _typeC, _damageC, _repairC, _laborC, _partsC, _discC, _dpC, _warrantyC]) {
      c.dispose();
    }
    super.dispose();
  }

  int _num(TextEditingController c) => int.tryParse(c.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
  
  int get _subtotalCalc => (_num(_laborC) + _num(_partsC)).clamp(0, 999999999);
  
  int get _calcTotal {
    int sub = _subtotalCalc;
    int disc = _num(_discC);
    if (_selectedUserVoucher != null) {
      disc += _selectedUserVoucher!.discountAmount;
    }
    return (sub - disc).clamp(0, 999999999);
  }

  void _activateTempAccount() => setState(() {
        _isTempMode = true;
        _foundMember = null;
        _suggestions = [];
        _selectedUserVoucher = null;
        _phoneC.text = 'TEMP-${100000 + Random().nextInt(899999)}';
      });

  void _onPhoneChanged(String val) {
    if (_isTempMode) return;
    final matches = widget.ctrl.searchCustomersRealtime(val);
    final normalized = widget.ctrl.normalizePhone(val);
    MemberUser? exact;
    for (final m in matches) {
      if (m.phone == normalized) {
        exact = m;
        break;
      }
    }
    setState(() {
      _suggestions = val.trim().length >= 2 ? matches : [];
      _foundMember = exact;
      _selectedUserVoucher = null; // Reset voucher jika ganti nomor
      if (exact != null && _nameC.text.trim().isEmpty) _nameC.text = exact.name;
    });
  }

  void _selectCustomer(MemberUser m) {
    setState(() {
      _isTempMode = false;
      _foundMember = m;
      _phoneC.text = m.phone;
      _nameC.text = m.name;
      _suggestions = [];
      _selectedUserVoucher = null;
    });
  }

  Future<void> _lookupExactCustomer(String rawInput) async {
    // Cek jika scan QR Voucher Milik Pelanggan (Format: 2SVOUCHER|phone|voucherId|code)
    if (rawInput.startsWith('2SVOUCHER|')) {
      _processScannedVoucherQr(rawInput);
      return;
    }

    if (rawInput.trim().toUpperCase().startsWith('TEMP-')) return setState(() => _isTempMode = true);
    final clean = widget.ctrl.normalizePhone(rawInput.replaceFirst('2SMEMBER|', ''));
    setState(() { _isTempMode = false; _phoneC.text = clean; _suggestions = []; });
    final member = await widget.ctrl.lookupMemberByPhone(clean);
    if (!mounted) return;
    setState(() {
      _foundMember = member;
      if (member != null) _nameC.text = member.name;
    });
  }

  Future<void> _processScannedVoucherQr(String rawQr) async {
    try {
      final parts = rawQr.split('|');
      if (parts.length >= 4) {
        final phone = parts[1];
        final vId = parts[2];
        
        // Cari member berdasarkan phone di database & set
        final member = await widget.ctrl.lookupMemberByPhone(phone);
        if (member != null) {
          setState(() {
            _foundMember = member;
            _phoneC.text = member.phone;
            _nameC.text = member.name;
          });
        }

        // Ambil daftar voucher aktif milik user tersebut via Firestore
        final snap = await widget.ctrl.fetchUserVouchersDirect(phone);
        final match = snap.where((uv) => uv.id == vId && uv.isAvailable).firstOrNull;
        if (match != null) {
          setState(() => _selectedUserVoucher = match);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Voucher "${match.title}" (${widget.ctrl.formatRupiah(match.discountAmount)}) berhasil dipasang!'), backgroundColor: Colors.green),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Voucher dari QR sudah tidak aktif atau sudah terpakai.')));
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memproses QR Voucher: $e')));
    }
  }

  Future<void> _scanQrCustomerOrVoucher() async {
    final raw = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const QrScannerPage()));
    if (mounted && raw != null) await _lookupExactCustomer(raw);
  }

  // DIALOG ADMIN PILIH VOUCHER PELANGGAN WALAUPUN HP PELANGGAN MATI
  Future<void> _showAdminSelectVoucherDialog() async {
    if (_foundMember == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pilih atau ketik No. HP pelanggan terdaftar terlebih dahulu.')));
      return;
    }

    final vouchers = await widget.ctrl.fetchUserVouchersDirect(_foundMember!.phone);
    final available = vouchers.where((v) => v.isAvailable && (v.applicableTo == 'Semua' || v.applicableTo == 'Servis')).toList();

    if (!mounted) return;
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pelanggan ini tidak memiliki voucher Servis/Semua yang aktif.')));
      return;
    }

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Pilih Voucher ${_foundMember!.name}'),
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
      if (isBefore) { _uploadingBefore = false; if (res?.url != null) _beforePhotoUrl = res!.url!; }
      else { _uploadingAfter = false; if (res?.url != null) _afterPhotoUrl = res!.url!; }
    });
    if (res?.error != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res!.error!)));
  }

  Future<void> _addExtraWarrantyDialog() async {
    final compC = TextEditingController(), durC = TextEditingController(text: '7'), termC = TextEditingController(text: 'Berlaku khusus kerusakan atau komponen yang sama.');
    final item = await showDialog<WarrantyPartItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Garansi Komponen'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: compC, decoration: const InputDecoration(labelText: 'Komponen (LCD / Mesin)', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          TextField(controller: durC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Durasi (Hari)', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          TextField(controller: termC, maxLines: 2, decoration: const InputDecoration(labelText: 'Syarat Garansi', border: OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () { if (compC.text.trim().isNotEmpty) Navigator.pop(ctx, WarrantyPartItem(componentName: compC.text.trim(), durationDays: int.tryParse(durC.text.trim()) ?? 7, terms: termC.text.trim())); }, child: const Text('Tambah')),
        ],
      ),
    );
    if (item != null && mounted) setState(() => _extraWarranties.add(item));
  }

  Future<void> _saveNota() async {
    final rawPhone = _phoneC.text.trim().toUpperCase(), isTemp = rawPhone.startsWith('TEMP-');
    final phone = isTemp ? rawPhone : widget.ctrl.normalizePhone(_phoneC.text);
    if (!isTemp && phone.length < 9) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nomor HP wajib diisi atau klik Tanpa No. HP.'))); return; }
    if (_nameC.text.trim().isEmpty || _brandC.text.trim().isEmpty || _typeC.text.trim().isEmpty || _damageC.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nama, Merek, Type, & Kerusakan wajib diisi.')));
      return;
    }
    final totalCost = _calcTotal, dpVal = _num(_dpC);
    if (_paymentStatus == 'DP' && dpVal <= 0) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Masukkan nominal DP.'))); return; }

    final mainWarr = int.tryParse(_warrantyC.text.trim()) ?? 30;
    final repairText = _repairC.text.trim().isEmpty ? 'Pengecekan & Servis' : _repairC.text.trim();
    final warranties = _extraWarranties.isNotEmpty ? _extraWarranties : (mainWarr > 0 ? [WarrantyPartItem(componentName: repairText, durationDays: mainWarr)] : <WarrantyPartItem>[]);

    setState(() => _saving = true);
    final order = await widget.ctrl.addNewService(
      custPhone: phone, custName: _nameC.text.trim(), brand: _brandC.text.trim(), deviceType: _typeC.text.trim(),
      complaint: _damageC.text.trim(), repairAction: repairText, cost: totalCost, warrantyDays: mainWarr,
      paymentStatus: _paymentStatus, paidAmount: _paymentStatus == 'Lunas' ? totalCost : (_paymentStatus == 'DP' ? dpVal : 0),
      beforePhotoUrl: _beforePhotoUrl, afterPhotoUrl: _afterPhotoUrl, branchName: _branch,
      branchAddress: _branch == '2S Service Pusat' ? 'Jl. Contoh Alamat Toko No. 12' : 'Jl. Contoh Cabang Kedua No. 45',
      technician: _techC.text.trim(), laborCost: _num(_laborC), customerPartsCost: _num(_partsC), discount: _num(_discC) + (_selectedUserVoucher?.discountAmount ?? 0),
      isCostConfirmed: _isCostConfirmed, paymentMethod: _paymentStatus == 'Belum Bayar' ? '-' : _paymentMethod,
      estimatedCompletionAt: _estimatedAt, warrantyItems: warranties,
    );

    // TANDAI VOUCHER MENJADI SUDAH DIGUNAKAN JIKA DIPAKAI
    if (_selectedUserVoucher != null && !isTemp) {
      await widget.ctrl.useUserVoucher(_selectedUserVoucher!, usedRef: order.invoiceNo, targetType: 'Servis');
    }

    if (!mounted) return;
    setState(() => _saving = false);

    final claimTxt = 'No. Nota: ${order.invoiceNo}\nKode Klaim: ${order.claimCode}';
    await showDialog(
      context: context, barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Nota Berhasil Dibuat!'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('ID Service: ${order.id}', style: const TextStyle(fontWeight: FontWeight.bold)),
          Text('No. Nota  : ${order.invoiceNo}', style: const TextStyle(fontWeight: FontWeight.bold)),
          Text('Pelanggan : ${order.customerName} (${order.customerPhone})'),
          Text('Unit      : ${order.fullDeviceName}'),
          Text('Total     : ${widget.ctrl.formatRupiah(order.totalCost)} (${order.paymentStatus})'),
          if (_selectedUserVoucher != null) Text('Voucher   : ${_selectedUserVoucher!.title} (-${widget.ctrl.formatRupiah(_selectedUserVoucher!.discountAmount)})', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Container(
            width: double.infinity, padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10), border: Border.all(color: JpColors.gold)),
            child: Text('Kode Klaim Akun: ${order.claimCode}\n(Berikan ke pelanggan untuk klaim/ganti nomor mandiri)', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: JpColors.navy)),
          ),
        ]),
        actions: [
          TextButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: claimTxt)); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Disalin!'))); }, icon: const Icon(Icons.copy, size: 17), label: const Text('Salin Klaim')),
          if (!isTemp && widget.onSendWa != null) TextButton.icon(onPressed: () async { Navigator.pop(ctx); await widget.onSendWa!(order); }, icon: const Icon(Icons.chat, color: Colors.green), label: const Text('Kirim WA')),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Selesai')),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final total = _calcTotal, dpVal = _num(_dpC);
    final digits = _phoneC.text.replaceAll(RegExp(r'\D'), '');
    final showNewNotice = !_isTempMode && digits.length >= 9 && _foundMember == null && _suggestions.isEmpty;

    return Scaffold(
      appBar: AppBar(backgroundColor: JpColors.creamLight, title: const Text('Buat Nota Servis Lengkap', style: TextStyle(fontWeight: FontWeight.w800, color: JpColors.navy))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(color: JpColors.navy, child: ListTile(leading: const Icon(Icons.access_time_filled, color: JpColors.gold), title: const Text('Tanggal & Jam Masuk • Status: Diterima', style: TextStyle(color: Colors.white70, fontSize: 12)), subtitle: Text(widget.ctrl.formatDateTime(_createdAt), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)))),
        const SizedBox(height: 10),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('1. Data Pelanggan (Cari Real-Time)', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: JpColors.navy)),
            TextButton.icon(onPressed: _activateTempAccount, icon: const Icon(Icons.person_off_outlined, size: 17), label: const Text('Tanpa No. HP', style: TextStyle(fontSize: 12))),
          ]),
          TextField(
            controller: _phoneC, keyboardType: TextInputType.phone, readOnly: _isTempMode, onChanged: _onPhoneChanged,
            decoration: InputDecoration(
              labelText: _isTempMode ? 'ID Sementara (Otomatis)' : 'Ketik No. HP Pelanggan (filter otomatis)', border: const OutlineInputBorder(),
              suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_isTempMode) IconButton(onPressed: () => setState(() { _isTempMode = false; _phoneC.clear(); _suggestions = []; }), icon: const Icon(Icons.close, color: Colors.red)),
                IconButton(tooltip: 'Scan QR Pelanggan / Voucher', onPressed: _scanQrCustomerOrVoucher, icon: const Icon(Icons.qr_code_scanner, color: JpColors.orange)),
              ]),
            ),
          ),
          if (_suggestions.isNotEmpty && _foundMember == null)
            Container(
              margin: const EdgeInsets.only(top: 6),
              constraints: const BoxConstraints(maxHeight: 190),
              decoration: BoxDecoration(color: const Color(0xFFFFFBF2), borderRadius: BorderRadius.circular(12), border: Border.all(color: JpColors.gold)),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _suggestions.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final m = _suggestions[i];
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(radius: 16, backgroundImage: m.photoUrl.isNotEmpty ? NetworkImage(m.photoUrl) : null, child: m.photoUrl.isEmpty ? const Icon(Icons.person, size: 16) : null),
                    title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text('${m.phone} • ${m.tier} (${m.points} pts)', style: const TextStyle(fontSize: 11.5)),
                    trailing: const Icon(Icons.check_circle_outline, color: JpColors.orange, size: 18),
                    onTap: () => _selectCustomer(m),
                  );
                },
              ),
            ),
          const SizedBox(height: 8),
          if (_foundMember != null)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
              child: Text('✅ Terdaftar: ${_foundMember!.name} • ${_foundMember!.tier} (${_foundMember!.points} pts)', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12)),
            )
          else if (showNewNotice)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
              child: const Text('🆕 Tidak ada yang cocok — Akun Member Baru (+150 Poin) akan dibuatkan otomatis saat nota disimpan.', style: TextStyle(color: Color(0xFF9A5B13), fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          const SizedBox(height: 8),
          TextField(controller: _nameC, decoration: const InputDecoration(labelText: 'Nama Pelanggan', border: OutlineInputBorder())),
        ]))),
        const SizedBox(height: 10),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('2. Perangkat, Cabang & Teknisi', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: JpColors.navy)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(value: _branch, decoration: const InputDecoration(labelText: 'Cabang Tempat Service', border: OutlineInputBorder()), items: ['2S Service Pusat', '2S Service Cabang 2'].map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(), onChanged: (v) => setState(() => _branch = v ?? '2S Service Pusat')),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _techC, decoration: const InputDecoration(labelText: 'Teknisi (opsional)', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            Expanded(child: DropdownButtonFormField<int>(value: 3, decoration: const InputDecoration(labelText: 'Estimasi Selesai', border: OutlineInputBorder()), items: const [DropdownMenuItem(value: 3, child: Text('+3 Jam')), DropdownMenuItem(value: 24, child: Text('Besok (1 Hr)')), DropdownMenuItem(value: 72, child: Text('+3 Hari'))], onChanged: (h) => setState(() => _estimatedAt = _createdAt.add(Duration(hours: h ?? 3))))),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: _quickBrands.map((b) => ActionChip(label: Text(b, style: const TextStyle(fontSize: 11.5)), onPressed: () => setState(() => _brandC.text = b))).toList()),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: TextField(controller: _brandC, decoration: const InputDecoration(labelText: 'Merek', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _typeC, decoration: const InputDecoration(labelText: 'Type HP', border: OutlineInputBorder()))),
          ]),
          const SizedBox(height: 8),
          TextField(controller: _damageC, maxLines: 2, decoration: const InputDecoration(labelText: 'Kerusakan / Keluhan', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          TextField(controller: _repairC, maxLines: 2, decoration: const InputDecoration(labelText: 'Tindakan Perbaikan / Sparepart', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: _uploadingBefore ? null : () => _uploadPhoto(isBefore: true), icon: Icon(_beforePhotoUrl.isEmpty ? Icons.camera_alt : Icons.check_circle, color: _beforePhotoUrl.isEmpty ? null : Colors.green), label: Text(_uploadingBefore ? 'Upload...' : (_beforePhotoUrl.isEmpty ? 'Foto Before' : 'Before OK')))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: _uploadingAfter ? null : () => _uploadPhoto(isBefore: false), icon: Icon(_afterPhotoUrl.isEmpty ? Icons.camera_alt : Icons.check_circle, color: _afterPhotoUrl.isEmpty ? null : Colors.green), label: Text(_uploadingAfter ? 'Upload...' : (_afterPhotoUrl.isEmpty ? 'Foto After' : 'After OK')))),
          ]),
        ]))),
        const SizedBox(height: 10),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('3. Rincian Biaya, Garansi & Pembayaran', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: JpColors.navy)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _partsC, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Harga Sparepart', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _laborC, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Biaya Jasa', border: OutlineInputBorder()))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _discC, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Diskon Manual (Rp)', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            SizedBox(width: 110, child: TextField(controller: _warrantyC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Garansi (Hr)', border: OutlineInputBorder()))),
          ]),
          const SizedBox(height: 8),

          // PILIH / PASANG VOUCHER PELANGGAN DI ADMIN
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
                    onPressed: _showAdminSelectVoucherDialog,
                    icon: const Icon(Icons.search, size: 15),
                    label: const Text('Pilih', style: TextStyle(fontSize: 11.5)),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [..._quickWarranties.map((w) => ActionChip(label: Text('$w Hr', style: const TextStyle(fontSize: 11)), onPressed: () => setState(() => _warrantyC.text = w))), ActionChip(avatar: const Icon(Icons.add, size: 15), label: const Text('Multi-Garansi', style: TextStyle(fontSize: 11)), onPressed: _addExtraWarrantyDialog)]),
          if (_extraWarranties.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: _extraWarranties.map((w) => Chip(label: Text('${w.componentName}: ${w.durationDays} Hr'), onDeleted: () => setState(() => _extraWarranties.remove(w)))).toList()),
          ],
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Biaya Sudah Dikonfirmasi (Final)', style: TextStyle(fontSize: 13)), value: _isCostConfirmed, onChanged: (v) => setState(() => _isCostConfirmed = v)),
          Text('Total Biaya: ${widget.ctrl.formatRupiah(total)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: JpColors.navy)),
          const SizedBox(height: 8),
          SegmentedButton<String>(segments: const [ButtonSegment(value: 'Lunas', label: Text('Lunas')), ButtonSegment(value: 'DP', label: Text('DP')), ButtonSegment(value: 'Belum Bayar', label: Text('Belum'))], selected: {_paymentStatus}, onSelectionChanged: (v) => setState(() => _paymentStatus = v.first)),
          if (_paymentStatus == 'DP') ...[
            const SizedBox(height: 8),
            TextField(controller: _dpC, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Nominal DP (Rp)', border: OutlineInputBorder())),
            Text('Sisa: ${widget.ctrl.formatRupiah((total - dpVal) < 0 ? 0 : (total - dpVal))}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ],
          if (_paymentStatus != 'Belum Bayar') ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(value: _paymentMethod, decoration: const InputDecoration(labelText: 'Metode Pembayaran', border: OutlineInputBorder()), items: ['Cash / Tunai', 'Transfer SeaBank', 'Transfer Bank', 'QRIS'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(), onChanged: (v) => setState(() => _paymentMethod = v ?? 'Cash / Tunai')),
          ],
        ]))),
        const SizedBox(height: 14),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: JpColors.orange, foregroundColor: Colors.white),
            onPressed: _saving || _uploadingBefore || _uploadingAfter ? null : _saveNota,
            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.save),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan & Buat Nota', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 24),
      ]),
    );
  }
}
