import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'affiliate_page.dart';
import 'auth_page.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'service_history_page.dart';

class MissionDetailPage extends StatefulWidget {
  final AppDataController ctrl;
  final String missionId;
  const MissionDetailPage({super.key, required this.ctrl, required this.missionId});

  @override
  State<MissionDetailPage> createState() => _MissionDetailPageState();
}

class _MissionDetailPageState extends State<MissionDetailPage> {
  bool _busy = false;

  String _fmtDate(DateTime dt) => '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  Future<void> _handleAction(MissionViewItem item) async {
    final ctrl = widget.ctrl;
    if (ctrl.isGuest) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => AuthPage(ctrl: ctrl, initialTab: 0)));
      return;
    }

    final reqType = (item.config.requirements['type'] ?? item.config.missionId).toString();
    if (item.isClaimed) return;

    // Jika syarat sudah terpenuhi -> langsung klaim ke backend
    if (item.isClaimable) {
      setState(() => _busy = true);
      final err = await ctrl.claimMissionV2(item.config.missionId);
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err ?? 'Selamat! +${item.config.rewardAmount} Member Poin diterima!'),
          backgroundColor: err == null ? const Color(0xFF1E8E3E) : Colors.red[700],
        ),
      );
      return;
    }

    // Jika syarat belum terpenuhi -> arahkan sesuai jenis misi
    if (reqType == 'email_verified') {
      await _showEmailVerifyDialog();
    } else if (reqType == 'profile_complete') {
      await _showCompleteProfileDialog();
    } else if (reqType == 'profile_photo') {
      setState(() => _busy = true);
      final res = await CloudinaryService.pickAndUpload(context, folder: '2s_member/profiles');
      if (!mounted) return;
      if (res?.url != null) {
        await ctrl.updateProfilePhoto(res!.url!);
        final err = await ctrl.claimMissionV2(item.config.missionId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Foto tersimpan & +${item.config.rewardAmount} Poin masuk!')));
        }
      } else if (res?.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res!.error!)));
      }
      if (mounted) setState(() => _busy = false);
    } else if (reqType == 'first_referral') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: ctrl)));
    } else if (reqType == 'use_referral') {
      await _showUseReferralDialog();
    } else if (reqType == 'share_app') {
      await SharePlus.instance.share(
        ShareParams(text: 'Yuk pakai aplikasi 2S Member untuk servis HP & komputer, cek garansi, & kumpulkan poin! Kode referral saya: ${ctrl.currentUser?.referralCode ?? ""}'),
      );
      await ctrl.markAppSharedToday();
      if (!mounted) return;
      setState(() => _busy = true);
      final err = await ctrl.claimMissionV2(item.config.missionId);
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Terima kasih telah berbagi! +${item.config.rewardAmount} Poin!')));
    } else if (reqType == 'service_daily') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceHistoryPage(ctrl: ctrl)));
    } else {
      // Event dinamis Admin
      ctrl.markLocalEventCompleted(item.config.missionId);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Aktivitas tercatat! Tekan tombol Klaim sekarang.')));
    }
  }

  Future<void> _showEmailVerifyDialog() async {
    final emailC = TextEditingController();
    final passC = TextEditingController();
    bool sent = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Verifikasi Email (Firebase)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Gunakan Google Sign-In instan atau kirim link verifikasi resmi Firebase Auth.', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      setState(() => _busy = true);
                      final err = await widget.ctrl.verifyEmailWithGoogle();
                      if (!mounted) return;
                      setState(() => _busy = false);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Email Gmail terverifikasi! +50 Poin!')));
                    },
                    icon: const Icon(Icons.g_mobiledata, size: 22),
                    label: const Text('Verifikasi via Google Sign-In'),
                  ),
                ),
                const Divider(height: 20),
                TextField(controller: emailC, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email Gmail', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: passC, obscureText: true, decoration: const InputDecoration(labelText: 'Password Email (min 6)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final res = await widget.ctrl.sendFirebaseEmailVerification(emailC.text, passC.text);
                          if (ctx.mounted) {
                            if (res == 'OK') setDlg(() => sent = true);
                            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(res == 'OK' ? 'Link verifikasi dikirim! Klik di Inbox/Spam lalu cek status.' : (res == 'VERIFIED' ? 'Email terverifikasi! +50 Poin' : res))));
                          }
                        },
                        child: const Text('Kirim Link'),
                      ),
                    ),
                    if (sent) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            final ok = await widget.ctrl.checkEmailVerificationStatus();
                            if (ctx.mounted && ok) Navigator.pop(ctx);
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? 'Email terverifikasi! +50 Poin!' : 'Belum terverifikasi, cek Inbox/Spam.')));
                          },
                          child: const Text('Cek Status'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup'))],
        ),
      ),
    );
  }

  Future<void> _showCompleteProfileDialog() async {
    final u = widget.ctrl.currentUser!;
    final nameC = TextEditingController(text: u.name);
    final birthC = TextEditingController(text: u.birthDate);
    final cityC = TextEditingController(text: u.city);
    String gender = u.gender.isNotEmpty ? u.gender : 'Laki-laki';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Lengkapi Profil (+30 Poin)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Nama Lengkap', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(
                  controller: birthC,
                  readOnly: true,
                  decoration: const InputDecoration(labelText: 'Tanggal Lahir', border: OutlineInputBorder(), suffixIcon: Icon(Icons.calendar_today)),
                  onTap: () async {
                    final d = await showDatePicker(context: ctx, initialDate: u.birthDateParsed ?? DateTime(2000, 1, 1), firstDate: DateTime(1950), lastDate: DateTime.now());
                    if (d != null) setDlg(() => birthC.text = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: gender,
                  decoration: const InputDecoration(labelText: 'Jenis Kelamin', border: OutlineInputBorder()),
                  items: ['Laki-laki', 'Perempuan'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                  onChanged: (v) => setDlg(() => gender = v ?? 'Laki-laki'),
                ),
                const SizedBox(height: 8),
                TextField(controller: cityC, decoration: const InputDecoration(labelText: 'Kota / Alamat', border: OutlineInputBorder())),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                final errSave = await widget.ctrl.updateMemberProfile(name: nameC.text, birthDate: birthC.text, city: cityC.text, gender: gender);
                if (errSave != null) {
                  if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(errSave)));
                  return;
                }
                final errClaim = await widget.ctrl.claimMissionV2('perm_complete_profile');
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errClaim ?? 'Profil lengkap! +30 Member Poin diterima!')));
              },
              child: const Text('Simpan & Klaim'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showUseReferralDialog() async {
    final codeC = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gunakan Kode Referral Teman'),
        content: TextField(controller: codeC, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Kode Referral (contoh: 2S-1234)', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final err = await widget.ctrl.claimMissionV2('perm_use_referral', referralCode: codeC.text.trim().toUpperCase());
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Kode referral berhasil digunakan! +50 Member Poin!')));
            },
            child: const Text('Gunakan & Klaim'),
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
        final item = ctrl.buildMissionViewItems().where((e) => e.config.missionId == widget.missionId).firstOrNull;
        if (item == null) {
          return Scaffold(appBar: AppBar(title: const Text('Detail Misi')), body: const Center(child: Text('Misi tidak ditemukan atau sudah berakhir.')));
        }
        final m = item.config;
        final periodTxt = (m.startAt != null && m.endAt != null)
            ? '${_fmtDate(m.startAt!)} – ${_fmtDate(m.endAt!)}'
            : (m.resetType == 'never' ? 'Permanen (1x per akun)' : 'Reset tiap 00:00 WITA');

        final statusLabel = item.isClaimed ? 'Reward Diterima ✓' : (item.isClaimable ? 'Selesai (Siap Diklaim)' : 'Belum Selesai');
        final btnLabel = item.isClaimed
            ? 'Misi Selesai — Reward Diterima'
            : (item.isClaimable
                ? 'Klaim +${m.rewardAmount} Poin Sekarang'
                : (m.missionId == 'perm_verify_email'
                    ? 'Verifikasi Sekarang'
                    : (m.missionId == 'daily_share_app' ? 'Bagikan Sekarang' : 'Kerjakan Misi Sekarang')));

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
                        const Expanded(child: Text('Detail Misi', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: JpColors.navy))),
                        const SizedBox(width: 36),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      children: [
                        Row(
                          children: [
                            Image.asset('assets/images/mascot_girl.png', height: 95, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const CircleAvatar(radius: 36, backgroundColor: JpColors.gold, child: Icon(Icons.card_giftcard, color: JpColors.navy, size: 32))),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(color: JpColors.gold, borderRadius: BorderRadius.circular(12)),
                                    child: Text(m.category, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: JpColors.navy)),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(m.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
                                  const SizedBox(height: 4),
                                  Text(m.description, style: const TextStyle(fontSize: 12, color: JpColors.navyMuted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: _cardDeco(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Detail Misi', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(color: const Color(0xFFFFF3C4), borderRadius: BorderRadius.circular(14), border: Border.all(color: JpColors.gold)),
                                    child: Text('+${m.rewardAmount} Poin', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: JpColors.navy)),
                                  ),
                                ],
                              ),
                              const Divider(height: 16),
                              _kv('Kategori', m.category),
                              _kv('Syarat', item.instruction),
                              _kv('Periode', periodTxt),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: _cardDeco(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Progress Kamu', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: JpColors.navy)),
                              const SizedBox(height: 8),
                              _kv('Status', statusLabel),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const SizedBox(width: 82, child: Text('Progres', style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted))),
                                  const Text(': ', style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted)),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(
                                        value: item.progressCurrent / item.progressTarget,
                                        minHeight: 8,
                                        backgroundColor: const Color(0xFFE5E7EB),
                                        valueColor: AlwaysStoppedAnimation<Color>(item.isClaimed || item.isClaimable ? const Color(0xFF2E9E49) : JpColors.orange),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text('${item.progressCurrent}/${item.progressTarget}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: _cardDeco(bg: const Color(0xFFFFFBF2)),
                          child: Row(
                            children: [
                              const Icon(Icons.card_giftcard, color: JpColors.orange, size: 32),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Cara Menyelesaikan', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                                    const SizedBox(height: 2),
                                    Text(item.instruction, style: const TextStyle(fontSize: 12, color: JpColors.navyMuted)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        JpOrangeButton(
                          label: btnLabel,
                          icon: item.isClaimed ? Icons.check_circle : Icons.bolt,
                          loading: _busy,
                          onTap: item.isClaimed ? null : () => _handleAction(item),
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
    );
  }

  BoxDecoration _cardDeco({Color? bg}) => BoxDecoration(
        color: (bg ?? Colors.white).withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF0DFC2), width: 1.2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))],
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 82, child: Text(k, style: const TextStyle(fontSize: 12.5, color: JpColors.navyMuted))),
            const Text(': ', style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted)),
            Expanded(child: Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: JpColors.navy))),
          ],
        ),
      );
}
