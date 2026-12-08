import 'package:flutter/material.dart';
import 'affiliate_page.dart';
import 'app_config.dart';
import 'auth_page.dart';
import 'checkin_mission_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class LeaderboardPage extends StatefulWidget {
  final AppDataController ctrl;
  const LeaderboardPage({super.key, required this.ctrl});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  int _tab = 0; // 0: Papan Peringkat, 1: Info Tier
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    await widget.ctrl.refreshLeaderboard();
    if (mounted) setState(() => _refreshing = false);
  }

  BoxDecoration _cardDeco({Color? bg, Color? border, double r = 18}) => BoxDecoration(
        color: (bg ?? Colors.white).withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: border ?? const Color(0xFFF0DFC2), width: 1.2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 3))],
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        final list = ctrl.leaderboard;

        return Scaffold(
          body: JpBackdrop(
            topFuji: true,
            bottomFuji: true,
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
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
                          child: Text('Peringkat Member 2S', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: JpColors.navy)),
                        ),
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: Colors.white.withValues(alpha: 0.92),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: 'Muat Ulang',
                            icon: _refreshing
                                ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: JpColors.orange))
                                : const Icon(Icons.refresh_rounded, size: 19, color: JpColors.navy),
                            onPressed: _refreshing ? null : _refresh,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2 TAB PILIHAN
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(
                      children: [
                        Expanded(child: _tabPill('Papan Peringkat', Icons.emoji_events_rounded, _tab == 0, () => setState(() => _tab = 0))),
                        const SizedBox(width: 8),
                        Expanded(child: _tabPill('Info Tier & Benefit', Icons.workspace_premium, _tab == 1, () => setState(() => _tab = 1))),
                      ],
                    ),
                  ),

                  Expanded(
                    child: _tab == 0 ? _buildRankingTab(ctrl, list) : _buildTierInfoTab(ctrl),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tabPill(String label, IconData icon, bool active, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: active ? const LinearGradient(colors: [Color(0xFFFFC107), Color(0xFFFF7A00)]) : null,
            color: active ? null : Colors.white.withValues(alpha: 0.92),
            border: Border.all(color: active ? JpColors.orange : JpColors.inputBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: active ? Colors.white : JpColors.navy),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: active ? Colors.white : JpColors.navy),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildRankingTab(AppDataController ctrl, List<Map<String, dynamic>> list) {
    final restList = list.length > 3 ? list.sublist(3) : <Map<String, dynamic>>[];

    return RefreshIndicator(
      onRefresh: _refresh,
      color: JpColors.orange,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          // PODIUM JUARA 1, 2, 3
          if (list.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: _cardDeco(),
              child: const Column(
                children: [
                  Icon(Icons.emoji_events_outlined, size: 48, color: JpColors.gold),
                  SizedBox(height: 8),
                  Text('Belum ada data peringkat member.', style: TextStyle(fontWeight: FontWeight.w700, color: JpColors.navyMuted)),
                ],
              ),
            )
          else
            _buildTop3Podium(list),

          const SizedBox(height: 12),

          // KARTU POSISI SAYA
          _buildMyRankCard(ctrl, list),
          const SizedBox(height: 14),

          if (restList.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Peringkat #4 – #${list.length}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
                const Text('Member Point Resmi', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: JpColors.navyMuted)),
              ],
            ),
            const SizedBox(height: 8),
            ...List.generate(restList.length, (idx) {
              final rank = idx + 4;
              final item = restList[idx];
              final isMe = ctrl.currentUser != null && item['id'] == ctrl.currentUser!.id;
              return _rankRowCard(rank, item, isMe);
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildTop3Podium(List<Map<String, dynamic>> list) {
    final first = list[0];
    final second = list.length > 1 ? list[1] : null;
    final third = list.length > 2 ? list[2] : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF162238), Color(0xFF243656)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: JpColors.gold, width: 1.6),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 12, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.workspace_premium, color: JpColors.gold, size: 18),
              SizedBox(width: 6),
              Text('TOP 3 MEMBER 2S', style: TextStyle(color: JpColors.gold, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.8)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: second != null ? _podiumSlot(rank: 2, item: second, pedestalHeight: 62, ringColor: const Color(0xFFCBD5E1), avatarSize: 52) : const SizedBox()),
              const SizedBox(width: 6),
              Expanded(child: _podiumSlot(rank: 1, item: first, pedestalHeight: 82, ringColor: JpColors.gold, avatarSize: 64)),
              const SizedBox(width: 6),
              Expanded(child: third != null ? _podiumSlot(rank: 3, item: third, pedestalHeight: 50, ringColor: const Color(0xFFCD7F32), avatarSize: 50) : const SizedBox()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _podiumSlot({
    required int rank,
    required Map<String, dynamic> item,
    required double pedestalHeight,
    required Color ringColor,
    required double avatarSize,
  }) {
    final name = (item['name'] ?? 'Member').toString();
    final pts = ((item['points'] ?? 0) as num).toInt();
    final tier = (item['tier'] ?? 'Bronze').toString();
    final photoUrl = (item['photoUrl'] ?? '').toString();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              width: avatarSize,
              height: avatarSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: ringColor, width: rank == 1 ? 3 : 2.2),
                boxShadow: rank == 1 ? [BoxShadow(color: JpColors.gold.withValues(alpha: 0.45), blurRadius: 10)] : null,
              ),
              clipBehavior: Clip.antiAlias,
              child: photoUrl.isNotEmpty
                  ? Image.network(photoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person, color: JpColors.navy, size: 28))
                  : const Icon(Icons.person, color: JpColors.navy, size: 28),
            ),
            Positioned(top: -13, child: JpTierCrown(tier: rank == 1 ? 'Gold' : (rank == 2 ? 'Silver' : 'Bronze'), size: rank == 1 ? 24 : 19)),
            Positioned(
              bottom: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                decoration: BoxDecoration(color: ringColor, borderRadius: BorderRadius.circular(10)),
                child: Text('#$rank', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: JpColors.navy)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
          child: Text(tier, style: TextStyle(color: ringColor, fontSize: 9.5, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          height: pedestalHeight,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [ringColor.withValues(alpha: 0.34), ringColor.withValues(alpha: 0.12)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            border: Border.all(color: ringColor.withValues(alpha: 0.6)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('$pts', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
              const Text('Poin', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMyRankCard(AppDataController ctrl, List<Map<String, dynamic>> list) {
    final u = ctrl.currentUser;
    if (u == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDeco(bg: const Color(0xFFFFFBF2), border: JpColors.orange),
        child: Row(
          children: [
            const CircleAvatar(backgroundColor: Color(0xFFFFF4DC), child: Icon(Icons.emoji_events, color: JpColors.orange)),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Masuk ke Peringkat 2S!', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                Text('Login atau daftar untuk melihat posisi peringkatmu.', style: TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
              ]),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: JpColors.orange),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AuthPage(ctrl: ctrl, initialTab: 0))),
              child: const Text('Login'),
            ),
          ],
        ),
      );
    }

    if (AppConfig.adminWaNumbers.contains(u.id)) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: _cardDeco(bg: const Color(0xFFF1F5F9)),
        child: const Row(
          children: [
            Icon(Icons.admin_panel_settings, color: JpColors.navy),
            SizedBox(width: 10),
            Expanded(child: Text('Akun Admin/Kasir disembunyikan dari papan peringkat agar kompetisi adil bagi member.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: JpColors.navy))),
          ],
        ),
      );
    }

    final myRank = ctrl.myLeaderboardRank;
    int? gapToAbove;
    if (myRank != null && myRank > 1 && myRank - 2 < list.length) {
      final abovePts = ((list[myRank - 2]['points'] ?? 0) as num).toInt();
      gapToAbove = (abovePts - u.points + 1).clamp(1, 999999);
    }

    final (nextTierName, nextTierTarget) = u.points < 400
        ? ('Silver', 400)
        : (u.points < 1000 ? ('Gold', 1000) : (u.points < 2000 ? ('Platinum', 2000) : ('Maksimal', 2000)));
    final progress = u.points >= 2000 ? 1.0 : (u.points / nextTierTarget).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(bg: const Color(0xFFFFFBF2), border: JpColors.gold),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: JpColors.navy, borderRadius: BorderRadius.circular(12)),
                child: Text(myRank != null ? '#$myRank' : '#50+', style: const TextStyle(color: JpColors.gold, fontWeight: FontWeight.w900, fontSize: 15)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Posisi Kamu: ${u.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                  Text(
                    myRank == 1
                        ? 'Selamat! Kamu berada di Peringkat #1 saat ini!'
                        : (gapToAbove != null ? 'Butuh +$gapToAbove poin lagi untuk naik ke #${myRank! - 1}' : 'Kumpulkan poin untuk menembus Top 50!'),
                    style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted, fontWeight: FontWeight.w600),
                  ),
                ]),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${u.points} pts', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.orange)),
                  Text(u.tier, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: JpColors.navy)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                u.points >= 2000 ? 'Tier Tertinggi Platinum Tercapai!' : 'Menuju $nextTierName ($nextTierTarget pts)',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: JpColors.navyMuted),
              ),
              Text('${u.points}/$nextTierTarget', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: JpColors.navy)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFE5E7EB),
              valueColor: const AlwaysStoppedAnimation<Color>(JpColors.orange),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rankRowCard(int rank, Map<String, dynamic> item, bool isMe) {
    final name = (item['name'] ?? 'Member').toString();
    final pts = ((item['points'] ?? 0) as num).toInt();
    final tier = (item['tier'] ?? 'Bronze').toString();
    final photoUrl = (item['photoUrl'] ?? '').toString();
    final verified = item['isWaVerified'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: _cardDeco(
        bg: isMe ? const Color(0xFFFFF4DC) : Colors.white,
        border: isMe ? JpColors.gold : const Color(0xFFF0DFC2),
        r: 15,
      ),
      child: ListTile(
        dense: true,
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 30,
              child: Text('#$rank', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: isMe ? JpColors.orange : JpColors.navy)),
            ),
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFFFF8EC), border: Border.all(color: JpColors.gold)),
              clipBehavior: Clip.antiAlias,
              child: photoUrl.isNotEmpty
                  ? Image.network(photoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.person, size: 20, color: JpColors.navy))
                  : const Icon(Icons.person, size: 20, color: JpColors.navy),
            ),
          ],
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                isMe ? '$name (Kamu)' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: JpColors.navy),
              ),
            ),
            if (verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, size: 14, color: Color(0xFF2D8CFF))),
          ],
        ),
        subtitle: Row(
          children: [
            JpTierCrown(tier: tier, size: 14),
            const SizedBox(width: 4),
            Text('$tier Member', style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted, fontWeight: FontWeight.w600)),
          ],
        ),
        trailing: Text('$pts pts', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.orange)),
      ),
    );
  }

  Widget _buildTierInfoTab(AppDataController ctrl) {
    final tiers = [
      {'name': 'Bronze', 'range': '0 – 399 Poin', 'color': const Color(0xFFCD7F32), 'desc': 'Member baru 2S Service. Akses e-Nota, garansi digital, Check-in harian & Misi.'},
      {'name': 'Silver', 'range': '400 – 999 Poin', 'color': const Color(0xFF64748B), 'desc': 'Prioritas pengecekan kerusakan & akses voucher promo member Silver.'},
      {'name': 'Gold', 'range': '1.000 – 1.999 Poin', 'color': const Color(0xFFD97706), 'desc': 'Diskon khusus biaya jasa servis, voucher Store, & bonus event spesial.'},
      {'name': 'Platinum', 'range': '2.000+ Poin', 'color': const Color(0xFF2563EB), 'desc': 'Tier VIP tertinggi 2S Member. Prioritas pengerjaan utama & reward eksklusif.'},
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        const Text('Tingkatan Tier Member 2S', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: JpColors.navy)),
        const SizedBox(height: 8),
        ...tiers.map((t) {
          final col = t['color'] as Color;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: _cardDeco(border: col.withValues(alpha: 0.45), r: 16),
            child: Row(
              children: [
                CircleAvatar(radius: 24, backgroundColor: col.withValues(alpha: 0.14), child: JpTierCrown(tier: t['name'] as String, size: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text('${t['name']} Member', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: col)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: col.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                        child: Text(t['range'] as String, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: col)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(t['desc'] as String, style: const TextStyle(fontSize: 12, color: JpColors.navyMuted)),
                  ]),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(bg: const Color(0xFFFFFBF2), border: JpColors.gold),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Cara Cepat Naik Peringkat', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: JpColors.navy)),
              const SizedBox(height: 6),
              const Text('• Check-in Harian Senin–Minggu (hingga +310 Poin/minggu)\n• Selesaikan Misi Permanen (+250 Poin total)\n• Servis HP/Komputer (Rp 1.000 = 1 Poin + Bonus Harian)\n• Ajak teman lewat Program Afiliasi (+100 Poin)', style: TextStyle(fontSize: 12, height: 1.5, color: JpColors.navy)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: JpColors.orange),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInMissionPage(ctrl: ctrl))),
                      icon: const Icon(Icons.fact_check, size: 17),
                      label: const Text('Check-in & Misi', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: ctrl))),
                      icon: const Icon(Icons.group_add, size: 17),
                      label: const Text('Afiliasi', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
