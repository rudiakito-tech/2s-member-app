import 'package:flutter/material.dart';
import 'auth_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'mission_detail_page.dart';
import 'point_history_page.dart';

class CheckInMissionPage extends StatefulWidget {
  final AppDataController ctrl;
  const CheckInMissionPage({super.key, required this.ctrl});

  @override
  State<CheckInMissionPage> createState() => _CheckInMissionPageState();
}

class _CheckInMissionPageState extends State<CheckInMissionPage> {
  late DateTime _focusedMonth;
  late DateTime _selectedDay;
  bool _checkingIn = false;

  static const _dayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  static const _fullDays = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  static const _months = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

  @override
  void initState() {
    super.initState();
    final wToday = LoyaltyEngine.witaDayOnly(widget.ctrl.currentServerUtc);
    _focusedMonth = DateTime.utc(wToday.year, wToday.month, 1);
    _selectedDay = wToday;
    widget.ctrl.syncServerTime();
  }

  void _promptLogin() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => AuthPage(ctrl: widget.ctrl, initialTab: 0)));
  }

  Future<void> _onCheckInTap() async {
    if (widget.ctrl.isGuest) return _promptLogin();
    setState(() => _checkingIn = true);
    final res = await widget.ctrl.performDailyCheckInV2();
    if (!mounted) return;
    setState(() => _checkingIn = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.ok ? const Color(0xFF1E8E3E) : Colors.red[700],
      ),
    );
  }

  BoxDecoration _whiteCard({Color? border, Color? bg, double r = 18}) => BoxDecoration(
        color: (bg ?? Colors.white).withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: border ?? const Color(0xFFF0DFC2), width: 1.3),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        final u = ctrl.currentUser;
        final witaToday = LoyaltyEngine.witaDayOnly(ctrl.currentServerUtc);
        final todayKey = LoyaltyEngine.formatDateKey(witaToday);
        final eval = ctrl.getCurrentWeekEvaluation();
        final missions = ctrl.buildMissionViewItems();
        final dailyMissions = missions.where((m) => m.config.missionType != 'permanent').toList();
        final permanentMissions = missions.where((m) => m.config.missionType == 'permanent').toList();
        final recentTx = ctrl.pointTransactions.take(5).toList();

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
                          child: Text('Check-in & Misi', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: JpColors.navy)),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PointHistoryPage(ctrl: ctrl))),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: const Color(0xFFFFF4DC), borderRadius: BorderRadius.circular(18), border: Border.all(color: JpColors.gold)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.stars_rounded, size: 15, color: JpColors.gold),
                              const SizedBox(width: 4),
                              Text('${u?.points ?? 0}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: JpColors.navy)),
                            ]),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      children: [
                        // 1. HEADER BANNER JEPANG
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: _whiteCard(bg: const Color(0xFFFFFBF2), border: JpColors.gold),
                          child: Row(
                            children: [
                              Image.asset(
                                'assets/images/mascot_girl.png',
                                height: 82,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const CircleAvatar(radius: 34, backgroundColor: JpColors.gold, child: Icon(Icons.celebration, color: JpColors.navy, size: 32)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFFF8F00)]),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text('Check-in Harian (WITA)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: JpColors.navy)),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text('Kumpulkan Poin Setiap Hari!', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Total Check-in: ${u?.totalCheckIns ?? ctrl.checkInRecords.length}x • Minggu ini: ${eval.totalEarnedThisWeek}/${ctrl.checkInConfig.maxWeeklyTotal} pts',
                                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: JpColors.navyMuted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 2. KARTU CHECK-IN HARI INI
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: _whiteCard(border: eval.canCheckInToday ? JpColors.orange : const Color(0xFF2E9E49)),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      eval.alreadyCheckedInToday ? 'Check-in Hari Ini Selesai' : 'Check-in Hari Ini (${_fullDays[eval.dayOfWeek - 1]})',
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      eval.alreadyCheckedInToday
                                          ? 'Kamu sudah mengklaim +${eval.earnedByDay[eval.dayOfWeek] ?? 0} poin hari ini. Kembali lagi besok pukul 00:00 WITA!'
                                          : (eval.isStreakBroken
                                              ? 'Ada hari terlewat minggu ini. Reward hari ini tetap +${eval.rewardIfCheckInNow} poin hingga Minggu.'
                                              : 'Pertahankan streak Senin–Minggu agar bonus naik hingga +${ctrl.checkInConfig.weeklyRewards.last} poin!'),
                                      style: const TextStyle(fontSize: 11.8, color: JpColors.navyMuted, height: 1.35),
                                    ),
                                    const SizedBox(height: 10),
                                    SizedBox(
                                      height: 40,
                                      child: FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: eval.alreadyCheckedInToday ? Colors.grey[300] : JpColors.orange,
                                          foregroundColor: eval.alreadyCheckedInToday ? JpColors.navyMuted : Colors.white,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                        ),
                                        onPressed: (_checkingIn || eval.alreadyCheckedInToday) ? null : _onCheckInTap,
                                        child: _checkingIn
                                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                            : Text(
                                                ctrl.isGuest
                                                    ? 'Login untuk Check-in'
                                                    : (eval.alreadyCheckedInToday ? 'Sudah Check-in Hari Ini ✓' : 'Check-in Sekarang >'),
                                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                width: 76,
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: eval.alreadyCheckedInToday
                                        ? [const Color(0xFFE6F6EC), const Color(0xFFC8E6C9)]
                                        : [const Color(0xFFFFF3C4), const Color(0xFFFFD54F)],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: eval.alreadyCheckedInToday ? const Color(0xFF2E9E49) : JpColors.gold, width: 1.5),
                                ),
                                child: Column(
                                  children: [
                                    Icon(eval.alreadyCheckedInToday ? Icons.check_circle : Icons.stars_rounded, color: eval.alreadyCheckedInToday ? const Color(0xFF1E8E3E) : JpColors.orange, size: 30),
                                    const SizedBox(height: 4),
                                    Text(
                                      '+${eval.alreadyCheckedInToday ? (eval.earnedByDay[eval.dayOfWeek] ?? 0) : eval.rewardIfCheckInNow}',
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy),
                                    ),
                                    const Text('Poin', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: JpColors.navy)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 3. STREAK MINGGUAN SENIN - MINGGU
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: _whiteCard(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Row(children: [
                                    Icon(Icons.local_fire_department, color: Colors.deepOrange, size: 19),
                                    SizedBox(width: 6),
                                    Text('Streak Minggu Ini (Sen–Min)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: JpColors.navy)),
                                  ]),
                                  Text(
                                    eval.isStreakBroken ? 'Streak Terputus' : 'Streak Aktif',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: eval.isStreakBroken ? Colors.red[700] : const Color(0xFF1E8E3E)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: List.generate(7, (i) {
                                  final dayNum = i + 1;
                                  final isChecked = eval.checkedDays.contains(dayNum);
                                  final isToday = dayNum == eval.dayOfWeek;
                                  final isPastMissed = dayNum < eval.dayOfWeek && !isChecked;
                                  final pts = isChecked
                                      ? (eval.earnedByDay[dayNum] ?? 0)
                                      : (eval.isStreakBroken || isPastMissed ? ctrl.checkInConfig.brokenStreakReward : ctrl.checkInConfig.weeklyRewards[i]);

                                  Color bg = Colors.white;
                                  Color border = const Color(0xFFE6D5B8);
                                  if (isChecked) {
                                    bg = const Color(0xFFE6F6EC);
                                    border = const Color(0xFF2E9E49);
                                  } else if (isToday) {
                                    bg = const Color(0xFFFFF4D6);
                                    border = JpColors.orange;
                                  } else if (isPastMissed) {
                                    bg = const Color(0xFFFDECEC);
                                    border = Colors.red.shade300;
                                  }

                                  return Expanded(
                                    child: Container(
                                      margin: EdgeInsets.only(right: i < 6 ? 4 : 0),
                                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                                      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: border, width: isToday ? 1.8 : 1.1)),
                                      child: Column(
                                        children: [
                                          Text(_dayLabels[i], style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: JpColors.navy)),
                                          const SizedBox(height: 4),
                                          Icon(
                                            isChecked ? Icons.check_circle : (isPastMissed ? Icons.cancel : Icons.stars_rounded),
                                            size: 17,
                                            color: isChecked ? const Color(0xFF1E8E3E) : (isPastMissed ? Colors.red[400] : JpColors.gold),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            isPastMissed ? '-' : '+$pts',
                                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: isPastMissed ? Colors.red[400] : JpColors.navy),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 4. KALENDER CHECK-IN BULANAN
                        _buildMonthlyCalendar(ctrl, witaToday, todayKey),
                        const SizedBox(height: 14),

                        // 5. MISI HARIAN
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(children: [
                              Icon(Icons.track_changes, color: Color(0xFFD32F2F), size: 20),
                              SizedBox(width: 6),
                              Text('Misi Harian (Reset 00:00 WITA)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
                            ]),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...dailyMissions.map((m) => _missionCard(ctrl, m)),
                        const SizedBox(height: 14),

                        // 6. MISI PERMANEN (1X KLAIM)
                        const Row(children: [
                          Icon(Icons.verified_rounded, color: Color(0xFF1E56A0), size: 20),
                          SizedBox(width: 6),
                          Text('Misi Permanen (Sekali Seumur Hidup)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
                        ]),
                        const SizedBox(height: 8),
                        ...permanentMissions.map((m) => _missionCard(ctrl, m)),
                        const SizedBox(height: 14),

                        // 7. RIWAYAT REWARD TERBARU
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Riwayat Reward Terbaru', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
                            GestureDetector(
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PointHistoryPage(ctrl: ctrl))),
                              child: const Text('Lihat Semua >', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: JpColors.orange)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (recentTx.isEmpty)
                          Container(padding: const EdgeInsets.all(14), decoration: _whiteCard(), child: const Text('Belum ada transaksi Member Point.', style: TextStyle(color: JpColors.navyMuted)))
                        else
                          ...recentTx.map((t) => Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: _whiteCard(r: 14),
                                child: ListTile(
                                  dense: true,
                                  leading: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: (t.points >= 0 ? Colors.green : Colors.red).withValues(alpha: 0.14),
                                    child: Icon(t.points >= 0 ? Icons.add_circle_outline : Icons.remove_circle_outline, size: 17, color: t.points >= 0 ? Colors.green : Colors.red),
                                  ),
                                  title: Text(t.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: JpColors.navy)),
                                  subtitle: Text('${ctrl.formatDateTime(t.createdAt)} WITA', style: const TextStyle(fontSize: 10.5, color: JpColors.navyMuted)),
                                  trailing: Text('${t.points >= 0 ? "+" : ""}${t.points} pts', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: t.points >= 0 ? const Color(0xFF1E8E3E) : Colors.red)),
                                ),
                              )),
                      ],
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

  Widget _buildMonthlyCalendar(AppDataController ctrl, DateTime witaToday, String todayKey) {
    final year = _focusedMonth.year;
    final month = _focusedMonth.month;
    final firstDay = DateTime.utc(year, month, 1);
    final daysInMonth = DateTime.utc(year, month + 1, 0).day;
    final leadingBlanks = firstDay.weekday - 1; // 0..6
    final totalCells = leadingBlanks + daysInMonth;

    final selectedKey = LoyaltyEngine.formatDateKey(_selectedDay);
    final selectedRec = ctrl.checkInRecords[selectedKey];
    final selectedMonday = LoyaltyEngine.mondayOfWitaWeek(_selectedDay);
    bool selectedWeekBroken = false;
    if (selectedRec != null) {
      selectedWeekBroken = selectedRec.isStreakBroken;
    } else {
      for (int d = 1; d < _selectedDay.weekday; d++) {
        final k = LoyaltyEngine.formatDateKey(selectedMonday.add(Duration(days: d - 1)));
        final checkDay = selectedMonday.add(Duration(days: d - 1));
        if (!checkDay.isAfter(witaToday) && !ctrl.checkInRecords.containsKey(k)) {
          selectedWeekBroken = true;
          break;
        }
      }
    }

    String selStatus;
    if (selectedRec != null) {
      selStatus = 'Sudah Check-in (+${selectedRec.points} Poin)';
    } else if (selectedKey == todayKey) {
      selStatus = 'Hari Ini (Belum Check-in)';
    } else if (_selectedDay.isBefore(witaToday)) {
      selStatus = 'Hari Terlewat (0 Poin)';
    } else {
      selStatus = 'Tanggal Mendatang (Belum dapat diklaim)';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _whiteCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => setState(() => _focusedMonth = DateTime.utc(year, month - 1, 1)),
                icon: const Icon(Icons.chevron_left, color: JpColors.navy),
              ),
              Text('${_months[month - 1]} $year', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: JpColors.navy)),
              IconButton(
                onPressed: () => setState(() => _focusedMonth = DateTime.utc(year, month + 1, 1)),
                icon: const Icon(Icons.chevron_right, color: JpColors.navy),
              ),
            ],
          ),
          Row(
            children: _dayLabels.map((d) => Expanded(child: Center(child: Text(d, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: JpColors.navyMuted))))).toList(),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 5, crossAxisSpacing: 5, childAspectRatio: 0.92),
            itemBuilder: (_, idx) {
              if (idx < leadingBlanks) return const SizedBox.shrink();
              final day = idx - leadingBlanks + 1;
              final cellDate = DateTime.utc(year, month, day);
              final key = LoyaltyEngine.formatDateKey(cellDate);
              final rec = ctrl.checkInRecords[key];
              final isToday = key == todayKey;
              final isPast = cellDate.isBefore(witaToday);
              final isSelected = key == selectedKey;

              Color bg = Colors.white;
              Color border = const Color(0xFFEAE0D0);
              Color textColor = JpColors.navy;

              if (rec != null) {
                bg = const Color(0xFFE6F6EC);
                border = const Color(0xFF2E9E49);
                textColor = const Color(0xFF1E8E3E);
              } else if (isToday) {
                bg = const Color(0xFFFFF0DB);
                border = JpColors.orange;
                textColor = JpColors.orange;
              } else if (isPast) {
                bg = const Color(0xFFF3F4F6);
                border = const Color(0xFFE5E7EB);
                textColor = Colors.grey;
              }

              return GestureDetector(
                onTap: () => setState(() => _selectedDay = cellDate),
                child: Container(
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isSelected ? JpColors.navy : border, width: isSelected ? 2.0 : 1.1),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('$day', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor)),
                      if (rec != null)
                        Text('+${rec.points}', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFF1E8E3E)))
                      else if (isToday)
                        const Text('Hari ini', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: JpColors.orange)),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          // LEGENDA KALENDER
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              _legendDot(const Color(0xFF2E9E49), 'Sudah Check-in'),
              _legendDot(JpColors.orange, 'Hari Ini'),
              _legendDot(Colors.grey, 'Terlewat'),
              _legendDot(const Color(0xFFEAE0D0), 'Mendatang'),
            ],
          ),
          const Divider(height: 18),
          // DETAIL TANGGAL TERPILIH
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFFFFBF2), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF0DFC2))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_fullDays[_selectedDay.weekday - 1]}, ${_selectedDay.day} ${_months[_selectedDay.month - 1]} ${_selectedDay.year}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: JpColors.navy)),
                const SizedBox(height: 3),
                Text('Status: $selStatus', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navy)),
                Text('Urutan dalam minggu: Hari ke-${_selectedDay.weekday} (${_fullDays[_selectedDay.weekday - 1]})', style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
                Text('Status streak minggu tersebut: ${selectedWeekBroken ? "Terputus (reward 10 pts)" : "Sempurna"}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: selectedWeekBroken ? Colors.red[700] : const Color(0xFF1E8E3E))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color c, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: JpColors.navyMuted)),
        ],
      );

  IconData _iconFor(String name) {
    switch (name) {
      case 'mail':
        return Icons.mark_email_read_outlined;
      case 'person':
        return Icons.badge_outlined;
      case 'camera':
        return Icons.camera_alt_outlined;
      case 'group_add':
        return Icons.group_add_outlined;
      case 'card_giftcard':
        return Icons.card_giftcard;
      case 'share':
        return Icons.share_outlined;
      case 'build':
        return Icons.build_outlined;
      case 'store':
        return Icons.storefront_outlined;
      default:
        return Icons.flag_outlined;
    }
  }

  Widget _missionCard(AppDataController ctrl, MissionViewItem item) {
    final m = item.config;
    final statusLabel = item.isClaimed
        ? 'Selesai ✓'
        : (item.isClaimable ? 'Klaim' : 'Detail');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: _whiteCard(r: 16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MissionDetailPage(ctrl: ctrl, missionId: m.missionId))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: const Color(0xFFFFF4DC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF0DFC2))),
                child: Icon(_iconFor(m.icon), color: JpColors.orange, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                    const SizedBox(height: 2),
                    Text(m.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.2, color: JpColors.navyMuted)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: item.progressCurrent / item.progressTarget,
                              minHeight: 6,
                              backgroundColor: const Color(0xFFE5E7EB),
                              valueColor: AlwaysStoppedAnimation<Color>(item.isClaimed || item.isClaimable ? const Color(0xFF2E9E49) : JpColors.orange),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${item.progressCurrent}/${item.progressTarget}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: JpColors.navyMuted)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.stars_rounded, size: 15, color: JpColors.gold),
                    const SizedBox(width: 2),
                    Text('+${m.rewardAmount}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: JpColors.navy)),
                  ]),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: item.isClaimed ? const Color(0xFFE6F6EC) : (item.isClaimable ? const Color(0xFF2E9E49) : JpColors.orange),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: item.isClaimed ? const Color(0xFF1E8E3E) : Colors.white),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
