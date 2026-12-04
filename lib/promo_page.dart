import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_config.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

const Map<String, String> kInternalPromoRoutes = {
  'store': 'Halaman Store / Produk',
  'voucher': 'Halaman Voucher Promo',
  'checkin_misi': 'Halaman Check-in & Misi',
  'mini_game': 'Halaman Mini Game (Spin)',
  'affiliasi': 'Halaman Program Affiliasi',
  'peringkat': 'Peringkat Member (Top 10)',
  'point_saya': 'Point Saya & Riwayat',
  'service': 'Riwayat & Detail Service',
  'lokasi': 'Lokasi Cabang 2S',
};

String _fmtDate(DateTime dt) => '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

class HomePromoCarousel extends StatefulWidget {
  final AppDataController ctrl;
  final Color primaryColor, textDark, textMuted;
  final void Function(String internalId)? onNavigateInternal;

  const HomePromoCarousel({
    super.key,
    required this.ctrl,
    this.primaryColor = JpColors.orange,
    this.textDark = JpColors.navy,
    this.textMuted = JpColors.navyMuted,
    this.onNavigateInternal,
  });

  @override
  State<HomePromoCarousel> createState() => _HomePromoCarouselState();
}

class _HomePromoCarouselState extends State<HomePromoCarousel> {
  final PageController _pageCtrl = PageController(viewportFraction: 0.90);
  int _pageIndex = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _openList() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PromoListPage(ctrl: widget.ctrl, primaryColor: widget.primaryColor, onNavigateInternal: widget.onNavigateInternal)),
      );

  @override
  Widget build(BuildContext context) {
    final activePromos = widget.ctrl.promos.where((p) => p.isCurrentlyScheduled).toList();
    final isAdmin = widget.ctrl.isAdminMode && widget.ctrl.canUseAdmin;
    if (activePromos.isEmpty && !isAdmin) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isAdmin)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Banner Promo (${activePromos.length} tayang)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: widget.textDark)),
              GestureDetector(
                onTap: _openList,
                child: Row(children: [
                  Icon(Icons.edit_note, size: 17, color: widget.primaryColor),
                  const SizedBox(width: 3),
                  Text('Kelola Banner >', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: widget.primaryColor)),
                ]),
              ),
            ]),
          ),
        if (activePromos.isEmpty)
          GestureDetector(
            onTap: () => showPromoEditorDialog(context, widget.ctrl),
            child: Container(
              height: 96,
              width: double.infinity,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(18), border: Border.all(color: JpColors.gold, width: 1.5)),
              child: Center(child: Text('+ Tambah Banner Promo Pertama', style: TextStyle(color: widget.primaryColor, fontWeight: FontWeight.bold))),
            ),
          )
        else ...[
          SizedBox(
            height: 142,
            child: PageView.builder(
              controller: _pageCtrl,
              padEnds: false,
              itemCount: activePromos.length,
              onPageChanged: (i) => setState(() => _pageIndex = i),
              itemBuilder: (_, i) {
                final p = activePromos[i];
                final periodText = (p.startAt != null && p.endAt != null)
                    ? 'Periode: ${_fmtDate(p.startAt!)} - ${_fmtDate(p.endAt!)}'
                    : (p.validUntil.isNotEmpty ? 'Periode: ${p.validUntil}' : '');
                final ctaLabel = p.actionLabel.trim().isNotEmpty ? p.actionLabel.trim() : 'Detail >';

                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PromoDetailPage(ctrl: widget.ctrl, promo: p, primaryColor: widget.primaryColor, onNavigateInternal: widget.onNavigateInternal)),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: JpColors.gold, width: 1.5),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4))],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (p.imageUrl.isNotEmpty)
                            Image.network(p.imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _fallbackBannerBg(i))
                          else
                            _fallbackBannerBg(i),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: p.imageUrl.isNotEmpty
                                    ? [Colors.black.withValues(alpha: 0.70), Colors.black.withValues(alpha: 0.15)]
                                    : [Colors.transparent, Colors.black.withValues(alpha: 0.25)],
                                begin: Alignment.bottomLeft,
                                end: Alignment.topRight,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(8)),
                                    child: Text(p.tag, style: const TextStyle(color: JpColors.navy, fontSize: 10, fontWeight: FontWeight.w900)),
                                  ),
                                  if (periodText.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(8)),
                                      child: Text(periodText, style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w600)),
                                    ),
                                ]),
                                const Spacer(),
                                Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black45, blurRadius: 4)])),
                                const SizedBox(height: 3),
                                Row(children: [
                                  Expanded(child: Text(p.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11.5, shadows: [Shadow(color: Colors.black45, blurRadius: 3)]))),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(14)),
                                    child: Text(ctaLabel, style: const TextStyle(color: JpColors.navy, fontSize: 10.5, fontWeight: FontWeight.w900)),
                                  ),
                                ]),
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
                  width: sel ? 18 : 7,
                  height: 6,
                  decoration: BoxDecoration(color: sel ? JpColors.navy : const Color(0xFFD6C7AE), borderRadius: BorderRadius.circular(4)),
                );
              }),
            ),
          ],
        ],
      ],
    );
  }

  Widget _fallbackBannerBg(int idx) {
    final gradients = [
      const [Color(0xFF1E56A0), Color(0xFF0D254B)],
      const [Color(0xFFD97706), Color(0xFF9A3412)],
      const [Color(0xFF6A1B9A), Color(0xFF38006B)],
    ];
    return Container(decoration: BoxDecoration(gradient: LinearGradient(colors: gradients[idx % gradients.length], begin: Alignment.topLeft, end: Alignment.bottomRight)));
  }
}

class PromoListPage extends StatelessWidget {
  final AppDataController ctrl;
  final Color primaryColor;
  final void Function(String internalId)? onNavigateInternal;

  const PromoListPage({super.key, required this.ctrl, this.primaryColor = JpColors.orange, this.onNavigateInternal});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final isAdmin = ctrl.isAdminMode && ctrl.canUseAdmin;
        final list = isAdmin ? ctrl.promos : ctrl.promos.where((p) => p.isCurrentlyScheduled).toList();

        return Scaffold(
          backgroundColor: JpColors.creamBg,
          appBar: AppBar(backgroundColor: JpColors.creamLight, title: const Text('Promo & Event 2S', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: JpColors.navy))),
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
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PromoDetailPage(ctrl: ctrl, promo: p, primaryColor: primaryColor, onNavigateInternal: onNavigateInternal))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (p.imageUrl.isNotEmpty)
                              Image.network(p.imageUrl, height: 140, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  Chip(backgroundColor: primaryColor.withValues(alpha: 0.14), label: Text('${p.tag}${isAdmin ? " • #${p.sortOrder}" : ""}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor))),
                                  if (p.startAt != null || p.endAt != null)
                                    Text('${p.startAt != null ? _fmtDate(p.startAt!) : "-"} s/d ${p.endAt != null ? _fmtDate(p.endAt!) : "-"}', style: const TextStyle(fontSize: 11, color: Colors.grey))
                                  else if (p.validUntil.isNotEmpty)
                                    Text('s/d ${p.validUntil}', style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                                ]),
                                const SizedBox(height: 6),
                                Text(p.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                Text(p.subtitle, style: const TextStyle(fontSize: 13, color: Colors.black54)),
                                if (isAdmin) ...[
                                  const Divider(height: 18),
                                  Row(children: [
                                    Switch(activeColor: primaryColor, value: p.isActive, onChanged: (_) => ctrl.togglePromoActive(p)),
                                    Text(p.isCurrentlyScheduled ? 'Tayang' : (p.isActive ? 'Di Luar Jadwal' : 'Nonaktif'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                    const Spacer(),
                                    IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => showPromoEditorDialog(context, ctrl, existing: p)),
                                    IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => ctrl.deletePromo(p.id)),
                                  ]),
                                ],
                              ]),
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

class PromoDetailPage extends StatelessWidget {
  final AppDataController ctrl;
  final PromoBannerItem promo;
  final Color primaryColor;
  final void Function(String internalId)? onNavigateInternal;

  const PromoDetailPage({super.key, required this.ctrl, required this.promo, this.primaryColor = JpColors.orange, this.onNavigateInternal});

  Future<void> _handlePromoAction(BuildContext context, PromoBannerItem p) async {
    if (p.actionType == 'internal' && p.actionTarget.isNotEmpty) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      onNavigateInternal?.call(p.actionTarget);
      return;
    }
    if (p.actionType == 'external' && p.actionTarget.trim().isNotEmpty) {
      var raw = p.actionTarget.trim();
      if (!raw.startsWith('http://') && !raw.startsWith('https://')) raw = 'https://$raw';
      await launchUrl(Uri.parse(raw), mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openHelpAndComplaintsWa(PromoBannerItem p) async {
    final text = 'Halo Admin Bantuan & Aduan 2S Service HP, saya ingin bertanya atau menyampaikan kendala terkait aplikasi / promo: *${p.title}*';
    await launchUrl(Uri.parse('https://wa.me/${AppConfig.businessWaNumber}?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final cur = ctrl.promos.where((e) => e.id == promo.id).firstOrNull ?? promo;
        final isAdmin = ctrl.isAdminMode && ctrl.canUseAdmin;
        final hasAction = cur.actionType != 'none' && cur.actionTarget.trim().isNotEmpty;
        final actionLabel = cur.actionLabel.trim().isNotEmpty ? cur.actionLabel.trim() : (cur.actionType == 'external' ? 'Kunjungi Link Promo' : 'Buka Halaman Tujuan');

        return Scaffold(
          backgroundColor: JpColors.creamBg,
          appBar: AppBar(
            backgroundColor: JpColors.creamLight,
            title: const Text('Detail Promo', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: JpColors.navy)),
            actions: [if (isAdmin) IconButton(tooltip: 'Edit Promo', icon: const Icon(Icons.edit), onPressed: () => showPromoEditorDialog(context, ctrl, existing: cur))],
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                height: 185,
                decoration: BoxDecoration(color: JpColors.navy, borderRadius: BorderRadius.circular(20), border: Border.all(color: JpColors.gold, width: 1.5)),
                clipBehavior: Clip.antiAlias,
                child: cur.imageUrl.isNotEmpty
                    ? Image.network(cur.imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.local_offer, color: JpColors.gold, size: 54)))
                    : const Center(child: Icon(Icons.local_offer_rounded, color: JpColors.gold, size: 64)),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(10)), child: Text(cur.tag, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: JpColors.navy))),
                const SizedBox(width: 10),
                if (cur.startAt != null && cur.endAt != null)
                  Text('${_fmtDate(cur.startAt!)} - ${_fmtDate(cur.endAt!)}', style: TextStyle(fontSize: 12, color: primaryColor, fontWeight: FontWeight.w700))
                else if (cur.validUntil.isNotEmpty)
                  Text('Berlaku s/d ${cur.validUntil}', style: TextStyle(fontSize: 12, color: primaryColor, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 10),
              Text(cur.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: JpColors.navy)),
              const SizedBox(height: 4),
              Text(cur.subtitle, style: const TextStyle(fontSize: 14, color: JpColors.navyMuted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFF0DFC2))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Deskripsi Promo', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: JpColors.navy)),
                  const SizedBox(height: 6),
                  Text(cur.description.isEmpty ? cur.subtitle : cur.description, style: const TextStyle(fontSize: 13.5, height: 1.5, color: Colors.black87)),
                  if (cur.terms.isNotEmpty) ...[
                    const Divider(height: 22),
                    const Text('Syarat & Ketentuan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: JpColors.navy)),
                    const SizedBox(height: 6),
                    Text(cur.terms, style: const TextStyle(fontSize: 13, height: 1.5, color: Colors.black54)),
                  ],
                ]),
              ),
              const SizedBox(height: 20),
              if (hasAction)
                JpOrangeButton(
                  label: actionLabel,
                  icon: cur.actionType == 'external' ? Icons.open_in_new : Icons.arrow_forward_rounded,
                  onTap: () => _handlePromoAction(context, cur),
                ),
              const SizedBox(height: 10),
              SizedBox(
                height: 46,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(backgroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                  onPressed: () => _openHelpAndComplaintsWa(cur),
                  icon: const Icon(Icons.support_agent, color: Colors.green),
                  label: const Text('Bantuan & Aduan (WhatsApp)', style: TextStyle(fontWeight: FontWeight.w700, color: JpColors.navy)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

void showPromoEditorDialog(BuildContext context, AppDataController ctrl, {PromoBannerItem? existing}) {
  final titleC = TextEditingController(text: existing?.title ?? '');
  final subC = TextEditingController(text: existing?.subtitle ?? '');
  final descC = TextEditingController(text: existing?.description ?? '');
  final termsC = TextEditingController(text: existing?.terms ?? '');
  final validC = TextEditingController(text: existing?.validUntil ?? '31 Des 2026');
  final orderC = TextEditingController(text: (existing?.sortOrder ?? 1).toString());
  final labelC = TextEditingController(text: existing?.actionLabel ?? '');
  final extUrlC = TextEditingController(text: existing?.actionType == 'external' ? (existing?.actionTarget ?? '') : '');

  String tag = existing?.tag ?? 'PROMO';
  String imageUrl = existing?.imageUrl ?? '';
  String actionType = existing?.actionType ?? 'none';
  String internalTarget = (existing?.actionType == 'internal' && kInternalPromoRoutes.containsKey(existing?.actionTarget)) ? existing!.actionTarget : 'store';
  DateTime? startAt = existing?.startAt;
  DateTime? endAt = existing?.endAt;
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(controller: titleC, decoration: const InputDecoration(labelText: 'Judul Promo', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: subC, decoration: const InputDecoration(labelText: 'Subjudul Singkat', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    value: {'PROMO', 'EVENT', 'DISKON', 'INFO'}.contains(tag) ? tag : 'PROMO',
                    decoration: const InputDecoration(labelText: 'Tag', border: OutlineInputBorder()),
                    items: ['PROMO', 'EVENT', 'DISKON', 'INFO'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                    onChanged: (v) => setDlg(() => tag = v ?? 'PROMO'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: orderC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Urutan', border: OutlineInputBorder()))),
              ]),
              const SizedBox(height: 8),
              TextField(controller: validC, decoration: const InputDecoration(labelText: 'Teks Periode (opsional)', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final p = await showDatePicker(context: ctx, initialDate: startAt ?? DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime(2030));
                      if (p != null && ctx.mounted) setDlg(() => startAt = DateTime(p.year, p.month, p.day));
                    },
                    child: Text(startAt == null ? 'Mulai: Bebas' : 'Mulai: ${_fmtDate(startAt!)}', style: const TextStyle(fontSize: 11)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final p = await showDatePicker(context: ctx, initialDate: endAt ?? DateTime.now().add(const Duration(days: 30)), firstDate: DateTime(2024), lastDate: DateTime(2030));
                      if (p != null && ctx.mounted) setDlg(() => endAt = DateTime(p.year, p.month, p.day, 23, 59, 59));
                    },
                    child: Text(endAt == null ? 'Akhir: Bebas' : 'Akhir: ${_fmtDate(endAt!)}', style: const TextStyle(fontSize: 11)),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              TextField(controller: descC, maxLines: 2, decoration: const InputDecoration(labelText: 'Deskripsi Lengkap', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: termsC, maxLines: 2, decoration: const InputDecoration(labelText: 'Syarat & Ketentuan (opsional)', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: {'none', 'internal', 'external'}.contains(actionType) ? actionType : 'none',
                decoration: const InputDecoration(labelText: 'Tipe Tujuan Link', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'none', child: Text('Tanpa Tombol Aksi')),
                  DropdownMenuItem(value: 'internal', child: Text('Halaman Internal Aplikasi')),
                  DropdownMenuItem(value: 'external', child: Text('Link Eksternal (IG / TikTok / Web)')),
                ],
                onChanged: (v) => setDlg(() => actionType = v ?? 'none'),
              ),
              if (actionType != 'none') ...[
                const SizedBox(height: 8),
                TextField(controller: labelC, decoration: const InputDecoration(labelText: 'Teks Tombol', border: OutlineInputBorder())),
              ],
              if (actionType == 'internal') ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: internalTarget,
                  decoration: const InputDecoration(labelText: 'Pilih Halaman Internal', border: OutlineInputBorder()),
                  items: kInternalPromoRoutes.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) => setDlg(() => internalTarget = v ?? 'store'),
                ),
              ] else if (actionType == 'external') ...[
                const SizedBox(height: 8),
                TextField(controller: extUrlC, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'URL Link Eksternal', border: OutlineInputBorder())),
              ],
              const SizedBox(height: 10),
              if (imageUrl.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(imageUrl, height: 85, width: double.infinity, fit: BoxFit.cover)),
              OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () async {
                        setDlg(() => uploading = true);
                        final res = await CloudinaryService.pickAndUpload(ctx, folder: '2s_member/promos');
                        if (ctx.mounted) setDlg(() { uploading = false; if (res?.url != null) imageUrl = res!.url!; });
                      },
                icon: uploading ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.image),
                label: Text(imageUrl.isEmpty ? 'Upload Gambar Banner' : 'Ganti Gambar Banner'),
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
                    final finalTarget = actionType == 'internal' ? internalTarget : (actionType == 'external' ? extUrlC.text.trim() : '');
                    await ctrl.addOrUpdatePromo(
                      id: existing?.id, title: titleC.text.trim(), subtitle: subC.text.trim().isEmpty ? titleC.text.trim() : subC.text.trim(),
                      description: descC.text.trim(), tag: tag, imageUrl: imageUrl, terms: termsC.text.trim(), validUntil: validC.text.trim(),
                      actionType: actionType, actionLabel: labelC.text.trim(), actionTarget: finalTarget,
                      sortOrder: int.tryParse(orderC.text.trim()) ?? 0, startAt: startAt, endAt: endAt, isActive: isActive,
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
