import 'package:flutter/material.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class AdminLoyaltyPage extends StatefulWidget {
  final AppDataController ctrl;
  const AdminLoyaltyPage({super.key, required this.ctrl});

  @override
  State<AdminLoyaltyPage> createState() => _AdminLoyaltyPageState();
}

class _AdminLoyaltyPageState extends State<AdminLoyaltyPage> {
  bool _busy = false;

  Future<void> _seedDefaults() async {
    setState(() => _busy = true);
    final err = await widget.ctrl.seedDefaultLoyaltyConfigs();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'Konfigurasi default Check-in & Misi berhasil disinkronkan ke Firestore!')),
    );
  }

  Future<void> _showMissionEditor({MissionConfig? existing}) async {
    final idC = TextEditingController(text: existing?.missionId ?? 'evt_${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final titleC = TextEditingController(text: existing?.title ?? '');
    final descC = TextEditingController(text: existing?.description ?? '');
    final rewardC = TextEditingController(text: (existing?.rewardAmount ?? 25).toString());
    final sortC = TextEditingController(text: (existing?.sortOrder ?? 10).toString());
    final minSpendC = TextEditingController(text: (existing?.requirements['minSpend'] ?? 50000).toString());

    String missionType = existing?.missionType ?? 'event';
    String category = existing?.category ?? 'Event';
    String resetType = existing?.resetType ?? 'daily';
    String reqType = (existing?.requirements['type'] ?? 'event_visit').toString();
    bool isActive = existing?.isActive ?? true;
    DateTime? startAt = existing?.startAt;
    DateTime? endAt = existing?.endAt;

    String fmt(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Tambah Misi / Event Baru' : 'Edit Misi (${existing.missionId})'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: idC, enabled: existing == null, decoration: const InputDecoration(labelText: 'ID Misi (unik)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: titleC, decoration: const InputDecoration(labelText: 'Judul Misi', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: descC, maxLines: 2, decoration: const InputDecoration(labelText: 'Deskripsi / Instruksi', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: {'permanent', 'daily', 'weekly', 'event', 'special'}.contains(missionType) ? missionType : 'event',
                        decoration: const InputDecoration(labelText: 'Tipe', border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 'event', child: Text('Event')),
                          DropdownMenuItem(value: 'daily', child: Text('Harian')),
                          DropdownMenuItem(value: 'weekly', child: Text('Mingguan')),
                          DropdownMenuItem(value: 'special', child: Text('Spesial')),
                          DropdownMenuItem(value: 'permanent', child: Text('Permanen')),
                        ],
                        onChanged: (v) => setDlg(() {
                          missionType = v ?? 'event';
                          category = const {'permanent': 'Permanen', 'daily': 'Harian', 'weekly': 'Mingguan', 'event': 'Event', 'special': 'Spesial'}[missionType] ?? 'Event';
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: {'never', 'daily', 'weekly', 'monthly', 'custom'}.contains(resetType) ? resetType : 'daily',
                        decoration: const InputDecoration(labelText: 'Reset', border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 'daily', child: Text('Harian (00:00)')),
                          DropdownMenuItem(value: 'weekly', child: Text('Mingguan')),
                          DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
                          DropdownMenuItem(value: 'never', child: Text('Tidak Reset')),
                          DropdownMenuItem(value: 'custom', child: Text('Periode Khusus')),
                        ],
                        onChanged: (v) => setDlg(() => resetType = v ?? 'daily'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: rewardC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Reward (Poin)', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: sortC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Urutan', border: OutlineInputBorder()))),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: {'event_visit', 'use_voucher', 'share_app', 'service_daily', 'email_verified', 'profile_complete', 'profile_photo', 'first_referral', 'use_referral'}.contains(reqType) ? reqType : 'event_visit',
                  decoration: const InputDecoration(labelText: 'Syarat Verifikasi', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'event_visit', child: Text('Aktivitas / Kunjungan Event')),
                    DropdownMenuItem(value: 'use_voucher', child: Text('Transaksi Store Min. Belanja')),
                    DropdownMenuItem(value: 'share_app', child: Text('Bagikan Aplikasi')),
                    DropdownMenuItem(value: 'service_daily', child: Text('Transaksi Service Lunas')),
                    DropdownMenuItem(value: 'email_verified', child: Text('Verifikasi Email Firebase')),
                    DropdownMenuItem(value: 'profile_complete', child: Text('Lengkapi Profil')),
                    DropdownMenuItem(value: 'profile_photo', child: Text('Pasang Foto Profil')),
                    DropdownMenuItem(value: 'first_referral', child: Text('Referral Pertama')),
                    DropdownMenuItem(value: 'use_referral', child: Text('Gunakan Kode Referral')),
                  ],
                  onChanged: (v) => setDlg(() => reqType = v ?? 'event_visit'),
                ),
                if (reqType == 'use_voucher') ...[
                  const SizedBox(height: 8),
                  TextField(controller: minSpendC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Minimal Belanja Store (Rp)', border: OutlineInputBorder())),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final d = await showDatePicker(context: ctx, initialDate: startAt ?? DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime(2030));
                          if (d != null && ctx.mounted) setDlg(() => startAt = DateTime(d.year, d.month, d.day));
                        },
                        child: Text(startAt == null ? 'Mulai: Bebas' : 'Mulai: ${fmt(startAt!)}', style: const TextStyle(fontSize: 11)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final d = await showDatePicker(context: ctx, initialDate: endAt ?? DateTime.now().add(const Duration(days: 30)), firstDate: DateTime(2024), lastDate: DateTime(2030));
                          if (d != null && ctx.mounted) setDlg(() => endAt = DateTime(d.year, d.month, d.day, 23, 59, 59));
                        },
                        child: Text(endAt == null ? 'Akhir: Bebas' : 'Akhir: ${fmt(endAt!)}', style: const TextStyle(fontSize: 11)),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Misi Aktif'), value: isActive, onChanged: (v) => setDlg(() => isActive = v)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                if (titleC.text.trim().isEmpty || idC.text.trim().isEmpty) return;
                final err = await widget.ctrl.upsertMissionConfigAdmin({
                  'missionId': idC.text.trim(),
                  'title': titleC.text.trim(),
                  'description': descC.text.trim(),
                  'missionType': missionType,
                  'category': category,
                  'rewardAmount': int.tryParse(rewardC.text.trim()) ?? 0,
                  'resetType': resetType,
                  'sortOrder': int.tryParse(sortC.text.trim()) ?? 10,
                  'isActive': isActive,
                  'startAt': startAt?.toUtc().toIso8601String(),
                  'endAt': endAt?.toUtc().toIso8601String(),
                  'requirements': {
                    'type': reqType,
                    if (reqType == 'use_voucher') 'minSpend': int.tryParse(minSpendC.text.trim()) ?? 50000,
                  },
                });
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Misi berhasil disimpan!')));
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditCheckInConfigDialog() async {
    final cfg = widget.ctrl.checkInConfig;
    final dayCtrls = List.generate(7, (i) => TextEditingController(text: cfg.weeklyRewards[i].toString()));
    final brokenC = TextEditingController(text: cfg.brokenStreakReward.toString());
    final bonusSrvC = TextEditingController(text: cfg.serviceDailyBonusReward.toString());
    final rupiahC = TextEditingController(text: cfg.rupiahPerPoint.toString());
    const names = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfigurasi Poin Check-in & Service'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ...List.generate(7, (i) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: TextField(controller: dayCtrls[i], keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Reward ${names[i]} (Poin)', border: const OutlineInputBorder())),
                  )),
              const SizedBox(height: 4),
              TextField(controller: brokenC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Reward Jika Streak Terputus', border: OutlineInputBorder())),
              const SizedBox(height: 6),
              TextField(controller: bonusSrvC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bonus Misi Service Harian', border: OutlineInputBorder())),
              const SizedBox(height: 6),
              TextField(controller: rupiahC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nominal Rupiah per 1 Poin Service', border: OutlineInputBorder())),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final next = CheckInConfig(
                weeklyRewards: dayCtrls.map((c) => int.tryParse(c.text.trim()) ?? 10).toList(),
                brokenStreakReward: int.tryParse(brokenC.text.trim()) ?? 10,
                shareDailyReward: cfg.shareDailyReward,
                serviceDailyBonusReward: int.tryParse(bonusSrvC.text.trim()) ?? 10,
                rupiahPerPoint: int.tryParse(rupiahC.text.trim()) ?? 1000,
              );
              final err = await widget.ctrl.updateCheckInConfigAdmin(next);
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Konfigurasi reward diperbarui!')));
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAdjustPointsDialog() async {
    final phoneC = TextEditingController();
    final ptsC = TextEditingController();
    final descC = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Penyesuaian Poin Member (Ledger)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: phoneC, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'No. HP Member (08... / 628...)', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: ptsC, keyboardType: const TextInputType.numberWithOptions(signed: true), decoration: const InputDecoration(labelText: 'Poin (+50 atau -50)', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: descC, decoration: const InputDecoration(labelText: 'Keterangan Audit', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final pts = int.tryParse(ptsC.text.trim()) ?? 0;
              if (phoneC.text.trim().isEmpty || pts == 0) return;
              final err = await widget.ctrl.adjustMemberPointsAdmin(
                targetPhone: phoneC.text,
                points: pts,
                description: descC.text.trim().isEmpty ? 'Penyesuaian Admin' : descC.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Penyesuaian poin dicatat di Ledger!')));
            },
            child: const Text('Proses'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        final cfg = ctrl.checkInConfig;
        final missions = ctrl.missionConfigs.isEmpty ? LoyaltyEngine.defaultMissionConfigs() : ctrl.missionConfigs;

        return Scaffold(
          backgroundColor: JpColors.creamBg,
          appBar: AppBar(
            backgroundColor: JpColors.creamLight,
            title: const Text('Kelola Misi & Check-in', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: JpColors.navy)),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: JpColors.orange,
            foregroundColor: Colors.white,
            onPressed: () => _showMissionEditor(),
            icon: const Icon(Icons.add),
            label: const Text('Tambah Misi / Event'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Konfigurasi Reward Aktif', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: JpColors.navy)),
                      const SizedBox(height: 6),
                      Text('Check-in Sen–Min: ${cfg.weeklyRewards.join(", ")} (Bolong: ${cfg.brokenStreakReward})'),
                      Text('Service: Rp ${cfg.rupiahPerPoint} = 1 Poin • Bonus Harian: +${cfg.serviceDailyBonusReward}'),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(onPressed: _showEditCheckInConfigDialog, icon: const Icon(Icons.tune, size: 17), label: const Text('Ubah Tabel Poin')),
                          OutlinedButton.icon(onPressed: _showAdjustPointsDialog, icon: const Icon(Icons.edit_note, size: 17), label: const Text('Penyesuaian Poin')),
                          FilledButton.icon(
                            onPressed: _busy ? null : _seedDefaults,
                            icon: const Icon(Icons.cloud_sync, size: 17),
                            label: Text(_busy ? 'Sinkron...' : 'Sinkron Default'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text('Daftar Misi (${missions.length})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: JpColors.navy)),
              const SizedBox(height: 8),
              ...missions.map((m) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(m.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${m.category} • +${m.rewardAmount} pts • Reset: ${m.resetType}\n${m.description}', maxLines: 2, overflow: TextOverflow.ellipsis),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: m.isActive,
                            onChanged: (v) => ctrl.upsertMissionConfigAdmin({
                              'missionId': m.missionId,
                              'title': m.title,
                              'description': m.description,
                              'missionType': m.missionType,
                              'category': m.category,
                              'rewardAmount': m.rewardAmount,
                              'resetType': m.resetType,
                              'sortOrder': m.sortOrder,
                              'isActive': v,
                              'requirements': m.requirements,
                            }),
                          ),
                          IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showMissionEditor(existing: m)),
                        ],
                      ),
                    ),
                  )),
            ],
          ),
        );
      },
    );
  }
}
