import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'branch_map_page.dart';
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
    final addrC = TextEditingController(text: existing?.address ?? '');
    final phoneC = TextEditingController(text: existing?.phone ?? '62895414593299');
    final hoursC = TextEditingController(text: existing?.hours ?? '09:00 - 21:00 • Buka Setiap Hari');
    final latC = TextEditingController(text: (existing?.latitude ?? -5.147665).toString());
    final lngC = TextEditingController(text: (existing?.longitude ?? 119.432732).toString());
    final orderC = TextEditingController(text: (existing?.sortOrder ?? (widget.ctrl.branches.length + 1)).toString());
    bool isActive = existing?.isActive ?? true;
    bool saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Tambah Cabang Baru' : 'Edit Cabang'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Nama Cabang', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: addrC, maxLines: 2, decoration: const InputDecoration(labelText: 'Alamat Lengkap', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: phoneC, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'No. WhatsApp Cabang (628...)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: hoursC, decoration: const InputDecoration(labelText: 'Jam Operasional', border: OutlineInputBorder())),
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
                      final curLat = double.tryParse(latC.text.trim()) ?? -5.147665;
                      final curLng = double.tryParse(lngC.text.trim()) ?? 119.432732;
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
                TextField(controller: orderC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Urutan Tampil', border: OutlineInputBorder())),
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
                        address: addrC.text,
                        phone: phoneC.text,
                        hours: hoursC.text,
                        latitude: lat,
                        longitude: lng,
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
                                CircleAvatar(
                                  backgroundColor: JpColors.orange.withValues(alpha: 0.14),
                                  child: const Icon(Icons.store_mall_directory, color: JpColors.orange),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(b.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
                                    Text('Urutan #${b.sortOrder} • ${b.isActive ? "Aktif" : "Disembunyikan"}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: b.isActive ? Colors.green[700] : Colors.red)),
                                  ]),
                                ),
                                IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showBranchEditor(existing: b)),
                                IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => _confirmDelete(b)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(b.address, style: const TextStyle(fontSize: 12.5, color: JpColors.navy)),
                            Text('WA: ${b.phone} • ${b.hours}', style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
                            Text('Koordinat: ${b.latitude.toStringAsFixed(5)}, ${b.longitude.toStringAsFixed(5)}', style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BranchNavigationPage(branch: b, ctrl: widget.ctrl))),
                                icon: const Icon(Icons.directions, size: 17, color: JpColors.orange),
                                label: const Text('Buka Peta OpenStreetMap & Rute'),
                              ),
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
