import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'branch_map_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class BranchDetailPage extends StatelessWidget {
  final BranchItem branch;
  final AppDataController? ctrl;

  const BranchDetailPage({super.key, required this.branch, this.ctrl});

  LatLng get _point => LatLng(branch.latitude, branch.longitude);

  Future<void> _openGoogleMaps() async {
    // 1. Prioritaskan Link Resmi Google Maps Toko Terdaftar jika sudah diisi Admin
    if (branch.mapsUrl.trim().isNotEmpty) {
      final customUri = Uri.parse(branch.mapsUrl.trim());
      if (await canLaunchUrl(customUri)) {
        await launchUrl(customUri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    // 2. Fallback ke koordinat peta jika link belum diisi
    final lat = branch.latitude;
    final lng = branch.longitude;
    final geoUri = Uri.parse('geo:$lat,$lng?q=$lat,$lng(${Uri.encodeComponent(branch.name)})');
    if (await canLaunchUrl(geoUri)) {
      await launchUrl(geoUri, mode: LaunchMode.externalApplication);
    } else {
      final webUri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _shareBranch() async {
    final mapsLink = branch.mapsUrl.trim().isNotEmpty
        ? branch.mapsUrl.trim()
        : 'https://www.google.com/maps/search/?api=1&query=${branch.latitude},${branch.longitude}';

    final text = '*${branch.name} — 2S Service HP & Komputer*\n\n'
        '📍 Alamat: ${branch.address}\n'
        '🕒 Jam Buka: ${branch.hours}\n'
        '📞 Kontak WA: ${branch.phone}\n'
        '🗺️ Peta Google Maps: $mapsLink';
    await SharePlus.instance.share(ShareParams(text: text));
  }

  Future<void> _callOrChatWa() async {
    final raw = branch.phone;
    final phone = ctrl != null ? ctrl!.normalizePhone(raw) : raw.replaceAll(RegExp(r'\D'), '');
    if (phone.length < 9) return;
    final msg = 'Halo Admin ${branch.name}, saya ingin bertanya perihal servis HP/komputer.';
    await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  Widget _specBox({required IconData icon, required String title, required String value, VoidCallback? onTap}) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEBDCCB)),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 2)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: const Color(0xFFD97706), size: 20),
              const SizedBox(height: 4),
              Text(title, style: const TextStyle(fontSize: 10, color: JpColors.navyMuted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                value,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: JpColors.navy),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aboutText = branch.description.trim().isNotEmpty
        ? branch.description.trim()
        : '2S Member ${branch.name} hadir untuk memberikan layanan service handphone dan komputer dengan cepat, profesional dan bergaransi.';

    return Scaffold(
      backgroundColor: JpColors.creamBg,
      body: JpBackdrop(
        topFuji: true,
        bottomFuji: true,
        child: SafeArea(
          child: Column(
            children: [
              // TOP APP BAR
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.white.withValues(alpha: 0.92),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    const Expanded(
                      child: Text('Detail Cabang', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
                    ),
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.white.withValues(alpha: 0.92),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.share_outlined, size: 18, color: JpColors.navy),
                        onPressed: _shareBranch,
                      ),
                    ),
                  ],
                ),
              ),

              // KONTEN UTAMA
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                  children: [
                    // FOTO TOKO BESAR
                    Stack(
                      children: [
                        Container(
                          height: 190,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFFF0DFC2), width: 1.5),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4)),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: branch.photoUrl.isNotEmpty
                              ? Image.network(
                                  branch.photoUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => _fallbackStorePhoto(),
                                )
                              : _fallbackStorePhoto(),
                        ),
                        if (branch.isMainBranch)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [Color(0xFFFFC107), Color(0xFFFF8F00)]),
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 6)],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.star, size: 13, color: JpColors.navy),
                                  SizedBox(width: 4),
                                  Text('Utama', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: JpColors.navy)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // NAMA CABANG & ALAMAT
                    Text(branch.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: JpColors.navy)),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.location_on, color: Color(0xFFD97706), size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(branch.address, style: const TextStyle(fontSize: 13, color: JpColors.navy, height: 1.35)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 3 KOTAK INFORMASI SPESIFIKASI
                    Row(
                      children: [
                        _specBox(icon: Icons.aspect_ratio_rounded, title: 'Luas Toko', value: branch.storeArea),
                        const SizedBox(width: 8),
                        _specBox(icon: Icons.access_time_rounded, title: 'Jam Operasional', value: branch.hours.replaceAll(' • Buka Setiap Hari', '')),
                        const SizedBox(width: 8),
                        _specBox(icon: Icons.phone_in_talk_rounded, title: 'Kontak', value: branch.phone, onTap: _callOrChatWa),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // SECTION LOKASI DI PETA
                    Row(
                      children: const [
                        Icon(Icons.pin_drop_rounded, color: Color(0xFFD97706), size: 20),
                        SizedBox(width: 6),
                        Text('Lokasi di Peta', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: JpColors.navy)),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // MINI MAP INTERAKTIF OPENSTREETMAP
                    Container(
                      height: 165,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFF0DFC2), width: 1.3),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3)),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        children: [
                          FlutterMap(
                            options: MapOptions(
                              initialCenter: _point,
                              initialZoom: 15.5,
                              interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'com.member2s.app',
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: _point,
                                    width: 140,
                                    height: 56,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(color: JpColors.navy, borderRadius: BorderRadius.circular(6)),
                                          child: Text(branch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white)),
                                        ),
                                        const Icon(Icons.location_on, color: Colors.red, size: 32),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(6)),
                              child: const Text('© OpenStreetMap', style: TextStyle(fontSize: 8, color: JpColors.navyMuted)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // TOMBOL BUKA DI GOOGLE MAPS
                    SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFFEBDCCB), width: 1.2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: _openGoogleMaps,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.map_outlined, color: Colors.green, size: 18),
                            SizedBox(width: 8),
                            Text('Buka di Google Maps', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: JpColors.navy)),
                            Spacer(),
                            Icon(Icons.chevron_right, size: 18, color: JpColors.navyMuted),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // TOMBOL RUTE LANGSUNG
                    JpOrangeButton(
                      label: 'Rute Langsung',
                      icon: Icons.navigation_rounded,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => BranchNavigationPage(branch: branch, ctrl: ctrl)),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // TENTANG CABANG
                    Row(
                      children: const [
                        Icon(Icons.info_outline_rounded, color: Color(0xFFD97706), size: 20),
                        SizedBox(width: 6),
                        Text('Tentang Cabang', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: JpColors.navy)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFF0DFC2)),
                      ),
                      child: Text(
                        aboutText,
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.45),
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

  Widget _fallbackStorePhoto() => Container(
        color: const Color(0xFF162238),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.storefront_rounded, color: JpColors.gold, size: 54),
              SizedBox(height: 6),
              Text('2S SERVICE HANDPHONE & KOMPUTER', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
            ],
          ),
        ),
      );
}
