import 'package:flutter/material.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class PointHistoryPage extends StatefulWidget {
  final AppDataController ctrl;
  const PointHistoryPage({super.key, required this.ctrl});

  @override
  State<PointHistoryPage> createState() => _PointHistoryPageState();
}

class _PointHistoryPageState extends State<PointHistoryPage> {
  String _filter = 'Semua';

  static const _filters = ['Semua', 'Poin Masuk', 'Poin Keluar', 'Check-in', 'Misi', 'Service', 'Referral', 'Event'];

  bool _matches(PointTransaction t) {
    switch (_filter) {
      case 'Poin Masuk':
        return t.points > 0;
      case 'Poin Keluar':
        return t.points < 0;
      case 'Check-in':
        return t.source == 'check_in';
      case 'Misi':
        return t.source == 'permanent_mission' || t.source == 'daily_mission';
      case 'Service':
        return t.source == 'service' || t.source == 'admin_adjustment' && t.description.toLowerCase().contains('servis');
      case 'Referral':
        return t.source == 'referral';
      case 'Event':
        return t.source == 'event';
      default:
        return true;
    }
  }

  String _sourceLabel(String src) {
    switch (src) {
      case 'check_in':
        return 'Check-in';
      case 'permanent_mission':
        return 'Misi Permanen';
      case 'daily_mission':
        return 'Misi Harian';
      case 'service':
        return 'Transaksi Service';
      case 'referral':
        return 'Referral';
      case 'event':
        return 'Event';
      case 'voucher_redemption':
        return 'Tukar Poin';
      default:
        return 'Penyesuaian';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        final u = ctrl.currentUser;
        // Deduplikasi berdasarkan transactionId
        final seen = <String>{};
        final list = <PointTransaction>[];
        for (final t in ctrl.pointTransactions) {
          if (seen.add(t.transactionId) && _matches(t)) list.add(t);
        }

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
                          child: IconButton(padding: EdgeInsets.zero, icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy), onPressed: () => Navigator.pop(context)),
                        ),
                        const Expanded(child: Text('Riwayat Member Point', textAlign: TextAlign.center, style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w900, color: JpColors.navy))),
                        const SizedBox(width: 36),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF162238), Color(0xFF243656)]),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: JpColors.gold, width: 1.5),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text('Saldo Member Point', style: TextStyle(color: JpColors.gold, fontSize: 12, fontWeight: FontWeight.w700)),
                            Text('${u?.points ?? 0} Poin', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                          ]),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(12)),
                            child: Text('${u?.tier ?? "Bronze"} Member', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, color: JpColors.navy)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _filters.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, i) {
                        final f = _filters[i];
                        final sel = _filter == f;
                        return ChoiceChip(
                          label: Text(f, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: sel ? Colors.white : JpColors.navy)),
                          selected: sel,
                          selectedColor: JpColors.orange,
                          backgroundColor: Colors.white,
                          onSelected: (_) => setState(() => _filter = f),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: list.isEmpty
                        ? const Center(child: Text('Belum ada riwayat poin pada filter ini.', style: TextStyle(color: JpColors.navyMuted, fontWeight: FontWeight.w600)))
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                            itemCount: list.length,
                            itemBuilder: (_, i) {
                              final t = list[i];
                              final pos = t.points >= 0;
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: (pos ? Colors.green : Colors.red).withValues(alpha: 0.14),
                                    child: Icon(pos ? Icons.arrow_downward : Icons.arrow_upward, color: pos ? Colors.green : Colors.red, size: 18),
                                  ),
                                  title: Text(t.description, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: JpColors.navy)),
                                  subtitle: Text('${_sourceLabel(t.source)} • ${ctrl.formatDateTime(t.createdAt)} WITA', style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text('${pos ? "+" : ""}${t.points} pts', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: pos ? const Color(0xFF1E8E3E) : Colors.red)),
                                      if (t.balanceAfter != null) Text('Saldo: ${t.balanceAfter}', style: const TextStyle(fontSize: 10, color: JpColors.navyMuted)),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
