import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class ServiceNotaPage extends StatefulWidget {
  final AppDataController ctrl;
  final ServiceOrder order;

  const ServiceNotaPage({super.key, required this.ctrl, required this.order});

  @override
  State<ServiceNotaPage> createState() => _ServiceNotaPageState();
}

class _ServiceNotaPageState extends State<ServiceNotaPage> {
  final GlobalKey _notaKey = GlobalKey();
  bool _busyImage = false;

  Future<Uint8List?> _captureNotaPng() async {
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _notaKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final img = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _downloadNotaAsPng() async {
    setState(() => _busyImage = true);
    final bytes = await _captureNotaPng();
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _busyImage = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal membuat gambar nota.')));
      return;
    }
    try {
      await Gal.putImageBytes(bytes, name: 'Nota_2S_${widget.order.invoiceNo}');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nota berhasil disimpan sebagai Gambar PNG di Galeri!')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal simpan ke Galeri: $e')));
    } finally {
      if (mounted) setState(() => _busyImage = false);
    }
  }

  Future<void> _shareNotaAsPng() async {
    setState(() => _busyImage = true);
    final bytes = await _captureNotaPng();
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _busyImage = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal membuat gambar nota.')));
      return;
    }
    try {
      final f = File('${Directory.systemTemp.path}/Nota_${widget.order.invoiceNo}.png');
      await f.writeAsBytes(bytes);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(f.path)],
        text: 'Nota Service ${widget.order.invoiceNo} — ${widget.order.branchName}',
      ));
    } finally {
      if (mounted) setState(() => _busyImage = false);
    }
  }

  Future<void> _showThermalSizePickerAndPrint() async {
    final widthMm = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pilih Ukuran Kertas Thermal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Desain nota akan otomatis menyesuaikan lebar kertas printer thermal Anda:', style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted)),
            const SizedBox(height: 12),
            _paperChoiceTile(ctx, 55, 'Thermal 55 mm', 'Printer mini / pocket Bluetooth'),
            _paperChoiceTile(ctx, 58, 'Thermal 58 mm', 'Printer kasir standar 58mm'),
            _paperChoiceTile(ctx, 80, 'Thermal 80 mm', 'Printer kasir lebar 80mm'),
          ],
        ),
      ),
    );
    if (widthMm == null || !mounted) return;
    await _printThermalPdf(widthMm);
  }

  Widget _paperChoiceTile(BuildContext ctx, double mm, String title, String sub) => Card(
        child: ListTile(
          leading: const Icon(Icons.receipt_long, color: JpColors.orange),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(sub, style: const TextStyle(fontSize: 11.5)),
          trailing: const Icon(Icons.print),
          onTap: () => Navigator.pop(ctx, mm),
        ),
      );

  Future<void> _printThermalPdf(double widthMm) async {
    final s = widget.order;
    final ctrl = widget.ctrl;
    final isWide = widthMm >= 75;
    final baseFont = widthMm <= 55 ? 7.2 : (widthMm <= 60 ? 7.8 : 9.2);
    final titleFont = widthMm <= 55 ? 10.5 : (widthMm <= 60 ? 11.5 : 13.5);
    final marginMm = isWide ? 4.5 : 2.5;
    final qrSize = isWide ? 60.0 : 46.0;

    final format = PdfPageFormat(widthMm * PdfPageFormat.mm, double.infinity, marginAll: marginMm * PdfPageFormat.mm);
    final costText = (s.isCostConfirmed && s.totalCost > 0) ? ctrl.formatRupiah(s.totalCost) : 'Belum dikonfirmasi';
    final warranties = s.warrantyItems.isNotEmpty
        ? s.warrantyItems
        : (s.warrantyDays > 0 && s.status.toLowerCase() != 'dibatalkan'
            ? [WarrantyPartItem(componentName: s.replacedPart, durationDays: s.warrantyDays)]
            : <WarrantyPartItem>[]);

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: format,
        build: (_) => pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Center(child: pw.Text('2S SERVICE HP & KOMPUTER', style: pw.TextStyle(fontSize: titleFont, fontWeight: pw.FontWeight.bold))),
            pw.Center(child: pw.Text(s.branchName, style: pw.TextStyle(fontSize: baseFont, fontWeight: pw.FontWeight.bold))),
            pw.Center(child: pw.Text(s.branchAddress, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: baseFont - 0.8))),
            pw.Divider(thickness: 0.8),
            pw.Center(child: pw.Text('NOTA SERVICE', style: pw.TextStyle(fontSize: baseFont + 1.5, fontWeight: pw.FontWeight.bold))),
            pw.Center(child: pw.Text('No. ${s.invoiceNo}', style: pw.TextStyle(fontSize: baseFont, fontWeight: pw.FontWeight.bold))),
            pw.SizedBox(height: 4),
            _pdfKv('ID Srv', s.id, baseFont),
            _pdfKv('Member', s.customerName.isEmpty ? '-' : s.customerName, baseFont),
            if (s.customerPhone.isNotEmpty) _pdfKv('No. HP', s.customerPhone, baseFont),
            _pdfKv('Tgl', ctrl.formatDateTime(s.createdAt), baseFont),
            _pdfKv('Unit', s.fullDeviceName, baseFont),
            _pdfKv('Keluhan', s.complaint, baseFont),
            pw.Divider(thickness: 0.6, borderStyle: pw.BorderStyle.dashed),
            if (s.isCostConfirmed && (s.laborCost > 0 || s.customerPartsCost > 0)) ...[
              if (s.customerPartsCost > 0) _pdfKv('Sparepart', ctrl.formatRupiah(s.customerPartsCost), baseFont),
              if (s.laborCost > 0) _pdfKv('Jasa Servis', ctrl.formatRupiah(s.laborCost), baseFont),
              if (s.discount > 0) _pdfKv('Diskon', '-${ctrl.formatRupiah(s.discount)}', baseFont),
            ] else
              _pdfKv(s.replacedPart, costText, baseFont),
            pw.Divider(thickness: 0.6),
            _pdfKv('TOTAL', costText, baseFont + 0.8, bold: true),
            _pdfKv('Bayar', '${s.paymentStatus} (${s.paymentMethod})', baseFont),
            if (warranties.isNotEmpty) ...[
              pw.Divider(thickness: 0.6, borderStyle: pw.BorderStyle.dashed),
              ...warranties.map((w) => pw.Text('Garansi ${w.durationDays} Hr: ${w.componentName}', style: pw.TextStyle(fontSize: baseFont - 0.3, fontWeight: pw.FontWeight.bold))),
            ],
            pw.SizedBox(height: 6),
            pw.Center(child: pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: '2SNOTA|${s.invoiceNo}|${s.id}', width: qrSize, height: qrSize)),
            pw.SizedBox(height: 4),
            pw.Center(child: pw.Text('Terima Kasih - 2S SERVICE', style: pw.TextStyle(fontSize: baseFont, fontWeight: pw.FontWeight.bold))),
            pw.SizedBox(height: 8),
          ],
        ),
      ),
    );

    await Printing.layoutPdf(name: 'Nota_${s.invoiceNo}_${widthMm.toInt()}mm', onLayout: (_) async => doc.save());
  }

  pw.Widget _pdfKv(String k, String v, double size, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(width: 44, child: pw.Text(k, style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal))),
            pw.Text(': ', style: pw.TextStyle(fontSize: size)),
            pw.Expanded(child: pw.Text(v, style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal))),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.order;
    final ctrl = widget.ctrl;
    final isAdmin = ctrl.canUseAdmin;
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
                    // HANYA ADMIN YANG DAPAT IKON CETAK THERMAL DI APPBAR, PELANGGAN DAPAT TOMBOL BAGIKAN
                    if (isAdmin)
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          tooltip: 'Cetak Thermal (Admin)',
                          icon: const Icon(Icons.print_outlined, size: 18, color: JpColors.navy),
                          onPressed: _showThermalSizePickerAndPrint,
                        ),
                      )
                    else
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          tooltip: 'Bagikan Nota',
                          icon: const Icon(Icons.share_outlined, size: 18, color: JpColors.navy),
                          onPressed: _busyImage ? null : _shareNotaAsPng,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  children: [
                    // AREA NOTA YANG DIRENDER MENJADI GAMBAR PNG
                    RepaintBoundary(
                      key: _notaKey,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFEBD7B5), width: 1.5),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 14, offset: const Offset(0, 6))],
                        ),
                        child: Column(
                          children: [
                            const TwoSMemberLogo(scale: 0.78),
                            const SizedBox(height: 6),
                            const Text('2S SERVICE HANDPHONE & KOMPUTER', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                            Text(s.branchName, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: JpColors.orange)),
                            Text(s.branchAddress, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                            const Divider(height: 22),
                            const Text('NOTA SERVICE', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy, letterSpacing: 1)),
                            Text('No. ${s.invoiceNo}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: JpColors.navy)),
                            Text('ID Service: ${s.id}', style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                            const SizedBox(height: 12),
                            _notaRow('Nama Member', s.customerName.isEmpty ? '-' : s.customerName),
                            if (s.customerPhone.isNotEmpty) _notaRow('No. HP', s.customerPhone),
                            _notaRow('Tanggal', ctrl.formatDateTime(s.createdAt)),
                            _notaRow('Perangkat', s.fullDeviceName),
                            _notaRow('Kerusakan', s.complaint),
                            const SizedBox(height: 12),
                            Container(
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFCBD5E1))),
                              clipBehavior: Clip.antiAlias,
                              child: Column(children: [
                                Container(
                                  color: const Color(0xFFF1F5F9),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  child: const Row(children: [
                                    SizedBox(width: 26, child: Text('No', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: JpColors.navy))),
                                    Expanded(child: Text('Jenis Service / Rincian', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: JpColors.navy))),
                                    Text('Harga', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: JpColors.navy)),
                                  ]),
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
                                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                    const Text('Total Biaya', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                                    Text(costText, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: JpColors.navy)),
                                  ]),
                                ),
                                Container(
                                  color: const Color(0xFFF8FAFC),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                    const Text('Pembayaran', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: JpColors.navyMuted)),
                                    Text('${s.paymentStatus}${s.paymentMethod != "-" && s.paymentMethod.isNotEmpty ? " (${s.paymentMethod})" : ""}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: JpColors.navy)),
                                  ]),
                                ),
                              ]),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                const Icon(Icons.verified_user, color: Color(0xFF1E56A0), size: 22),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: warranties.isEmpty
                                      ? const Text('Tidak ada garansi untuk transaksi ini.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy))
                                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: warranties.map((w) => Text('Garansi : ${w.durationDays} Hari (${w.componentName})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy))).toList()),
                                ),
                              ]),
                            ),
                            const SizedBox(height: 14),
                            const Text('Terima Kasih', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: JpColors.navy)),
                            const Text('Telah Mempercayakan Service Anda di 2S SERVICE', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
                            const SizedBox(height: 14),
                            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              QrImageView(data: '2SNOTA|${s.invoiceNo}|${s.id}', version: QrVersions.auto, size: 74, backgroundColor: Colors.white),
                              const SizedBox(width: 14),
                              Expanded(child: Column(children: [
                                SizedBox(height: 38, width: double.infinity, child: CustomPaint(painter: _BarcodeVisualPainter(s.invoiceNo))),
                                const SizedBox(height: 4),
                                Text(s.invoiceNo, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: JpColors.navy)),
                              ])),
                            ]),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // TOMBOL UNDUH GAMBAR PNG (BERLAKU UNTUK SEMUA)
                    JpOrangeButton(
                      label: _busyImage ? 'Memproses Gambar...' : 'Unduh Nota (Gambar PNG)',
                      icon: Icons.download_rounded,
                      loading: _busyImage,
                      onTap: _busyImage ? null : _downloadNotaAsPng,
                    ),
                    const SizedBox(height: 10),

                    // KONDISI TOMBOL BAWAH:
                    // ADMIN: BISA BAGIKAN GAMBAR & CETAK THERMAL
                    // PELANGGAN: HANYA TOMBOL BAGIKAN GAMBAR NOTA
                    if (isAdmin)
                      Row(children: [
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.94), foregroundColor: JpColors.navy, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
                              onPressed: _busyImage ? null : _shareNotaAsPng,
                              icon: const Icon(Icons.share, size: 17),
                              label: const Text('Bagikan Gambar', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.94), foregroundColor: JpColors.navy, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
                              onPressed: _showThermalSizePickerAndPrint,
                              icon: const Icon(Icons.print, size: 17),
                              label: const Text('Cetak Thermal', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                            ),
                          ),
                        ),
                      ])
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white.withValues(alpha: 0.94),
                            foregroundColor: JpColors.navy,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                          ),
                          onPressed: _busyImage ? null : _shareNotaAsPng,
                          icon: const Icon(Icons.share, size: 17),
                          label: const Text('Bagikan Gambar Nota', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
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

  Widget _notaRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 96, child: Text(k, style: const TextStyle(fontSize: 12, color: JpColors.navyMuted))),
          const Text(': ', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy))),
        ]),
      );

  Widget _tableRow(String no, String desc, String price) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(children: [
          SizedBox(width: 26, child: Text(no, style: const TextStyle(fontSize: 12, color: JpColors.navy))),
          Expanded(child: Text(desc, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: JpColors.navy))),
          const SizedBox(width: 8),
          Text(price, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy)),
        ]),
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
      if (x + barW <= size.width) canvas.drawRect(Rect.fromLTWH(x, 0, barW, size.height), p);
      x += barW + gapW;
      idx++;
    }
  }

  @override
  bool shouldRepaint(covariant _BarcodeVisualPainter oldDelegate) => oldDelegate.seed != seed;
}
