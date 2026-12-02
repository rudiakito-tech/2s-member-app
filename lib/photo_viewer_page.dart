import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_config.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class PhotoViewerPage extends StatefulWidget {
  final String title;
  final String imageUrl;
  final ServiceOrder order;

  const PhotoViewerPage({
    super.key,
    required this.title,
    required this.imageUrl,
    required this.order,
  });

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  final TransformationController _txCtrl = TransformationController();
  double _currentScale = 1.0;
  bool _downloading = false;
  bool _sharing = false;

  @override
  void dispose() {
    _txCtrl.dispose();
    super.dispose();
  }

  void _setZoom(double scale) {
    final clamped = scale.clamp(1.0, 5.0);
    setState(() {
      _currentScale = clamped;
      _txCtrl.value = Matrix4.diagonal3Values(clamped, clamped, 1.0);
    });
  }

  Future<Uint8List?> _fetchImageBytes() async {
    try {
      final resp = await http.get(Uri.parse(widget.imageUrl));
      if (resp.statusCode >= 200 && resp.statusCode < 300) return resp.bodyBytes;
    } catch (_) {}
    return null;
  }

  Future<void> _downloadToGallery() async {
    setState(() => _downloading = true);
    final bytes = await _fetchImageBytes();
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _downloading = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal mengunduh foto. Periksa koneksi internet.')));
      return;
    }
    try {
      await Gal.putImageBytes(bytes, name: '2S_${widget.title}_${widget.order.invoiceNo}');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto berhasil disimpan ke Galeri HP!')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal simpan ke Galeri: $e')));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _askAdminAboutPhoto() async {
    final qC = TextEditingController();
    final quickQuestions = [
      'Apakah goresan/kondisi pada foto ini sudah ada sebelum servis?',
      'Mohon penjelasan lebih detail mengenai bagian pada foto ini.',
      'Apakah bagian ini termasuk dalam garansi servis?',
    ];

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tanya Admin (${widget.title})'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pilih pertanyaan cepat atau tulis sendiri:', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
              const SizedBox(height: 8),
              ...quickQuestions.map((q) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      onTap: () => qC.text = q,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(8), border: Border.all(color: JpColors.inputBorder)),
                        child: Text(q, style: const TextStyle(fontSize: 12, color: JpColors.navy)),
                      ),
                    ),
                  )),
              const SizedBox(height: 6),
              TextField(
                controller: qC,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Pertanyaan / Bantuan Anda', hintText: 'Tulis pertanyaan terkait foto ini...', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, {'mode': 'file', 'q': qC.text.trim()}),
            child: const Text('Kirim File Gambar'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1B9E4B)),
            onPressed: () => Navigator.pop(ctx, {'mode': 'wa', 'q': qC.text.trim()}),
            icon: const Icon(Icons.chat, size: 17),
            label: const Text('Kirim ke WA Admin'),
          ),
        ],
      ),
    );

    if (result == null || !mounted) return;
    final question = (result['q'] as String).isEmpty ? 'Mohon informasi terkait foto kondisi perangkat ini.' : result['q'] as String;
    final s = widget.order;
    final msg = '*Bantuan Foto ${widget.title} — 2S Service*\n'
        'No. Service: ${s.id}\n'
        'No. Nota   : ${s.invoiceNo}\n'
        'Perangkat  : ${s.fullDeviceName}\n'
        'Link Foto  : ${widget.imageUrl}\n\n'
        'Pertanyaan:\n$question';

    if (result['mode'] == 'wa') {
      await launchUrl(Uri.parse('https://wa.me/${AppConfig.businessWaNumber}?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
    } else {
      setState(() => _sharing = true);
      final bytes = await _fetchImageBytes();
      if (!mounted) return;
      if (bytes != null) {
        final f = File('${Directory.systemTemp.path}/2s_foto_${s.invoiceNo}.jpg');
        await f.writeAsBytes(bytes);
        await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: msg));
      } else {
        await SharePlus.instance.share(ShareParams(text: msg));
      }
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${widget.title} • ${widget.order.invoiceNo}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Download ke Galeri',
            onPressed: _downloading ? null : _downloadToGallery,
            icon: _downloading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.download_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              transformationController: _txCtrl,
              minScale: 0.8,
              maxScale: 5.0,
              onInteractionEnd: (_) {
                setState(() => _currentScale = _txCtrl.value.getMaxScaleOnAxis());
              },
              child: Center(
                child: Image.network(
                  widget.imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (_, child, p) => p == null ? child : const Center(child: CircularProgressIndicator(color: JpColors.gold)),
                  errorBuilder: (_, __, ___) => const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.broken_image, color: Colors.white54, size: 54),
                      SizedBox(height: 8),
                      Text('Foto tidak dapat dimuat (periksa internet)', style: TextStyle(color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // KONTROL ZOOM + DOWNLOAD + TANYA ADMIN DI BAWAH
          Positioned(
            left: 16,
            right: 16,
            bottom: 22,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white24)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Zoom Out',
                        onPressed: () => _setZoom(_currentScale - 0.6),
                        icon: const Icon(Icons.zoom_out, color: Colors.white),
                      ),
                      Text('${(_currentScale * 100).round()}%', style: const TextStyle(color: JpColors.gold, fontWeight: FontWeight.bold, fontSize: 12.5)),
                      IconButton(
                        tooltip: 'Zoom In',
                        onPressed: () => _setZoom(_currentScale + 0.6),
                        icon: const Icon(Icons.zoom_in, color: Colors.white),
                      ),
                      TextButton(
                        onPressed: () => _setZoom(1.0),
                        child: const Text('Reset', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.black.withValues(alpha: 0.7),
                            side: const BorderSide(color: Colors.white38),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          ),
                          onPressed: _downloading ? null : _downloadToGallery,
                          icon: const Icon(Icons.download, size: 18),
                          label: Text(_downloading ? 'Menyimpan...' : 'Download', style: const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 46,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: JpColors.orange,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          ),
                          onPressed: _sharing ? null : _askAdminAboutPhoto,
                          icon: _sharing
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.support_agent, size: 19),
                          label: const Text('Tanya / Bantuan Foto ke WA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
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
    );
  }
}
// AKHIR FILE photo_viewer_page.dart
