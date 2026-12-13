import 'package:flutter/material.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class HomeHeaderAdminPage extends StatefulWidget {
  final AppDataController ctrl;
  const HomeHeaderAdminPage({super.key, required this.ctrl});

  @override
  State<HomeHeaderAdminPage> createState() => _HomeHeaderAdminPageState();
}

class _HomeHeaderAdminPageState extends State<HomeHeaderAdminPage> {
  late bool _isActive;
  late String _imageUrl;
  late String _actionType; // 'none', 'internal', 'url'
  late int _spacerHeight;
  late final TextEditingController _titleC;
  late final TextEditingController _targetC;

  bool _uploading = false;
  bool _saving = false;
  String? _validationInfo;
  String? _errorMsg;

  static const _internalTargets = <Map<String, String>>[
    {'value': 'voucher', 'label': 'Voucher Saya'},
    {'value': 'store', 'label': 'Katalog Store & Tukar Poin'},
    {'value': 'checkin_misi', 'label': 'Check-in Harian & Misi'},
    {'value': 'affiliasi', 'label': 'Program Afiliasi (Komisi 10%)'},
    {'value': 'service', 'label': 'Riwayat & Cek Servis'},
    {'value': 'lokasi', 'label': 'Lokasi Cabang 2S'},
  ];

  @override
  void initState() {
    super.initState();
    final cfg = widget.ctrl.homeHeaderConfig;
    _isActive = cfg.isActive;
    _imageUrl = cfg.imageUrl;
    _actionType = {'none', 'internal', 'url'}.contains(cfg.actionType) ? cfg.actionType : 'none';
    _spacerHeight = cfg.spacerHeight.clamp(110, 190);
    _titleC = TextEditingController(text: cfg.title);
    _targetC = TextEditingController(
      text: cfg.actionTarget.isNotEmpty ? cfg.actionTarget : (_actionType == 'internal' ? 'voucher' : ''),
    );
  }

  @override
  void dispose() {
    _titleC.dispose();
    _targetC.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadBanner() async {
    setState(() {
      _uploading = true;
      _errorMsg = null;
      _validationInfo = null;
    });

    final res = await CloudinaryService.pickAndUploadHomeHeaderImage();
    if (!mounted) return;
    setState(() => _uploading = false);

    if (res == null) return;
    if (res.error != null) {
      setState(() => _errorMsg = res.error);
    } else if (res.url != null) {
      setState(() {
        _imageUrl = res.url!;
        _isActive = true;
        _validationInfo = res.info;
      });
    }
  }

  Future<void> _save() async {
    if (_isActive && _imageUrl.trim().isEmpty) {
      setState(() => _errorMsg = 'Upload foto background header terlebih dahulu sebelum mengaktifkan.');
      return;
    }
    if (_actionType == 'url' && !_targetC.text.trim().startsWith('http')) {
      setState(() => _errorMsg = 'Masukkan URL lengkap yang diawali https:// untuk link tujuan.');
      return;
    }

    setState(() {
      _saving = true;
      _errorMsg = null;
    });

    await widget.ctrl.updateHomeHeaderConfig(
      HomeHeaderConfig(
        isActive: _isActive,
        imageUrl: _imageUrl.trim(),
        title: _titleC.text.trim(),
        actionType: _actionType,
        actionTarget: _actionType == 'none' ? '' : _targetC.text.trim(),
        spacerHeight: _spacerHeight,
      ),
    );

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Background Promo Beranda berhasil diperbarui real-time!'),
        backgroundColor: Color(0xFF1E8E3E),
      ),
    );
    Navigator.pop(context);
  }

  Widget _buildLivePreview() {
    if (_imageUrl.isEmpty) {
      return Container(
        height: 150,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8EC),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: JpColors.inputBorder),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.panorama_outlined, size: 40, color: JpColors.navyMuted),
            SizedBox(height: 6),
            Text('Belum ada foto header promo diupload', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: JpColors.gold, width: 1.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.network(
                _imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFFFFF4DC),
                  child: const Center(child: Icon(Icons.broken_image, size: 36)),
                ),
              ),
            ),
            // Scrim lembut di bagian atas agar Head Profil selalu terbaca
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 92,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.92),
                      Colors.white.withValues(alpha: 0.68),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(radius: 18, backgroundColor: Colors.white, child: Icon(Icons.person, size: 20, color: JpColors.navy)),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Nama Member (Preview)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                            Text('150 Poin >', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: JpColors.navy)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: JpColors.gold)),
                        child: const Icon(Icons.qr_code_2, size: 22, color: JpColors.navy),
                      ),
                    ],
                  ),
                  SizedBox(height: _spacerHeight * 0.68),
                  if (_titleC.text.trim().isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(_titleC.text.trim(), style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF0DFC2)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.search, size: 16, color: JpColors.navyMuted),
                        SizedBox(width: 6),
                        Text('Cari menu, promo, layanan...', style: TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeInternal = _internalTargets.any((e) => e['value'] == _targetC.text.trim())
        ? _targetC.text.trim()
        : 'voucher';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: JpColors.creamLight,
        title: const Text('Header Promo Beranda (Ala DANA)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: JpColors.navy)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.blue.withValues(alpha: 0.08),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.aspect_ratio, color: Color(0xFF1E56A0), size: 20),
                      SizedBox(width: 8),
                      Text('Syarat Ketat Ukuran Foto (Anti Anomali)', style: TextStyle(fontWeight: FontWeight.bold, color: JpColors.navy)),
                    ],
                  ),
                  SizedBox(height: 6),
                  Text('• Wajib Landscape / Mendatar (lebar > tinggi). Foto tegak/portrait ditolak.', style: TextStyle(fontSize: 12)),
                  Text('• Rasio wajib 1.40 – 1.95 (ideal 3:2, 16:10, atau 16:9 • contoh 1200×750 / 1280×720 px).', style: TextStyle(fontSize: 12)),
                  Text('• Resolusi min 800×450 px, maks 1920×1280 px, ukuran file maks 500 KB.', style: TextStyle(fontSize: 12)),
                  Text('• Tips desain: taruh teks/gambar promo utama di bagian TENGAH agar jelas di antara Head Profil & Kolom Pencarian.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1E56A0))),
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
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Aktifkan Background Foto Promo di Beranda', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: JpColors.navy)),
                    subtitle: Text(_isActive ? 'Aktif — area promo tampil lebar antara Head Profil & Pencarian' : 'Nonaktif — tampilkan Beranda standar', style: const TextStyle(fontSize: 11.5)),
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
                  const SizedBox(height: 10),
                  const Text('Preview Tampilan Beranda:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: JpColors.navy)),
                  const SizedBox(height: 8),
                  _buildLivePreview(),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _uploading ? null : _pickAndUploadBanner,
                          icon: _uploading
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.upload_rounded, color: JpColors.orange),
                          label: Text(_uploading ? 'Memeriksa Dimensi...' : (_imageUrl.isEmpty ? 'Upload Foto Promo' : 'Ganti Foto Promo')),
                        ),
                      ),
                      if (_imageUrl.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Hapus Foto',
                          onPressed: () => setState(() {
                            _imageUrl = '';
                            _isActive = false;
                            _validationInfo = null;
                          }),
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text('Tinggi Jarak Promo (Profil ke Pencarian): $_spacerHeight px', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: JpColors.navy)),
                  Slider(
                    value: _spacerHeight.toDouble(),
                    min: 110,
                    max: 190,
                    divisions: 16,
                    label: '$_spacerHeight px',
                    onChanged: (v) => setState(() => _spacerHeight = v.round()),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _titleC,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Label Tombol Pojok Promo (Opsional)',
                      hintText: 'Contoh: Lihat Promo > (kosongkan jika tidak perlu)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Aksi Saat Area Promo Diklik User:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: JpColors.navy)),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'none', label: Text('Hanya Foto')),
                      ButtonSegment(value: 'internal', label: Text('Menu App')),
                      ButtonSegment(value: 'url', label: Text('Link Web/WA')),
                    ],
                    selected: {_actionType},
                    onSelectionChanged: (v) => setState(() {
                      _actionType = v.first;
                      if (_actionType == 'internal' && !_internalTargets.any((e) => e['value'] == _targetC.text.trim())) {
                        _targetC.text = 'voucher';
                      } else if (_actionType == 'url' && !_targetC.text.trim().startsWith('http')) {
                        _targetC.clear();
                      }
                    }),
                  ),
                  if (_actionType == 'internal') ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: safeInternal,
                      decoration: const InputDecoration(labelText: 'Tujuan Menu Aplikasi', border: OutlineInputBorder()),
                      items: _internalTargets.map((t) => DropdownMenuItem(value: t['value'], child: Text(t['label']!))).toList(),
                      onChanged: (v) => setState(() => _targetC.text = v ?? 'voucher'),
                    ),
                  ] else if (_actionType == 'url') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _targetC,
                      decoration: const InputDecoration(
                        labelText: 'Link Tujuan (https://...)',
                        hintText: 'Contoh: https://wa.me/628...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: JpColors.orange, foregroundColor: Colors.white),
              onPressed: _saving || _uploading ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.cloud_upload),
              label: Text(_saving ? 'Menyimpan...' : 'Simpan & Terapkan ke Beranda', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
