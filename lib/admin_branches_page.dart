import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'app_config.dart';
import 'branch_detail_page.dart';
import 'branch_map_page.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class AdminBranchesPage extends StatefulWidget {
  final AppDataController ctrl;
  const AdminBranchesPage({super.key, required this.ctrl});

  @override
  State<AdminBranchesPage> createState() => _AdminBranchesPageState();
}

class _AdminBranchesPageState extends State<AdminBranchesPage> {
  Future<void> _showBranchEditor({BranchItem? existing}) async {
    final nameC = TextEditingController(text: existing?.name ?? '');
    final cityC = TextEditingController(text: existing?.city ?? 'Banjarmasin');
    final addrC = TextEditingController(text: existing?.address ?? '');
    final phoneC = TextEditingController(text: existing?.phone ?? AppConfig.businessWaNumber);
    final hoursC = TextEditingController(text: existing?.hours ?? '08.00 - 22.00 WITA');
    final areaC = TextEditingController(text: existing?.storeArea ?? '50 m²');
    final mapsUrlC = TextEditingController(text: existing?.mapsUrl ?? '');
    final latC = TextEditingController(text: (existing?.latitude ?? -3.324200).toString());
    final lngC = TextEditingController(text: (existing?.longitude ?? 114.588900).toString());
    final descC = TextEditingController(text: existing?.description ?? '');
    final orderC = TextEditingController(text: (existing?.sortOrder ?? (widget.ctrl.branches.length + 1)).toString());

    String photoUrl = existing?.photoUrl ?? '';
    bool isMainBranch = existing?.isMainBranch ?? false;
    bool isActive = existing?.isActive ?? true;
    bool uploadingPhoto = false;
    bool saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Tambah Cabang Baru' : 'Edit Cabang'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // PREVIEW & UPLOAD FOTO TOKO
                Center(
                  child: Column(
                    children: [
                      Container(
                        height: 120,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFF162238),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: JpColors.gold),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: photoUrl.isNotEmpty
                            ? Image.network(
                                photoUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.storefront, color: Colors.white70, size: 40)),
                              )
                            : const Center(child: Icon(Icons.storefront, color: Colors.white70, size: 40)),
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed: uploadingPhoto
                            ? null
                            : () async {
                                setDlg(() => uploadingPhoto = true);
                                final res = await CloudinaryService.pickAndUpload(ctx, folder: '2s_member/branches');
                                if (ctx.mounted) {
                                  setDlg(() {
                                    uploadingPhoto = false;
                                    if (res?.url != null) photoUrl = res!.url!;
                                  });
                                }
                              },
                        icon: uploadingPhoto
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.camera_alt, size: 16),
                        label: Text(photoUrl.isEmpty ? 'Upload Foto Toko' : 'Ganti Foto Toko', style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Nama Cabang (misal: Saka Permai)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(controller: cityC, decoration: const InputDecoration(labelText: 'Kota / Wilayah', border: OutlineInputBorder())),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(controller: areaC, decoration: const InputDecoration(labelText: 'Luas Toko', border: OutlineInputBorder())),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: addrC, maxLines: 2, decoration: const InputDecoration(labelText: 'Alamat Lengkap', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: phoneC, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'No. WhatsApp Cabang (628...)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: hoursC, decoration: const InputDecoration(labelText: 'Jam Operasional (misal: 08.00 - 22.00 WITA)', border: OutlineInputBorder())),
                const SizedBox(height: 8),

                // INPUT LINK RESMI GOOGLE MAPS
                TextField(
                  controller: mapsUrlC,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Link Resmi Google Maps Cabang',
                    hintText: 'https://maps.app.goo.gl/...',
                    helperText: 'Tempel link share dari Google Maps toko terdaftar',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.link, color: Colors.green),
                  ),
                ),
                const SizedBox(height: 8),

                Row(
                  children: [
                    Expanded(child: TextField(controller: latC, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Latitude', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: lngC, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Longitude', border: OutlineInputBorder()))),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final curLat = double.tryParse(latC.text.trim()) ?? -3.324200;
                      final curLng = double.tryParse(lngC.text.trim()) ?? 114.588900;
                      final picked = await Navigator.push<LatLng>(
                        ctx,
                        MaterialPageRoute(builder: (_) => BranchLocationPickerPage(initialPoint: LatLng(curLat, curLng))),
                      );
                      if (picked != null && ctx.mounted) {
                        setDlg(() {
                          latC.text = picked.latitude.toStringAsFixed(6);
                          lngC.text = picked.longitude.toStringAsFixed(6);
                        });
                      }
                    },
                    icon: const Icon(Icons.map_outlined, color: JpColors.orange),
                    label: const Text('Pilih Titik di Peta OpenStreetMap'),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(controller: descC, maxLines: 2, decoration: const InputDecoration(labelText: 'Tentang Cabang (Deskripsi)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: orderC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Urutan Tampil', border: OutlineInputBorder())),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Jadikan Cabang Utama (★ Utama)'), value: isMainBranch, onChanged: (v) => setDlg(() => isMainBranch = v)),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Tampilkan ke Pelanggan'), value: isActive, onChanged: (v) => setDlg(() => isActive = v)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: JpColors.orange),
              onPressed: saving
                  ? null
                  : () async {
                      final lat = double.tryParse(latC.text.trim());
                      final lng = double.tryParse(lngC.text.trim());
                      if (nameC.text.trim().isEmpty || addrC.text.trim().isEmpty || lat == null || lng == null) {
                        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Nama, alamat, dan koordinat peta wajib valid.')));
                        return;
                      }
                      setDlg(() => saving = true);
                      await widget.ctrl.addOrUpdateBranch(
                        id: existing?.id,
                        name: nameC.text,
                        city: cityC.text,
                        storeArea: areaC.text,
                        address: addrC.text,
                        phone: phoneC.text,
                        hours: hoursC.text,
                        mapsUrl: mapsUrlC.text,
                        latitude: lat,
                        longitude: lng,
                        photoUrl: photoUrl,
                        isMainBranch: isMainBranch,
                        description: descC.text,
                        isActive: isActive,
                        sortOrder: int.tryParse(orderC.text.trim()) ?? 1,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Data cabang berhasil disimpan ke Firestore!')));
                    },
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BranchItem b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Cabang?'),
        content: Text('Yakin hapus "${b.name}" dari daftar lokasi cabang?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) {
      await widget.ctrl.deleteBranch(b.id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cabang berhasil dihapus.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final list = widget.ctrl.branches;
        return Scaffold(
          backgroundColor: JpColors.creamBg,
          appBar: AppBar(
            backgroundColor: JpColors.creamLight,
            title: const Text('Kelola Lokasi Cabang', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: JpColors.navy)),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: JpColors.orange,
            foregroundColor: Colors.white,
            onPressed: () => _showBranchEditor(),
            icon: const Icon(Icons.add_location_alt),
            label: const Text('Tambah Cabang'),
          ),
          body: list.isEmpty
              ? const Center(child: Text('Belum ada cabang. Tekan Tambah Cabang untuk mulai.'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final b = list[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    width: 52,
                                    height: 52,
                                    color: const Color(0xFF162238),
                                    child: b.photoUrl.isNotEmpty
                                        ? Image.network(
                                            b.photoUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => const Icon(Icons.storefront, color: JpColors.gold),
                                          )
                                        : const Icon(Icons.storefront, color: JpColors.gold),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              b.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy),
                                            ),
                                          ),
                                          if (b.isMainBranch)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                              decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(8)),
                                              child: const Text('★ Utama', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                                            ),
                                        ],
                                      ),
                                      Text('${b.city} • Luas: ${b.storeArea}', style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted, fontWeight: FontWeight.w600)),
                                      Text(b.isActive ? "Status: Aktif" : "Status: Disembunyikan", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: b.isActive ? Colors.green[700] : Colors.red)),
                                    ],
                                  ),
                                ),
                                IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showBranchEditor(existing: b)),
                                IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => _confirmDelete(b)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(b.address, style: const TextStyle(fontSize: 12, color: JpColors.navy)),
                            Text('Jam: ${b.hours} • WA: ${b.phone}', style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
                            if (b.mapsUrl.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(Icons.check_circle, color: Colors.green, size: 13),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text('Google Maps Resmi: ${b.mapsUrl}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.w600)),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BranchDetailPage(branch: b, ctrl: widget.ctrl))),
                                    icon: const Icon(Icons.visibility, size: 16),
                                    label: const Text('Lihat Detail', style: TextStyle(fontSize: 12)),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(backgroundColor: JpColors.orange),
                                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BranchNavigationPage(branch: b, ctrl: widget.ctrl))),
                                    icon: const Icon(Icons.directions, size: 16),
                                    label: const Text('Rute Peta', style: TextStyle(fontSize: 12)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
