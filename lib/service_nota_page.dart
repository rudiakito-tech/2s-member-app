import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class ServiceNotaPage extends StatelessWidget {
  final AppDataController ctrl;
  final ServiceOrder order;

  const ServiceNotaPage({super.key, required this.ctrl, required this.order});

  String _notaText(ServiceOrder s) {
    final costStr = (s.isCostConfirmed && s.totalCost > 0) ? ctrl.formatRupiah(s.totalCost) : 'Belum dikonfirmasi';
    return '*NOTA SERVICE — ${s.branchName}*\n'
        'No. Nota   : ${s.invoiceNo}\n'
        'No. Service: ${s.id}\n'
        'Member     : ${s.customerName.isEmpty ? "-" : s.customerName}\n'
        'No. HP     : ${s.customerPhone.isEmpty ? "-" : s.customerPhone}\n'
        'Tanggal    : ${ctrl.formatDateTime(s.createdAt)}\n'
        'Perangkat  : ${s.fullDeviceName}\n'
        'Kerusakan  : ${s.complaint}\n'
        'Perbaikan  : ${s.replacedPart}\n'
        'Total Biaya: $costStr\n'
        'Pembayaran : ${s.paymentStatus} (${s.paymentMethod})\n'
        'Garansi    : ${s.warrantyDays > 0 ? "${s.warrantyDays} Hari" : "Tidak ada"}\n\n'
        'Terima kasih telah mempercayakan service Anda di 2S SERVICE!';
  }

  Future<void> _shareNota(BuildContext context, ServiceOrder s) async {
    final text = _notaText(s);
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Isi Nota Service disalin! Membuka WhatsApp...')));
    }
    await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  }

  void _showPdfOrPrintNotice(BuildContext context, String action) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Fitur $action siap dihubungkan ke package pdf/printing. Gunakan "Bagikan Nota" untuk kirim cepat.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = order;
    final costText = (s.isCostConfirmed && s.totalCost > 0) ? ctrl.formatRupiah(s.totalCost) : 'Belum dikonfirmasi';
    final warranties = s.warrantyItems.isNotEmpty
        ? s.warrantyItems
        : (s.warrantyDays > 0 && s.status.toLowerCase() != 'dibatalkan'
            ? [WarrantyPartItem(componentName: s.replacedPart, durationDays: s.warrantyDays)]
            : <WarrantyPartItem>[]);

    return Scaffold(
      body: JpBackdrop(
        topFuji: true,
        bottomFuji: true,
        child: SafeArea(
          child: Column(
            children: [
              // TOP BAR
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
                    const Expanded(
                      child: Text('Nota Service', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: JpColors.navy)),
                    ),
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.white.withValues(alpha: 0.9),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        tooltip: 'Cetak Nota',
                        icon: const Icon(Icons.print_outlined, size: 18, color: JpColors.navy),
                        onPressed: () => _showPdfOrPrintNotice(context, 'Cetak'),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  children: [
                    // KERTAS NOTA DIGITAL PUTIH BERSIH
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.97),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFEBD7B5), width: 1.5),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 14, offset: const Offset(0, 6))],
                      ),
                      child: Column(
                        children: [
                          // HEADER RESMI NOTA (LOGO 2S ASLI)
                          const TwoSMemberLogo(scale: 0.78),
                          const SizedBox(height: 6),
                          const Text('2S SERVICE HANDPHONE & KOMPUTER', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: JpColors.navy, letterSpacing: 0.4)),
                          Text(s.branchName, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: JpColors.orange)),
                          Text(s.branchAddress, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                          const Divider(height: 22),

                          const Text('NOTA SERVICE', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy, letterSpacing: 1)),
                          Text('No. ${s.invoiceNo}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: JpColors.navy)),
                          Text('ID Service: ${s.id}', style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                          const SizedBox(height: 12),

                          // IDENTITAS MEMBER & PERANGKAT (100% DARI DATA TRANSAKSI)
                          _notaRow('Nama Member', s.customerName.isEmpty ? '-' : s.customerName),
                          if (s.customerPhone.isNotEmpty) _notaRow('No. HP', s.customerPhone),
                          _notaRow('Tanggal', ctrl.formatDateTime(s.createdAt)),
                          _notaRow('Perangkat', s.fullDeviceName),
                          _notaRow('Kerusakan', s.complaint),
                          const SizedBox(height: 12),

                          // TABEL RINCIAN BIAYA
                          Container(
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFCBD5E1))),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                Container(
                                  color: const Color(0xFFF1F5F9),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  child: const Row(
                                    children: [
                                      SizedBox(width: 26, child: Text('No', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: JpColors.navy))),
                                      Expanded(child: Text('Jenis Service / Rincian', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: JpColors.navy))),
                                      Text('Harga', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: JpColors.navy)),
                                    ],
                                  ),
                                ),
                                if (s.isCostConfirmed && (s.laborCost > 0 || s.customerPartsCost > 0)) ...[
                                  if (s.customerPartsCost > 0) _tableRow('1', 'Sparepart (${s.replacedPart})', ctrl.formatRupiah(s.customerPartsCost)),
                                  if (s.laborCost > 0) _tableRow(s.customerPartsCost > 0 ? '2' : '1', 'Biaya Jasa Perbaikan', ctrl.formatRupiah(s.laborCost)),
                                  if (s.discount > 0) _tableRow('-', 'Diskon Member', '- ${ctrl.formatRupiah(s.discount)}'),
                                ] else
                                  _tableRow('1', '${s.replacedPart} (${s.fullDeviceName})', costText),
                                const Divider(height: 1),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('Total Biaya', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                                      Text(costText, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: JpColors.navy)),
                                    ],
                                  ),
                                ),
                                Container(
                                  color: const Color(0xFFF8FAFC),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('Pembayaran', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: JpColors.navyMuted)),
                                      Text('${s.paymentStatus}${s.paymentMethod != "-" && s.paymentMethod.isNotEmpty ? " (${s.paymentMethod})" : ""}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: JpColors.navy)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // BOX GARANSI DI NOTA
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.verified_user, color: Color(0xFF1E56A0), size: 22),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: warranties.isEmpty
                                      ? const Text('Tidak ada garansi untuk transaksi ini.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy))
                                      : Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: warranties
                                              .map((w) => Text('Garansi : ${w.durationDays} Hari (${w.componentName})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy)))
                                              .toList(),
                                        ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          const Text('Terima Kasih', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: JpColors.navy)),
                          const Text('Telah Mempercayakan Service Anda di 2S SERVICE', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
                          const SizedBox(height: 14),

                          // QR CODE + BARCODE STRIP NOTA
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              QrImageView(data: '2SNOTA|${s.invoiceNo}|${s.id}', version: QrVersions.auto, size: 76, backgroundColor: Colors.white),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  children: [
                                    SizedBox(
                                      height: 40,
                                      width: double.infinity,
                                      child: CustomPaint(painter: _BarcodeVisualPainter(s.invoiceNo)),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(s.invoiceNo, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: JpColors.navy)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // TOMBOL AKSI NOTA (PDF, BAGIKAN, CETAK)
                    JpOrangeButton(
                      label: 'Unduh PDF',
                      icon: Icons.picture_as_pdf_outlined,
                      onTap: () => _showPdfOrPrintNotice(context, 'Unduh PDF'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.94), foregroundColor: JpColors.navy, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
                              onPressed: () => _shareNota(context, s),
                              icon: const Icon(Icons.share, size: 17),
                              label: const Text('Bagikan Nota', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.94), foregroundColor: JpColors.navy, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
                              onPressed: () => _showPdfOrPrintNotice(context, 'Cetak'),
                              icon: const Icon(Icons.print, size: 17),
                              label: const Text('Cetak', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                            ),
                          ),
                        ),
                      ],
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

  Widget _notaRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 96, child: Text(k, style: const TextStyle(fontSize: 12, color: JpColors.navyMuted))),
            const Text(': ', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
            Expanded(child: Text(v, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy))),
          ],
        ),
      );

  Widget _tableRow(String no, String desc, String price) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            SizedBox(width: 26, child: Text(no, style: const TextStyle(fontSize: 12, color: JpColors.navy))),
            Expanded(child: Text(desc, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: JpColors.navy))),
            const SizedBox(width: 8),
            Text(price, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy)),
          ],
        ),
      );
}

class _BarcodeVisualPainter extends CustomPainter {
  final String seed;
  _BarcodeVisualPainter(this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = JpColors.navy;
    final codes = seed.codeUnits;
    double x = 0;
    int idx = 0;
    while (x < size.width) {
      final v = codes[idx % codes.length];
      final barW = ((v + idx) % 3 + 1) * 1.4;
      final gapW = ((v + idx * 2) % 2 + 1) * 1.3;
      if (x + barW <= size.width) {
        canvas.drawRect(Rect.fromLTWH(x, 0, barW, size.height), p);
      }
      x += barW + gapW;
      idx++;
    }
  }

  @override
  bool shouldRepaint(covariant _BarcodeVisualPainter oldDelegate) => oldDelegate.seed != seed;
}
// AKHIR FILE service_nota_page.dart
