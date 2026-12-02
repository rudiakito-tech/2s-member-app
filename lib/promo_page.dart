import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_config.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';

class HomePromoCarousel extends StatefulWidget {
  final AppDataController ctrl;
  final Color primaryColor;
  final Color textDark;
  final Color textMuted;

  const HomePromoCarousel({
    super.key,
    required this.ctrl,
    this.primaryColor = const Color(0xFF3D9680),
    this.textDark = const Color(0xFF1A2138),
    this.textMuted = const Color(0xFF8C96A8),
  });

  @override
  State<HomePromoCarousel> createState() => _HomePromoCarouselState();
}

class _HomePromoCarouselState extends State<HomePromoCarousel> {
  final PageController _pageCtrl = PageController(viewportFraction: 0.92);
  int _pageIndex = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activePromos = widget.ctrl.promos.where((p) => p.isActive).toList();
    final isAdmin = widget.ctrl.isAdminMode && widget.ctrl.canUseAdmin;

    if (activePromos.isEmpty && !isAdmin) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Promo & Info Terbaru', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: widget.textDark)),
            Row(
              children: [
                if (isAdmin)
                  TextButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromoListPage(ctrl: widget.ctrl, primaryColor: widget.primaryColor))),
                    icon: Icon(Icons.edit_note, size: 18, color: widget.primaryColor),
                    label: Text('Kelola', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: widget.primaryColor)),
                  ),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromoListPage(ctrl: widget.ctrl, primaryColor: widget.primaryColor))),
                  child: Text('Semua >', style: TextStyle(fontSize: 12.5, color: widget.textMuted, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (activePromos.isEmpty)
          GestureDetector(
            onTap: () => showPromoEditorDialog(context, widget.ctrl),
            child: Container(
              height: 92,
              width: double.infinity,
              decoration: BoxDecoration(color: widget.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(18), border: Border.all(color: widget.primaryColor)),
              child: Center(child: Text('+ Tambah Banner Promo Pertama', style: TextStyle(color: widget.primaryColor, fontWeight: FontWeight.bold))),
            ),
          )
        else ...[
          SizedBox(
            height: 136,
            child: PageView.builder(
              controller: _pageCtrl,
              padEnds: false,
              itemCount: activePromos.length,
              onPageChanged: (i) => setState(() => _pageIndex = i),
              itemBuilder: (_, i) {
                final p = activePromos[i];
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromoDetailPage(ctrl: widget.ctrl, promo: p, primaryColor: widget.primaryColor))),
                    child: Container(
                      decoration: BoxDecoration(
                        color: widget.primaryColor,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [BoxShadow(color: widget.primaryColor.withValues(alpha: 0.22), blurRadius: 10, offset: const Offset(0, 4))],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (p.imageUrl.isNotEmpty)
                            Image.network(p.imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: p.imageUrl.isNotEmpty
                                    ? [Colors.black.withValues(alpha: 0.72), Colors.black.withValues(alpha: 0.25)]
                                    : [widget.primaryColor, widget.primaryColor.withValues(alpha: 0.82)],
                                begin: Alignment.bottomLeft,
                                end: Alignment.topRight,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(15),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(8)),
                                      child: Text(p.tag, style: const TextStyle(color: Colors.black87, fontSize: 10, fontWeight: FontWeight.w900)),
                                    ),
                                    if (p.validUntil.isNotEmpty)
                                      Text('s/d ${p.validUntil}', style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                                const Spacer(),
                                Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Expanded(child: Text(p.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12))),
                                    const SizedBox(width: 6),
                                    const Text('Detail >', style: TextStyle(color: Colors.amber, fontSize: 11.5, fontWeight: FontWeight.w800)),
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
              },
            ),
          ),
          if (activePromos.length > 1) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(activePromos.length, (i) {
                final sel = i == _pageIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: sel ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: sel ? widget.primaryColor : Colors.grey.shade300, borderRadius: BorderRadius.circular(4)),
                );
              }),
            ),
          ],
        ],
      ],
    );
  }
}

// ============================================================================
// HALAMAN DAFTAR SEMUA PROMO (+ KELOLA PROMO KHUSUS ADMIN)
// ============================================================================
class PromoListPage extends StatelessWidget {
  final AppDataController ctrl;
  final Color primaryColor;

  const PromoListPage({super.key, required this.ctrl, this.primaryColor = const Color(0xFF3D9680)});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final isAdmin = ctrl.isAdminMode && ctrl.canUseAdmin;
        final list = isAdmin ? ctrl.promos : ctrl.promos.where((p) => p.isActive).toList();

        return Scaffold(
          backgroundColor: const Color(0xFFF7F9FC),
          appBar: AppBar(
            backgroundColor: Colors.white,
            title: const Text('Promo & Event 2S', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          ),
          floatingActionButton: isAdmin
              ? FloatingActionButton.extended(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  onPressed: () => showPromoEditorDialog(context, ctrl),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Promo'),
                )
              : null,
          body: list.isEmpty
              ? const Center(child: Text('Belum ada promo aktif saat ini.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final p = list[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromoDetailPage(ctrl: ctrl, promo: p, primaryColor: primaryColor))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (p.imageUrl.isNotEmpty)
                              Image.network(p.imageUrl, height: 140, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Chip(backgroundColor: primaryColor.withValues(alpha: 0.12), label: Text(p.tag, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor))),
                                      if (p.validUntil.isNotEmpty) Text('Berlaku s/d ${p.validUntil}', style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(p.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 3),
                                  Text(p.subtitle, style: const TextStyle(fontSize: 13, color: Colors.black54)),
                                  if (isAdmin) ...[
                                    const Divider(height: 18),
                                    Row(
                                      children: [
                                        Switch(
                                          activeColor: primaryColor,
                                          value: p.isActive,
                                          onChanged: (_) => ctrl.togglePromoActive(p),
                                        ),
                                        Text(p.isActive ? 'Aktif' : 'Nonaktif', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                        const Spacer(),
                                        IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => showPromoEditorDialog(context, ctrl, existing: p)),
                                        IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => ctrl.deletePromo(p.id)),
                                      ],
                                    ),
                                  ],
                                ],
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

// ============================================================================
// HALAMAN DETAIL PROMO
// ============================================================================
class PromoDetailPage extends StatelessWidget {
  final AppDataController ctrl;
  final PromoBannerItem promo;
  final Color primaryColor;

  const PromoDetailPage({super.key, required this.ctrl, required this.promo, this.primaryColor = const Color(0xFF3D9680)});

  Future<void> _askPromoWa() async {
    final text = 'Halo Admin 2S Service HP, saya tertarik dengan promo:\n*${promo.title}*\nApakah promo ini masih berlaku?';
    await launchUrl(Uri.parse('https://wa.me/${AppConfig.businessWaNumber}?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ctrl.isAdminMode && ctrl.canUseAdmin;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Detail Promo', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: 'Edit Promo',
              icon: const Icon(Icons.edit),
              onPressed: () => showPromoEditorDialog(context, ctrl, existing: promo),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            height: 185,
            decoration: BoxDecoration(color: primaryColor, borderRadius: BorderRadius.circular(20)),
            clipBehavior: Clip.antiAlias,
            child: promo.imageUrl.isNotEmpty
                ? Image.network(promo.imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.local_offer, color: Colors.white, size: 54)))
                : Center(child: Icon(Icons.local_offer_rounded, color: Colors.white.withValues(alpha: 0.9), size: 64)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(10)),
                child: Text(promo.tag, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 10),
              if (promo.validUntil.isNotEmpty)
                Text('Berlaku s/d ${promo.validUntil}', style: TextStyle(fontSize: 12.5, color: primaryColor, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          Text(promo.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Color(0xFF1A2138))),
          const SizedBox(height: 4),
          Text(promo.subtitle, style: const TextStyle(fontSize: 14, color: Colors.black54, fontWeight: FontWeight.w600)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFEDF1F7))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Deskripsi Promo', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 6),
                Text(promo.description.isEmpty ? promo.subtitle : promo.description, style: const TextStyle(fontSize: 13.5, height: 1.5, color: Colors.black87)),
                if (promo.terms.isNotEmpty) ...[
                  const Divider(height: 22),
                  const Text('Syarat & Ketentuan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 6),
                  Text(promo.terms, style: const TextStyle(fontSize: 13, height: 1.5, color: Colors.black54)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: _askPromoWa,
              icon: const Icon(Icons.chat),
              label: const Text('Tanya / Klaim Promo via WhatsApp', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// DIALOG ADMIN: TAMBAH / EDIT PROMO KE FIRESTORE
// ============================================================================
void showPromoEditorDialog(BuildContext context, AppDataController ctrl, {PromoBannerItem? existing}) {
  final titleC = TextEditingController(text: existing?.title ?? '');
  final subC = TextEditingController(text: existing?.subtitle ?? '');
  final descC = TextEditingController(text: existing?.description ?? '');
  final termsC = TextEditingController(text: existing?.terms ?? '');
  final validC = TextEditingController(text: existing?.validUntil ?? '31 Des 2026');
  String tag = existing?.tag ?? 'PROMO';
  String imageUrl = existing?.imageUrl ?? '';
  bool isActive = existing?.isActive ?? true;
  bool uploading = false;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: Text(existing == null ? 'Tambah Banner Promo' : 'Edit Banner Promo'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleC, decoration: const InputDecoration(labelText: 'Judul Promo', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: subC, decoration: const InputDecoration(labelText: 'Subjudul Singkat (tampil di banner)', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: {'PROMO', 'EVENT', 'DISKON', 'INFO'}.contains(tag) ? tag : 'PROMO',
                decoration: const InputDecoration(labelText: 'Label / Tag', border: OutlineInputBorder()),
                items: ['PROMO', 'EVENT', 'DISKON', 'INFO'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (v) => setDlg(() => tag = v ?? 'PROMO'),
              ),
              const SizedBox(height: 8),
              TextField(controller: validC, decoration: const InputDecoration(labelText: 'Berlaku s/d (misal: 31 Des 2026)', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: descC, maxLines: 3, decoration: const InputDecoration(labelText: 'Deskripsi Lengkap Promo', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: termsC, maxLines: 2, decoration: const InputDecoration(labelText: 'Syarat & Ketentuan (opsional)', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              if (imageUrl.isNotEmpty)
                ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(imageUrl, height: 90, width: double.infinity, fit: BoxFit.cover)),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () async {
                        setDlg(() => uploading = true);
                        final res = await CloudinaryService.pickAndUpload(ctx, folder: '2s_member/promos');
                        if (ctx.mounted) {
                          setDlg(() {
                            uploading = false;
                            if (res?.url != null) imageUrl = res!.url!;
                          });
                        }
                      },
                icon: uploading ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.image),
                label: Text(imageUrl.isEmpty ? 'Upload Gambar Banner (Opsional)' : 'Ganti Gambar Banner'),
              ),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Tampilkan ke Pengguna'), value: isActive, onChanged: (v) => setDlg(() => isActive = v)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: uploading
                ? null
                : () async {
                    if (titleC.text.trim().isEmpty) return;
                    await ctrl.addOrUpdatePromo(
                      id: existing?.id,
                      title: titleC.text.trim(),
                      subtitle: subC.text.trim().isEmpty ? titleC.text.trim() : subC.text.trim(),
                      description: descC.text.trim(),
                      tag: tag,
                      imageUrl: imageUrl,
                      terms: termsC.text.trim(),
                      validUntil: validC.text.trim(),
                      isActive: isActive,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
            child: const Text('Simpan ke Firestore'),
          ),
        ],
      ),
    ),
  );
}
// AKHIR FILE promo_page.dart
