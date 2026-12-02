import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_config.dart';
import 'create_nota_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'menu_layanan_page.dart';
import 'photo_viewer_page.dart';
import 'service_nota_page.dart';
import 'service_progress_page.dart';

class ServiceDetailPage extends StatelessWidget {
  final AppDataController ctrl;
  final ServiceOrder order;
  final bool isPreview;

  const ServiceDetailPage({
    super.key,
    required this.ctrl,
    required this.order,
    this.isPreview = false,
  });

  String _formatDateOnly(DateTime dt) {
    const months = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _formatTimeOnly(DateTime dt) => '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} WITA';

  ({Color bg, Color fg, IconData icon}) _statusStyle(String status) {
    final s = status.toLowerCase();
    if (s == 'selesai' || s == 'diambil') return (bg: const Color(0xFF2E9E49), fg: Colors.white, icon: Icons.check_circle);
    if (s == 'dibatalkan' || s == 'batal') return (bg: const Color(0xFFD32F2F), fg: Colors.white, icon: Icons.cancel);
    if (s == 'diterima' || s == 'menunggu') return (bg: const Color(0xFFFFB74D), fg: JpColors.navy, icon: Icons.hourglass_top_rounded);
    return (bg: JpColors.orange, fg: Colors.white, icon: Icons.sync);
  }

  List<ServiceStatusStep> _resolveTimeline(ServiceOrder s) {
    if (s.statusHistory.isNotEmpty) return s.statusHistory;
    final lower = s.status.toLowerCase();
    if (lower == 'dibatalkan' || lower == 'batal') {
      return [
        ServiceStatusStep(title: 'Service Diterima', timestamp: s.createdAt, isDone: true),
        ServiceStatusStep(title: 'Dibatalkan', timestamp: s.completedAt ?? s.createdAt, note: s.techNote, isActive: true),
      ];
    }
    const ordered = ['Diterima', 'Dicek', 'Diperbaiki', 'Selesai', 'Diambil'];
    final curIdx = ordered.indexOf(ctrl.normalizeStage(s.status));
    return List.generate(ordered.length, (i) => ServiceStatusStep(
          title: ordered[i],
          timestamp: i == 0 ? s.createdAt : (i == curIdx ? (s.completedAt ?? s.createdAt) : null),
          isDone: i < curIdx || (curIdx >= 3 && i <= curIdx),
          isActive: i == curIdx,
        ));
  }

  List<WarrantyPartItem> _resolveWarranties(ServiceOrder s) {
    if (s.status.toLowerCase() == 'dibatalkan' || s.status.toLowerCase() == 'batal') return const [];
    if (s.warrantyItems.isNotEmpty) return s.warrantyItems;
    if (s.warrantyDays <= 0) return const [];
    return [WarrantyPartItem(componentName: s.replacedPart.isNotEmpty ? s.replacedPart : s.fullDeviceName, durationDays: s.warrantyDays)];
  }

  Future<void> _shareSummary(BuildContext context, ServiceOrder s) async {
    final costText = (s.isCostConfirmed && s.totalCost > 0) ? ctrl.formatRupiah(s.totalCost) : 'Menunggu konfirmasi';
    final msg = '*Info Service 2S Service HP*\nNo. Service: ${s.id}\nNo. Nota: ${s.invoiceNo}\nUnit: ${s.fullDeviceName}\nTindakan: ${s.replacedPart}\nStatus: ${s.status}\nBiaya: $costText';
    await Clipboard.setData(ClipboardData(text: msg));
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ringkasan detail service disalin!')));
    await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  Future<void> _contactUsWa(ServiceOrder s) async {
    final msg = 'Halo Admin 2S Service HP, saya ingin menanyakan detail service:\nNo. Service: ${s.id}\nNo. Nota: ${s.invoiceNo}\nUnit: ${s.fullDeviceName}';
    await launchUrl(Uri.parse('https://wa.me/${AppConfig.businessWaNumber}?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final s = isPreview ? order : (ctrl.services.where((e) => e.id == order.id).firstOrNull ?? order);
    final st = _statusStyle(s.status);
    final timeline = _resolveTimeline(s);
    final warranties = _resolveWarranties(s);
    final isCancelled = s.status.toLowerCase() == 'dibatalkan' || s.status.toLowerCase() == 'batal';
    final isDone = s.status.toLowerCase() == 'selesai' || s.status.toLowerCase() == 'diambil';
    final isAdmin = ctrl.isAdminMode && ctrl.canUseAdmin && !isPreview;

    return Scaffold(
      body: JpBackdrop(
        topFuji: true,
        bottomFuji: true,
        child: SafeArea(
          child: Column(
            children: [
              // HEADER
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.white.withValues(alpha: 0.9),
                      child: IconButton(padding: EdgeInsets.zero, icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy), onPressed: () => Navigator.pop(context)),
                    ),
                    const Expanded(child: Text('Detail Service', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: JpColors.navy))),
                    if (isAdmin)
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          tooltip: 'Kelola Progres (Kasir)',
                          icon: const Icon(Icons.tune, size: 18, color: JpColors.orange),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceProgressPage(ctrl: ctrl, order: s, isAdmin: true))),
                        ),
                      )
                    else
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                        child: IconButton(padding: EdgeInsets.zero, tooltip: 'Bagikan', icon: const Icon(Icons.share, size: 17, color: JpColors.navy), onPressed: () => _shareSummary(context, s)),
                      ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                  children: [
                    // 1. INFORMASI PERANGKAT
                    _whiteCard(
                      child: Row(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(14), border: Border.all(color: JpColors.inputBorder)),
                            clipBehavior: Clip.antiAlias,
                            child: s.beforePhotoUrl.isNotEmpty
                                ? Image.network(s.beforePhotoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.smartphone, color: JpColors.navy, size: 34))
                                : const Icon(Icons.smartphone_rounded, color: JpColors.navy, size: 34),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.fullDeviceName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: JpColors.navy)),
                                const SizedBox(height: 2),
                                Text(s.replacedPart.isNotEmpty ? s.replacedPart : s.complaint, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: JpColors.navyMuted)),
                                Text('ID: ${s.id}', style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: st.bg, borderRadius: BorderRadius.circular(20)),
                                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(st.icon, size: 13, color: st.fg),
                                    const SizedBox(width: 5),
                                    Text(s.status, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: st.fg)),
                                  ]),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 2. FOTO BEFORE & AFTER INTERAKTIF (TAP -> ZOOM, DOWNLOAD, TANYA WA)
                    _whiteCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Foto Kondisi (Before & After)', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                              Text('Tap foto untuk Zoom / Tanya', style: TextStyle(fontSize: 11, color: JpColors.orange, fontWeight: FontWeight.w700)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: _clickablePhotoBox(context, title: 'Foto Before', url: s.beforePhotoUrl, order: s)),
                              const SizedBox(width: 10),
                              Expanded(child: _clickablePhotoBox(context, title: 'Foto After', url: s.afterPhotoUrl, order: s)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 3. INFORMASI TRANSAKSI & DETAIL PERBAIKAN
                    _whiteCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoIconRow(Icons.calendar_today, 'Tanggal Diterima', _formatDateOnly(s.createdAt)),
                          const SizedBox(height: 8),
                          _infoIconRow(Icons.access_time, 'Waktu Diterima', _formatTimeOnly(s.createdAt)),
                          if (s.estimatedCompletionAt != null && !isDone && !isCancelled) ...[
                            const SizedBox(height: 8),
                            _infoIconRow(Icons.schedule, 'Estimasi Selesai', '${_formatDateOnly(s.estimatedCompletionAt!)} • ${_formatTimeOnly(s.estimatedCompletionAt!)}'),
                          ],
                          if (isDone && s.completedAt != null) ...[
                            const SizedBox(height: 8),
                            _infoIconRow(Icons.check_circle_outline, 'Waktu Selesai', '${_formatDateOnly(s.completedAt!)} • ${_formatTimeOnly(s.completedAt!)}'),
                          ],
                          const SizedBox(height: 8),
                          _infoIconRow(Icons.receipt_long, 'No. Nota', s.invoiceNo),
                          const SizedBox(height: 8),
                          _infoIconRow(Icons.storefront, 'Cabang Service', s.branchName),
                          const Divider(height: 22),
                          const Row(children: [
                            Icon(Icons.settings, size: 18, color: JpColors.navy),
                            SizedBox(width: 6),
                            Text('Detail Perbaikan', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                          ]),
                          const SizedBox(height: 8),
                          _kvRow('Keluhan', s.complaint),
                          if (s.techNote.isNotEmpty) _kvRow('Pemeriksaan', s.techNote),
                          _kvRow('Tindakan', s.replacedPart),
                          if (s.technician.isNotEmpty) _kvRow('Teknisi', s.technician),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 4. RINCIAN BIAYA
                    _whiteCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Rincian Biaya & Pembayaran', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                          const SizedBox(height: 8),
                          if (!s.isCostConfirmed || (s.totalCost <= 0 && !isDone))
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(10), border: Border.all(color: JpColors.gold)),
                              child: const Text('Biaya akhir belum dikonfirmasi. Akan diinformasikan setelah pemeriksaan teknisi selesai.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy)),
                            )
                          else ...[
                            if (s.laborCost > 0) _kvRow('Biaya Jasa', ctrl.formatRupiah(s.laborCost)),
                            if (s.customerPartsCost > 0) _kvRow('Harga Sparepart', ctrl.formatRupiah(s.customerPartsCost)),
                            if (s.discount > 0) _kvRow('Diskon', '- ${ctrl.formatRupiah(s.discount)}'),
                            const Divider(height: 16),
                            _kvRow('Total Biaya', ctrl.formatRupiah(s.totalCost), bold: true),
                            _kvRow('Status Bayar', s.paymentStatus),
                            if (s.paymentMethod.isNotEmpty && s.paymentMethod != '-') _kvRow('Metode', s.paymentMethod),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 5. TIMELINE STATUS SERVICE
                    _whiteCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Status Service', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
                          const SizedBox(height: 12),
                          ...List.generate(timeline.length, (i) {
                            final step = timeline[i];
                            final isLast = i == timeline.length - 1;
                            final dotColor = step.isActive
                                ? (isCancelled ? Colors.red : JpColors.orange)
                                : (step.isDone ? const Color(0xFF2E9E49) : JpColors.navyMuted.withValues(alpha: 0.35));

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Column(children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                                    child: Icon(step.isDone || step.isActive ? (isCancelled && step.isActive ? Icons.close : Icons.check) : Icons.circle, size: 13, color: Colors.white),
                                  ),
                                  if (!isLast) Container(width: 2, height: 34, color: dotColor.withValues(alpha: 0.4)),
                                ]),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(step.title, style: TextStyle(fontSize: 13.5, fontWeight: step.isDone || step.isActive ? FontWeight.w800 : FontWeight.w600, color: step.isDone || step.isActive ? JpColors.navy : JpColors.navyMuted)),
                                        if (step.timestamp != null) Text(ctrl.formatDateTime(step.timestamp!), style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                                        if (step.note.isNotEmpty) Text(step.note, style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 6. INFORMASI GARANSI
                    _whiteCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(children: [
                            Icon(Icons.verified_user, color: JpColors.navy, size: 19),
                            SizedBox(width: 8),
                            Text('Informasi Garansi', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
                          ]),
                          const SizedBox(height: 10),
                          if (warranties.isEmpty)
                            const Text('Tidak ada garansi aktif untuk transaksi ini.', style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted))
                          else
                            ...warranties.map((w) {
                              final start = s.completedAt ?? s.createdAt;
                              final end = start.add(Duration(days: w.durationDays));
                              final activeNow = isDone && DateTime.now().isBefore(end);
                              final statusLabel = !isDone ? 'Aktif setelah selesai' : (activeNow ? 'Aktif' : 'Berakhir');
                              final statusColor = !isDone ? Colors.orange[800]! : (activeNow ? const Color(0xFF2E9E49) : Colors.red);

                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(12), border: Border.all(color: JpColors.gold.withValues(alpha: 0.7))),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                      Expanded(child: Text(w.componentName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: JpColors.navy))),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                                        child: Text(statusLabel, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: statusColor)),
                                      ),
                                    ]),
                                    const SizedBox(height: 4),
                                    Text('Durasi: ${w.durationDays} Hari • ${_formatDateOnly(start)} s/d ${_formatDateOnly(end)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: JpColors.navy)),
                                    const SizedBox(height: 4),
                                    Text('Ketentuan: ${w.terms}', style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 7. TOMBOL AKSI DETAIL
                    JpOrangeButton(
                      label: 'Lihat Nota',
                      icon: Icons.receipt_long,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceNotaPage(ctrl: ctrl, order: s))),
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _whiteOutlineBtn(Icons.share, 'Bagikan Nota', () => _shareSummary(context, s))),
                      const SizedBox(width: 8),
                      Expanded(child: _whiteOutlineBtn(Icons.location_on_outlined, 'Lokasi Cabang', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BranchesTemplatePage())))),
                    ]),
                    if (ctrl.isAdminMode && ctrl.canUseAdmin) ...[
                      const SizedBox(height: 8),
                      _whiteOutlineBtn(Icons.build_circle_outlined, 'Service Lagi (Buat Nota Baru)', () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateNotaPage(ctrl: ctrl)))),
                    ],
                    const SizedBox(height: 16),

                    _whiteCard(
                      child: Row(
                        children: [
                          Image.asset('assets/images/mascot_girl.png', height: 68, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const CircleAvatar(radius: 28, backgroundColor: Color(0xFFFFD54F), child: Icon(Icons.support_agent, color: JpColors.navy, size: 30))),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Butuh Bantuan?', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: JpColors.navy)),
                                const Text('Hubungi kami jika ada kendala setelah service.', style: TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: 36,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(backgroundColor: JpColors.navy, padding: const EdgeInsets.symmetric(horizontal: 14)),
                                    onPressed: () => _contactUsWa(s),
                                    icon: const Icon(Icons.headset_mic, size: 16),
                                    label: const Text('Hubungi Kami', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _clickablePhotoBox(BuildContext context, {required String title, required String url, required ServiceOrder order}) {
    final hasImg = url.isNotEmpty;
    return GestureDetector(
      onTap: hasImg
          ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => PhotoViewerPage(title: title, imageUrl: url, order: order)))
          : null,
      child: Column(
        children: [
          Container(
            height: 122,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8EC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: hasImg ? JpColors.gold : JpColors.inputBorder, width: hasImg ? 1.5 : 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasImg
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: JpColors.navyMuted))),
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(10)),
                          child: const Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.zoom_in, color: Colors.white, size: 13),
                            SizedBox(width: 3),
                            Text('Zoom', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                          ]),
                        ),
                      ),
                    ],
                  )
                : const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.image_not_supported_outlined, color: JpColors.navyMuted, size: 28),
                      SizedBox(height: 4),
                      Text('Belum ada foto', style: TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                    ],
                  ),
          ),
          const SizedBox(height: 5),
          Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: JpColors.navy)),
        ],
      ),
    );
  }

  Widget _whiteCard({required Widget child}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF0DFC2)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: child,
      );

  Widget _infoIconRow(IconData icon, String label, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 30, height: 30, decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)), child: Icon(icon, size: 16, color: JpColors.navy)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: JpColors.navy)),
              ],
            ),
          ),
        ],
      );

  Widget _kvRow(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 108, child: Text(k, style: const TextStyle(fontSize: 12.5, color: JpColors.navyMuted))),
            const Text(': ', style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted)),
            Expanded(child: Text(v, style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.w900 : FontWeight.w700, color: JpColors.navy))),
          ],
        ),
      );

  Widget _whiteOutlineBtn(IconData icon, String label, VoidCallback onTap) => SizedBox(
        height: 44,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.94), foregroundColor: JpColors.navy, side: const BorderSide(color: JpColors.inputBorder), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
          onPressed: onTap,
          icon: Icon(icon, size: 17),
          label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      );
}
// AKHIR FILE service_detail_page.dart
