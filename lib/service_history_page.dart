import 'package:flutter/material.dart';
import 'create_nota_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'service_detail_page.dart';
import 'service_mock_repository.dart';

class ServiceHistoryPage extends StatefulWidget {
  final AppDataController ctrl;
  const ServiceHistoryPage({super.key, required this.ctrl});

  @override
  State<ServiceHistoryPage> createState() => _ServiceHistoryPageState();
}

class _ServiceHistoryPageState extends State<ServiceHistoryPage> {
  String _selectedFilter = 'Semua'; // Semua, Proses, Selesai, Dibatalkan
  String _query = '';
  bool _usePreview = false;
  final _searchC = TextEditingController();

  @override
  void initState() {
    super.initState();
    final hasLive = _liveMemberOrders().isNotEmpty;
    _usePreview = widget.ctrl.isGuest || !hasLive;
  }

  @override
  void dispose() {
    _searchC.dispose();
    super.dispose();
  }

  List<ServiceOrder> _liveMemberOrders() {
    final ctrl = widget.ctrl;
    if (ctrl.isGuest) return [];
    if (ctrl.isAdminMode && ctrl.canUseAdmin) return ctrl.services;
    return ctrl.services.where((s) => s.customerPhone == ctrl.currentUser!.phone).toList();
  }

  String _filterBucket(String status) {
    final s = status.toLowerCase();
    if (s == 'selesai' || s == 'diambil') return 'Selesai';
    if (s == 'dibatalkan' || s == 'batal') return 'Dibatalkan';
    return 'Proses';
  }

  ({Color bg, Color fg, IconData icon, String label}) _statusStyle(String status) {
    final s = status.toLowerCase();
    if (s == 'selesai' || s == 'diambil') {
      return (bg: const Color(0xFFE6F6EC), fg: const Color(0xFF1E8E3E), icon: Icons.check_circle, label: status);
    }
    if (s == 'dibatalkan' || s == 'batal') {
      return (bg: const Color(0xFFFDECEC), fg: const Color(0xFFD32F2F), icon: Icons.cancel, label: 'Dibatalkan');
    }
    if (s == 'diterima' || s == 'menunggu' || s == 'menunggu cek') {
      return (bg: const Color(0xFFFFF4E5), fg: const Color(0xFF9A5B13), icon: Icons.hourglass_top_rounded, label: status);
    }
    return (bg: const Color(0xFFFFF0DB), fg: const Color(0xFFE65100), icon: Icons.sync, label: status);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final u = ctrl.currentUser;
    final sourceList = _usePreview
        ? ServiceMockRepository.getSampleOrders(memberName: u?.name, memberPhone: u?.phone)
        : _liveMemberOrders();

    final filtered = sourceList.where((s) {
      if (_selectedFilter != 'Semua' && _filterBucket(s.status) != _selectedFilter) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return s.id.toLowerCase().contains(q) ||
          s.invoiceNo.toLowerCase().contains(q) ||
          s.fullDeviceName.toLowerCase().contains(q) ||
          s.replacedPart.toLowerCase().contains(q);
    }).toList();

    final canCreateService = ctrl.isAdminMode && ctrl.canUseAdmin;

    return Scaffold(
      body: JpBackdrop(
        topFuji: true,
        bottomFuji: true,
        child: SafeArea(
          child: Column(
            children: [
              // TOP BAR
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(
                  children: [
                    if (Navigator.canPop(context))
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy),
                          onPressed: () => Navigator.pop(context),
                        ),
                      )
                    else
                      const SizedBox(width: 36),
                    const Expanded(
                      child: Text(
                        'Riwayat Service',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: JpColors.navy),
                      ),
                    ),
                    // Toggle Preview Dummy vs Live Firestore (Read-Only)
                    InkWell(
                      onTap: () => setState(() => _usePreview = !_usePreview),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _usePreview ? const Color(0xFFFFF4D6) : const Color(0xFFE6F6EC),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _usePreview ? JpColors.gold : Colors.green),
                        ),
                        child: Text(
                          _usePreview ? 'Preview' : 'Live',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _usePreview ? const Color(0xFF9A5B13) : Colors.green[800]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // BRANDING HEADER & SUBJUDUL
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const TwoSMemberLogo(scale: 0.62),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Pantau semua perbaikan perangkat Anda', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: JpColors.navy)),
                          Text(
                            _usePreview ? 'Mode Preview Data Contoh (Lokal)' : 'Data Live Transaksi Anda',
                            style: const TextStyle(fontSize: 11, color: JpColors.navyMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // SEARCH BAR
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: JpColors.inputBorder),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 3))],
                  ),
                  child: TextField(
                    controller: _searchC,
                    onChanged: (v) => setState(() => _query = v.trim()),
                    style: const TextStyle(fontSize: 13.5, color: JpColors.navy),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      icon: const Icon(Icons.search, color: JpColors.orange, size: 20),
                      hintText: 'Cari no. service, perangkat, atau no. nota...',
                      hintStyle: TextStyle(color: JpColors.navyMuted.withValues(alpha: 0.75), fontSize: 12.5),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                _searchC.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // SINGLE-ROW FILTER PILLS (Semua | Proses | Selesai | Dibatalkan)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: ['Semua', 'Proses', 'Selesai', 'Dibatalkan'].map((tab) {
                    final active = _selectedFilter == tab;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedFilter = tab),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: active ? const LinearGradient(colors: [Color(0xFFFFC107), Color(0xFFFF7A00)]) : null,
                              color: active ? null : Colors.white.withValues(alpha: 0.9),
                              border: Border.all(color: active ? JpColors.orange : JpColors.inputBorder),
                            ),
                            child: Text(
                              tab,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: active ? Colors.white : JpColors.navy),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),

              // LIST KARTU SERVICE
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Container(
                          margin: const EdgeInsets.all(24),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(18), border: Border.all(color: JpColors.inputBorder)),
                          child: const Text(
                            'Belum ada data service pada filter ini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: JpColors.navyMuted, fontWeight: FontWeight.w600),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 84),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) => _serviceCard(filtered[i]),
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: canCreateService
          ? FloatingActionButton.extended(
              backgroundColor: JpColors.orange,
              foregroundColor: Colors.white,
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateNotaPage(ctrl: ctrl))),
              icon: const Icon(Icons.add),
              label: const Text('Ajukan Servis Baru'),
            )
          : null,
    );
  }

  Widget _serviceCard(ServiceOrder s) {
    final st = _statusStyle(s.status);
    final showCost = s.isCostConfirmed && s.totalCost > 0 && _filterBucket(s.status) != 'Dibatalkan';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF0DFC2)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ServiceDetailPage(ctrl: widget.ctrl, order: s, isPreview: _usePreview),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Foto perangkat atau placeholder bersih
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8EC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: JpColors.inputBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: s.beforePhotoUrl.isNotEmpty
                    ? Image.network(s.beforePhotoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.smartphone, color: JpColors.navy, size: 28))
                    : const Icon(Icons.smartphone_rounded, color: JpColors.navy, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.fullDeviceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: JpColors.navy),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: st.bg, borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(st.icon, size: 12, color: st.fg),
                              const SizedBox(width: 4),
                              Text(st.label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: st.fg)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.replacedPart.isNotEmpty ? s.replacedPart : s.complaint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.id} • ${widget.ctrl.formatDateTime(s.createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: JpColors.navyMuted),
                          ),
                        ),
                        if (showCost)
                          Text(
                            widget.ctrl.formatRupiah(s.totalCost),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: JpColors.orange),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: JpColors.navyMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
// AKHIR FILE service_history_page.dart
