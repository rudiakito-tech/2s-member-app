import 'package:flutter/material.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class SplashAdminPage extends StatefulWidget {
  final AppDataController ctrl;
  const SplashAdminPage({super.key, required this.ctrl});

  @override
  State<SplashAdminPage> createState() => _SplashAdminPageState();
}

class _SplashAdminPageState extends State<SplashAdminPage> {
  late String _type; // 'default', 'image', 'video'
  late String _mediaUrl;
  late int _durationSec;
  late final TextEditingController _titleC;

  bool _uploading = false;
  bool _saving = false;
  String? _validationInfo;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    final cfg = widget.ctrl.splashConfig;
    _type = cfg.type;
    _mediaUrl = cfg.mediaUrl;
    _durationSec = cfg.durationSeconds.clamp(2, 6);
    _titleC = TextEditingController(text: cfg.title);
  }

  @override
  void dispose() {
    _titleC.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload({required bool isVideo}) async {
    setState(() {
      _uploading = true;
      _errorMsg = null;
      _validationInfo = null;
    });
    final res = isVideo
        ? await CloudinaryService.pickAndUploadSplashVideo()
        : await CloudinaryService.pickAndUploadSplashImage();

    if (!mounted) return;
    setState(() => _uploading = false);
    if (res == null) return;

    if (res.error != null) {
      setState(() => _errorMsg = res.error);
    } else if (res.url != null) {
      setState(() {
        _type = isVideo ? 'video' : 'image';
        _mediaUrl = res.url!;
        _validationInfo = res.info;
      });
    }
  }

  Future<void> _saveToFirestore() async {
    if ((_type == 'image' || _type == 'video') && _mediaUrl.isEmpty) {
      setState(() => _errorMsg = 'Upload ${_type == "image" ? "foto" : "video"} terlebih dahulu.');
      return;
    }
    setState(() {
      _saving = true;
      _errorMsg = null;
    });
    await widget.ctrl.updateSplashConfig(
      SplashConfig(
        type: _type,
        mediaUrl: _type == 'default' ? '' : _mediaUrl,
        title: _titleC.text.trim(),
        durationSeconds: _durationSec,
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Splash Screen berhasil diupdate real-time ke semua user!')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: JpColors.creamLight,
        title: const Text('Kelola Splash Screen', style: TextStyle(fontWeight: FontWeight.w800, color: JpColors.navy)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // KOTAK SYARAT KETAT
          Card(
            color: Colors.blue.withValues(alpha: 0.08),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.rule, color: Color(0xFF1E56A0), size: 20),
                    SizedBox(width: 8),
                    Text('Syarat Ketat Media Splash (Agar Ringan)', style: TextStyle(fontWeight: FontWeight.bold, color: JpColors.navy)),
                  ]),
                  SizedBox(height: 6),
                  Text('• Foto: Portrait (9:16), min 540x960 px, maks 1080x1920 px, maks 400 KB.', style: TextStyle(fontSize: 12)),
                  Text('• Video: Portrait MP4, maks 1080p, durasi maks 6 detik, ukuran maks 3 MB.', style: TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          if (_errorMsg != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.red)),
              child: Text(_errorMsg!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12.5)),
            ),

          if (_validationInfo != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Text('✅ $_validationInfo', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12.5)),
            ),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Pilih Tipe Splash Screen:', style: TextStyle(fontWeight: FontWeight.bold, color: JpColors.navy)),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'default', label: Text('Default 2S')),
                      ButtonSegment(value: 'image', label: Text('Foto')),
                      ButtonSegment(value: 'video', label: Text('Video')),
                    ],
                    selected: {_type},
                    onSelectionChanged: (v) => setState(() => _type = v.first),
                  ),
                  const SizedBox(height: 14),
                  if (_type == 'image') ...[
                    if (_mediaUrl.isNotEmpty)
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(_mediaUrl, height: 220, width: 125, fit: BoxFit.cover),
                        ),
                      ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _uploading ? null : () => _pickAndUpload(isVideo: false),
                        icon: _uploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.photo),
                        label: Text(_uploading ? 'Memeriksa & Upload...' : 'Pilih Foto Portrait (Maks 400 KB)'),
                      ),
                    ),
                  ] else if (_type == 'video') ...[
                    if (_mediaUrl.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                        child: const Row(children: [
                          Icon(Icons.videocam, color: Colors.green),
                          SizedBox(width: 8),
                          Expanded(child: Text('Video Splash siap digunakan & teroptimasi!', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12))),
                        ]),
                      ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _uploading ? null : () => _pickAndUpload(isVideo: true),
                        icon: _uploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.video_library),
                        label: Text(_uploading ? 'Memeriksa & Upload...' : 'Pilih Video MP4 (Maks 6s / 3 MB)'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextField(
                    controller: _titleC,
                    decoration: const InputDecoration(
                      labelText: 'Teks Promo Bawah (Opsional)',
                      hintText: 'Contoh: Promo Diskon LCD 20% Bulan Ini!',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('Durasi Tampil: $_durationSec Detik', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  Slider(
                    value: _durationSec.toDouble(),
                    min: 2,
                    max: 6,
                    divisions: 4,
                    label: '$_durationSec detik',
                    onChanged: (v) => setState(() => _durationSec = v.round()),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: JpColors.orange, foregroundColor: Colors.white),
              onPressed: _saving || _uploading ? null : _saveToFirestore,
              icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.cloud_upload),
              label: Text(_saving ? 'Menyimpan...' : 'Terapkan Splash Screen Sekarang', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}
// AKHIR FILE splash_admin_page.dart
