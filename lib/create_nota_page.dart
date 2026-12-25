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
  final _voucherCodeC = TextEditingController();

  late DateTime _createdAt;
  DateTime? _estimatedAt;
  MemberUser? _foundMember;
  List<MemberUser> _suggestions = [];
  bool _isTempMode = false, _saving = false, _uploadingBefore = false, _uploadingAfter = false, _isCostConfirmed = true, _checkingVoucher = false;
  String _beforePhotoUrl = '', _afterPhotoUrl = '', _paymentStatus = 'Belum Bayar', _paymentMethod = 'Cash / Tunai';
  String? _branchId;

  // VOUCHER TERPILIH (BISA VOUCHER MILIK PELANGGAN ATAU VOUCHER DISKON EVENT)
  AppliedServiceVoucher? _selectedVoucher;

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
    for (final c in [_phoneC, _nameC, _techC, _brandC, _typeC, _damageC, _repairC, _laborC, _partsC, _discC, _dpC, _warrantyC, _voucherCodeC]) {
      c.dispose();
    }
    super.dispose();
  }

  int _num(TextEditingController c) => int.tryParse(c.text.replaceAll(RegExp(r'\D'), '')) ?? 0;

  int get _subtotalCalc => (_num(_laborC) + _num(_partsC)).clamp(0, 999999999);

  int get _calcTotal {
    int sub = _subtotalCalc;
    int disc = _num(_discC);
    if (_selectedVoucher != null) {
      disc += _selectedVoucher!.discountAmount;
    }
    return (sub - disc).clamp(0, 999999999);
  }

  BranchItem? _selectedBranch(List<BranchItem> branches) {
    if (_branchId != null) {
      for (final branch in branches) {
        if (branch.id == _branchId) return branch;
      }
      return null;
    }
    for (final branch in branches) {
      if (branch.isMainBranch) return branch;
    }
    return branches.isEmpty ? null : branches.first;
  }

  String get _currentTargetPhone {
    final raw = _phoneC.text.trim();
    if (_isTempMode || raw.toUpperCase().startsWith('TEMP-')) {
      return raw.toUpperCase();
    }
    if (_foundMember != null) return _foundMember!.phone;
    final norm = widget.ctrl.normalizePhone(raw);
    return norm.length >= 9 ? norm : '';
  }

  void _showMsg(String msg, {bool isError = false, bool isSuccess = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red[700] : (isSuccess ? Colors.green[700] : null),
      ),
    );
  }

  void _activateTempAccount() => setState(() {
        _isTempMode = true;
        _foundMember = null;
        _suggestions = [];
        if (_selectedVoucher?.isUserVoucher == true) _selectedVoucher = null;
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
      if (_selectedVoucher != null && _selectedVoucher!.isUserVoucher && _selectedVoucher!.ownerPhone != normalized) {
        _selectedVoucher = null;
      }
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
      if (_selectedVoucher != null && _selectedVoucher!.isUserVoucher && _selectedVoucher!.ownerPhone != m.phone) {
        _selectedVoucher = null;
      }
    });
  }

  Future<void> _lookupExactCustomer(String rawInput) async {
    final trimmed = rawInput.trim();
    final upper = trimmed.toUpperCase();

    if (upper.startsWith('2SVOUCHER|') || upper.startsWith('2SEVENT|')) {
      await _applyVoucherInput(trimmed, allowAutoFillCustomer: true);
      return;
    }

    if (upper.startsWith('TEMP-')) {
      setState(() {
        _isTempMode = true;
        _phoneC.text = upper;
        if (_selectedVoucher?.isUserVoucher == true) _selectedVoucher = null;
      });
      return;
    }

    final clean = widget.ctrl.normalizePhone(trimmed.replaceFirst('2SMEMBER|', ''));
    setState(() {
      _isTempMode = false;
      _phoneC.text = clean;
      _suggestions = [];
      if (_selectedVoucher != null && _selectedVoucher!.isUserVoucher && _selectedVoucher!.ownerPhone != clean) {
        _selectedVoucher = null;
      }
    });
    final member = await widget.ctrl.lookupMemberByPhone(clean);
    if (!mounted) return;
    setState(() {
      _foundMember = member;
      if (member != null) _nameC.text = member.name;
    });
  }

  Future<void> _scanQrCustomerOrVoucher() async {
    final raw = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const QrScannerPage()));
    if (mounted && raw != null) await _lookupExactCustomer(raw);
  }

  Future<void> _scanVoucherOnly() async {
    final raw = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const QrScannerPage()));
    if (!mounted || raw == null) return;
    final trimmed = raw.trim();
    if (trimmed.toUpperCase().startsWith('2SMEMBER|')) {
      _showMsg('Itu QR Kartu Member, bukan QR Voucher. Scan QR dari menu Voucher Saya.', isError: true);
      return;
    }
    await _applyVoucherInput(trimmed, allowAutoFillCustomer: _currentTargetPhone.isEmpty && !_isTempMode);
  }

  Future<void> _applyVoucherInput(String rawInput, {bool allowAutoFillCustomer = false}) async {
    final clean = rawInput.trim();
    if (clean.isEmpty) {
      _showMsg('Masukkan kode voucher atau scan QR terlebih dahulu.', isError: true);
      return;
    }

    final upper = clean.toUpperCase();
    final curTarget = _currentTargetPhone;

    // Cek kepemilikan QR Voucher sebelum memanggil server jika pelanggan sudah diisi
    if (upper.startsWith('2SVOUCHER|')) {
      final parts = clean.split('|');
      if (parts.length < 3) {
        _showMsg('Format QR Voucher tidak valid.', isError: true);
        return;
      }
      final qrOwner = widget.ctrl.normalizePhone(parts[1]);
      if (curTarget.isNotEmpty) {
        if (_isTempMode || curTarget.startsWith('TEMP-')) {
          _showMsg('Ditolak: Voucher pribadi milik $qrOwner tidak bisa dipakai di mode Tanpa No. HP.', isError: true);
          return;
        }
        if (qrOwner != curTarget) {
          _showMsg('Ditolak: Voucher ini milik akun lain ($qrOwner), tidak bisa digunakan untuk pelanggan ini!', isError: true);
          return;
        }
      } else if (!allowAutoFillCustomer) {
        _showMsg('Isi No. HP pelanggan terlebih dahulu sebelum memakai voucher pribadi.', isError: true);
        return;
      }
    }

    setState(() => _checkingVoucher = true);
    final res = await widget.ctrl.validateVoucherCode(
      rawInput: clean,
      targetPhone: curTarget.isEmpty ? (upper.startsWith('2SVOUCHER|') ? '' : 'TEMP-PREVIEW') : curTarget,
      targetType: 'Servis',
      subtotal: _subtotalCalc,
    );
    if (!mounted) return;
    setState(() => _checkingVoucher = false);

    if (res.error != null || res.voucher == null) {
      _showMsg(res.error ?? 'Kode voucher tidak valid.', isError: true);
      return;
    }

    final v = res.voucher!;
    if (v.isUserVoucher && curTarget.isEmpty && (res.ownerPhoneFromQr ?? '').isNotEmpty && allowAutoFillCustomer) {
      final ownerPhone = res.ownerPhoneFromQr!;
      final member = await widget.ctrl.lookupMemberByPhone(ownerPhone);
      if (!mounted) return;
      setState(() {
        _isTempMode = false;
        _foundMember = member;
        _phoneC.text = member?.phone ?? ownerPhone;
        if (member != null && _nameC.text.trim().isEmpty) _nameC.text = member.name;
        _suggestions = [];
      });
    }

    setState(() {
      _selectedVoucher = v;
      _voucherCodeC.clear();
    });
    _showMsg(
      '${v.isEvent ? "Promo Event" : "Voucher Member"} "${v.title}" (-${widget.ctrl.formatRupiah(v.discountAmount)}) dipasang!',
      isSuccess: true,
    );
  }

  // DIALOG PILIH & FILTER VOUCHER (VOUCHER MILIK PELANGGAN + VOUCHER DISKON EVENT)
  Future<void> _showAdminSelectVoucherDialog() async {
    final curTarget = _currentTargetPhone;
    final hasMemberPhone = curTarget.isNotEmpty && !curTarget.startsWith('TEMP-');

    List<UserVoucher> userVouchers = [];
    if (hasMemberPhone) {
      final allUv = await widget.ctrl.fetchUserVouchersDirect(curTarget);
      userVouchers = allUv.where((v) => v.isAvailable && (v.applicableTo == 'Semua' || v.applicableTo == 'Servis')).toList();
    }

    final eventVouchers = widget.ctrl.eventVouchers
        .where((ev) => ev.isCurrentlyValid && (ev.applicableTo == 'Semua' || ev.applicableTo == 'Servis'))
        .toList();

    if (!mounted) return;
    if (userVouchers.isEmpty && eventVouchers.isEmpty) {
      _showMsg(hasMemberPhone
          ? 'Tidak ada voucher pelanggan atau promo event Servis yang aktif.'
          : 'Belum ada promo event Servis aktif. Isi No. HP member untuk melihat voucher akunnya.');
      return;
    }

    String query = '';
    String filterTab = 'ALL'; // ALL | USER | EVENT | ELIGIBLE

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final q = query.trim().toLowerCase();
          final sub = _subtotalCalc;

          final filteredUser = userVouchers.where((v) {
            if (filterTab == 'EVENT') return false;
            if (filterTab == 'ELIGIBLE' && sub < v.minSpend) return false;
            if (q.isNotEmpty && !v.code.toLowerCase().contains(q) && !v.title.toLowerCase().contains(q)) return false;
            return true;
          }).toList();

          final filteredEvent = eventVouchers.where((ev) {
            if (filterTab == 'USER') return false;
            if (filterTab == 'ELIGIBLE' && sub < ev.minSpend) return false;
            if (q.isNotEmpty && !ev.code.toLowerCase().contains(q) && !ev.title.toLowerCase().contains(q)) return false;
            return true;
          }).toList();

          return AlertDialog(
            title: Text(hasMemberPhone ? 'Pilih & Filter Voucher (${_nameC.text.trim().isEmpty ? curTarget : _nameC.text.trim()})' : 'Pilih & Filter Promo Event'),
            content: SizedBox(
              width: double.maxFinite,
              height: 410,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    onChanged: (v) => setDlg(() => query = v),
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.search, size: 18),
                      hintText: 'Filter kode / nama voucher...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(label: const Text('Semua', style: TextStyle(fontSize: 11)), selected: filterTab == 'ALL', onSelected: (_) => setDlg(() => filterTab = 'ALL')),
                        const SizedBox(width: 6),
                        if (hasMemberPhone) ...[
                          ChoiceChip(label: Text('Akun (${userVouchers.length})', style: const TextStyle(fontSize: 11)), selected: filterTab == 'USER', onSelected: (_) => setDlg(() => filterTab = 'USER')),
                          const SizedBox(width: 6),
                        ],
                        ChoiceChip(label: Text('Event (${eventVouchers.length})', style: const TextStyle(fontSize: 11)), selected: filterTab == 'EVENT', onSelected: (_) => setDlg(() => filterTab = 'EVENT')),
                        const SizedBox(width: 6),
                        ChoiceChip(label: const Text('Cocok Nominal', style: TextStyle(fontSize: 11)), selected: filterTab == 'ELIGIBLE', onSelected: (_) => setDlg(() => filterTab = 'ELIGIBLE')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: (filteredUser.isEmpty && filteredEvent.isEmpty)
                        ? const Center(child: Text('Tidak ada voucher yang cocok dengan filter.', style: TextStyle(color: JpColors.navyMuted, fontSize: 12.5)))
                        : ListView(
                            children: [
                              if (filteredUser.isNotEmpty) ...[
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 4),
                                  child: Text('Voucher Milik Pelanggan', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Color(0xFF7B1FA2))),
                                ),
                                ...filteredUser.map((v) {
                                  final eligible = sub >= v.minSpend;
                                  return Card(
                                    child: ListTile(
                                      dense: true,
                                      title: Text(v.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      subtitle: Text('${v.code} • Potongan ${widget.ctrl.formatRupiah(v.discountAmount)} • Min. ${widget.ctrl.formatRupiah(v.minSpend)}', style: const TextStyle(fontSize: 11)),
                                      trailing: FilledButton(
                                        style: FilledButton.styleFrom(backgroundColor: eligible ? JpColors.orange : Colors.grey),
                                        onPressed: () {
                                          if (!eligible) {
                                            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Subtotal servis belum mencapai minimal ${widget.ctrl.formatRupiah(v.minSpend)}')));
                                            return;
                                          }
                                          setState(() {
                                            _selectedVoucher = AppliedServiceVoucher(
                                              id: v.id,
                                              kind: 'user',
                                              code: v.code,
                                              title: v.title,
                                              applicableTo: v.applicableTo,
                                              discountAmount: v.discountAmount,
                                              minSpend: v.minSpend,
                                              ownerPhone: curTarget,
                                            );
                                          });
                                          Navigator.pop(ctx);
                                        },
                                        child: const Text('Pakai', style: TextStyle(fontSize: 11.5)),
                                      ),
                                    ),
                                  );
                                }),
                                const SizedBox(height: 8),
                              ],
                              if (filteredEvent.isNotEmpty) ...[
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 4),
                                  child: Text('Voucher Diskon Event (Kode Umum)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Color(0xFF0F766E))),
                                ),
                                ...filteredEvent.map((ev) {
                                  final eligible = sub >= ev.minSpend;
                                  final quotaText = ev.quota < 0 ? 'Kuota ∞' : 'Sisa ${ev.quota - ev.usedCount}';
                                  return Card(
                                    child: ListTile(
                                      dense: true,
                                      title: Text(ev.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      subtitle: Text('${ev.code} • -${widget.ctrl.formatRupiah(ev.discountAmount)} • Min. ${widget.ctrl.formatRupiah(ev.minSpend)} • $quotaText', style: const TextStyle(fontSize: 11)),
                                      trailing: FilledButton(
                                        style: FilledButton.styleFrom(backgroundColor: eligible ? const Color(0xFF0F766E) : Colors.grey),
                                        onPressed: () async {
                                          if (!eligible) {
                                            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Subtotal servis belum mencapai minimal ${widget.ctrl.formatRupiah(ev.minSpend)}')));
                                            return;
                                          }
                                          Navigator.pop(ctx);
                                          await _applyVoucherInput(ev.code);
                                        },
                                        child: const Text('Pakai', style: TextStyle(fontSize: 11.5)),
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ],
                          ),
                  ),
                ],
              ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup'))],
          );
        },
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
    final branches = widget.ctrl.branches.where((branch) => branch.isActive).toList();
    final branch = _selectedBranch(branches);
    if (branch == null) {
      _showMsg('Pilih cabang aktif sebelum menyimpan nota.', isError: true);
      return;
    }
    if (!isTemp && phone.length < 9) { _showMsg('Nomor HP wajib diisi atau klik Tanpa No. HP.', isError: true); return; }
    if (_nameC.text.trim().isEmpty || _brandC.text.trim().isEmpty || _typeC.text.trim().isEmpty || _damageC.text.trim().isEmpty) {
      _showMsg('Nama, Merek, Type, & Kerusakan wajib diisi.', isError: true);
      return;
    }

    // Validasi ulang voucher yang terpasang sebelum menyimpan nota
    if (_selectedVoucher != null) {
      if (_subtotalCalc < _selectedVoucher!.minSpend) {
        _showMsg('Subtotal saat ini belum memenuhi minimal belanja voucher (${widget.ctrl.formatRupiah(_selectedVoucher!.minSpend)}).', isError: true);
        return;
      }
      if (_selectedVoucher!.isUserVoucher && (isTemp || phone != _selectedVoucher!.ownerPhone)) {
        _showMsg('Voucher pribadi tidak cocok dengan nomor pelanggan pada nota ini!', isError: true);
        return;
      }
      setState(() => _saving = true);
      final check = await widget.ctrl.validateVoucherCode(
        rawInput: _selectedVoucher!.isUserVoucher ? '2SVOUCHER|$phone|${_selectedVoucher!.id}|${_selectedVoucher!.code}' : _selectedVoucher!.code,
        targetPhone: phone,
        targetType: 'Servis',
        subtotal: _subtotalCalc,
      );
      if (check.error != null) {
        if (mounted) setState(() => _saving = false);
        _showMsg(check.error!, isError: true);
        return;
      }
    }

    final totalCost = _calcTotal, dpVal = _num(_dpC);
    if (_paymentStatus == 'DP' && dpVal <= 0) {
      if (mounted) setState(() => _saving = false);
      _showMsg('Masukkan nominal DP.', isError: true);
      return;
    }

    final mainWarr = int.tryParse(_warrantyC.text.trim()) ?? 30;
    final repairText = _repairC.text.trim().isEmpty ? 'Pengecekan & Servis' : _repairC.text.trim();
    final warranties = _extraWarranties.isNotEmpty ? _extraWarranties : (mainWarr > 0 ? [WarrantyPartItem(componentName: repairText, durationDays: mainWarr)] : <WarrantyPartItem>[]);

    setState(() => _saving = true);
    final appliedVoucher = _selectedVoucher;
    final order = await widget.ctrl.addNewService(
      custPhone: phone, custName: _nameC.text.trim(), brand: _brandC.text.trim(), deviceType: _typeC.text.trim(),
      complaint: _damageC.text.trim(), repairAction: repairText, cost: totalCost, warrantyDays: mainWarr,
      paymentStatus: _paymentStatus, paidAmount: _paymentStatus == 'Lunas' ? totalCost : (_paymentStatus == 'DP' ? dpVal : 0),
      beforePhotoUrl: _beforePhotoUrl, afterPhotoUrl: _afterPhotoUrl, branchName: branch.name,
      branchAddress: branch.address,
      technician: _techC.text.trim(), laborCost: _num(_laborC), customerPartsCost: _num(_partsC),
      discount: _num(_discC) + (appliedVoucher?.discountAmount ?? 0),
      voucherCode: appliedVoucher?.code ?? '',
      voucherTitle: appliedVoucher?.title ?? '',
      voucherKind: appliedVoucher?.kind ?? '',
      voucherDiscount: appliedVoucher?.discountAmount ?? 0,
      isCostConfirmed: _isCostConfirmed, paymentMethod: _paymentStatus == 'Belum Bayar' ? '-' : _paymentMethod,
      estimatedCompletionAt: _estimatedAt, warrantyItems: warranties,
    );

    if (appliedVoucher != null) {
      final vErr = await widget.ctrl.useAppliedServiceVoucher(
        appliedVoucher,
        usedRef: order.invoiceNo,
        targetPhone: phone,
        subtotal: _subtotalCalc,
      );
      if (vErr != null && mounted) {
        _showMsg('Nota tersimpan, namun status voucher gagal dicatat: $vErr', isError: true);
      }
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
          if (appliedVoucher != null)
            Text(
              'Voucher   : ${appliedVoucher.title} [${appliedVoucher.code}] (-${widget.ctrl.formatRupiah(appliedVoucher.discountAmount)})',
              style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
            ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity, padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10), border: Border.all(color: JpColors.gold)),
            child: Text('Kode Klaim Akun: ${order.claimCode}\n(Berikan ke pelanggan untuk klaim/ganti nomor mandiri)', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: JpColors.navy)),
          ),
        ]),
        actions: [
          TextButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: claimTxt)); _showMsg('Disalin!'); }, icon: const Icon(Icons.copy, size: 17), label: const Text('Salin Klaim')),
          if (!isTemp && widget.onSendWa != null) TextButton.icon(onPressed: () async { Navigator.pop(ctx); await widget.onSendWa!(order); }, icon: const Icon(Icons.chat, color: Colors.green), label: const Text('Kirim WA')),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Selesai')),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Widget _buildVoucherBox() {
    final v = _selectedVoucher;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: v != null ? Colors.green : JpColors.gold),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.confirmation_number, color: v != null ? Colors.green[700] : const Color(0xFF7B1FA2), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('Voucher / Kode Promo Event', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: JpColors.navy)),
                        if (v != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: (v.isEvent ? const Color(0xFF0F766E) : const Color(0xFF7B1FA2)).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              v.isEvent ? 'EVENT' : 'AKUN',
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: v.isEvent ? const Color(0xFF0F766E) : const Color(0xFF7B1FA2)),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      v != null
                          ? '${v.title} (${v.code}) • -${widget.ctrl.formatRupiah(v.discountAmount)}'
                          : 'Input kode promo event / voucher pelanggan atau scan QR',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: v != null ? FontWeight.w900 : FontWeight.w600,
                        color: v != null ? Colors.green[800] : JpColors.navyMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (v != null)
                IconButton(
                  tooltip: 'Hapus Voucher',
                  icon: const Icon(Icons.close, color: Colors.red, size: 19),
                  onPressed: () => setState(() => _selectedVoucher = null),
                ),
            ],
          ),
          if (v == null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _voucherCodeC,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      labelText: 'Ketik Kode Voucher / Event',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: JpColors.orange, padding: const EdgeInsets.symmetric(horizontal: 14)),
                    onPressed: _checkingVoucher ? null : () => _applyVoucherInput(_voucherCodeC.text),
                    child: _checkingVoucher
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Pakai', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: JpColors.navy),
                    onPressed: _checkingVoucher ? null : _scanVoucherOnly,
                    icon: const Icon(Icons.qr_code_scanner, size: 16, color: JpColors.orange),
                    label: const Text('Scan QR Voucher', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7B1FA2)),
                    onPressed: _checkingVoucher ? null : _showAdminSelectVoucherDialog,
                    icon: const Icon(Icons.filter_list, size: 16),
                    label: const Text('Pilih & Filter', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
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
                if (_isTempMode) IconButton(onPressed: () => setState(() { _isTempMode = false; _phoneC.clear(); _suggestions = []; if (_selectedVoucher?.isUserVoucher == true) _selectedVoucher = null; }), icon: const Icon(Icons.close, color: Colors.red)),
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
          ListenableBuilder(
            listenable: widget.ctrl,
            builder: (context, _) {
              final branches = widget.ctrl.branches.where((branch) => branch.isActive).toList();
              final selectedBranch = _selectedBranch(branches);
              return DropdownButtonFormField<String>(
                key: ValueKey(selectedBranch?.id),
                value: selectedBranch?.id,
                decoration: const InputDecoration(labelText: 'Cabang Tempat Service', border: OutlineInputBorder()),
                hint: Text(branches.isEmpty ? 'Memuat daftar cabang...' : 'Pilih cabang'),
                items: branches.map((branch) => DropdownMenuItem(value: branch.id, child: Text(branch.name))).toList(),
                onChanged: branches.isEmpty ? null : (id) => setState(() => _branchId = id),
              );
            },
          ),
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
          const SizedBox(height: 10),
          _buildVoucherBox(),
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
