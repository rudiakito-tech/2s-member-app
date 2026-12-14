import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_config.dart';
import 'auth_page.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'mission_detail_page.dart';

class ProfileSettingsPage extends StatefulWidget {
  final AppDataController ctrl;
  const ProfileSettingsPage({super.key, required this.ctrl});

  @override
  State<ProfileSettingsPage> createState() => _ProfileSettingsPageState();
}

class _ProfileSettingsPageState extends State<ProfileSettingsPage> {
  bool _uploadingAvatar = false;
  bool _verifyingGoogle = false;
  bool _applyingRef = false;

  void _showMsg(String msg, {bool isSuccess = false, bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red[700] : (isSuccess ? const Color(0xFF1E8E3E) : null),
      ),
    );
  }

  Future<void> _changeProfilePhoto(MemberUser u) async {
    setState(() => _uploadingAvatar = true);
    final res = await CloudinaryService.pickAndUpload(context, folder: '2s_member/profiles');
    if (!mounted) return;
    setState(() => _uploadingAvatar = false);
    if (res == null) return;
    if (res.error != null) {
      _showMsg(res.error!, isError: true);
      return;
    }
    if (res.url != null) {
      await widget.ctrl.updateProfilePhoto(res.url!);
      if (!widget.ctrl.isMissionClaimed('perm_profile_photo')) {
        final err = await widget.ctrl.claimMissionV2('perm_profile_photo');
        if (err == null) {
          _showMsg('Foto profil tersimpan! Bonus +20 Member Poin diterima.', isSuccess: true);
          return;
        }
      }
      _showMsg('Foto profil berhasil diperbarui!', isSuccess: true);
    }
  }

  Future<void> _showEditProfileDialog(MemberUser u) async {
    final nameC = TextEditingController(text: u.name);
    final birthC = TextEditingController(text: u.birthDate);
    final cityC = TextEditingController(text: u.city);
    String gender = u.gender.isNotEmpty ? u.gender : 'Laki-laki';
    bool saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Data Profil Pribadi', style: TextStyle(fontWeight: FontWeight.w900)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameC,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: birthC,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'Tanggal Lahir',
                    border: OutlineInputBorder(),
                    suffixIcon: Icon(Icons.calendar_today, size: 18),
                  ),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: u.birthDateParsed ?? DateTime(2000, 1, 1),
                      firstDate: DateTime(1950),
                      lastDate: DateTime.now(),
                    );
                    if (d != null) {
                      setDlg(() => birthC.text = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                    }
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: ['Laki-laki', 'Perempuan'].contains(gender) ? gender : 'Laki-laki',
                  decoration: const InputDecoration(labelText: 'Jenis Kelamin', border: OutlineInputBorder()),
                  items: ['Laki-laki', 'Perempuan'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                  onChanged: (v) => setDlg(() => gender = v ?? 'Laki-laki'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: cityC,
                  decoration: const InputDecoration(labelText: 'Kota / Alamat', border: OutlineInputBorder()),
                ),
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
                      setDlg(() => saving = true);
                      final errSave = await widget.ctrl.updateMemberProfile(
                        name: nameC.text,
                        birthDate: birthC.text,
                        city: cityC.text,
                        gender: gender,
                      );
                      if (errSave != null) {
                        if (ctx.mounted) setDlg(() => saving = false);
                        _showMsg(errSave, isError: true);
                        return;
                      }
                      if (!widget.ctrl.isMissionClaimed('perm_complete_profile')) {
                        await widget.ctrl.claimMissionV2('perm_complete_profile');
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      _showMsg('Data profil berhasil disimpan!', isSuccess: true);
                    },
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showVerifyEmailSheet(MemberUser u) async {
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 14),
              const Text('Verifikasi Email / Gmail', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: JpColors.navy)),
              const SizedBox(height: 6),
              const Text(
                'Tautkan & verifikasi akun Gmail Anda untuk keamanan login serta dapatkan bonus +50 Member Poin.',
                style: TextStyle(fontSize: 12.5, color: JpColors.navyMuted),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 46,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _verifyingGoogle
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          setState(() => _verifyingGoogle = true);
                          final err = await widget.ctrl.verifyEmailWithGoogle();
                          if (!mounted) return;
                          setState(() => _verifyingGoogle = false);
                          if (err != null) {
                            _showMsg(err, isError: true);
                          } else {
                            _showMsg('Akun Gmail berhasil diverifikasi (+50 Poin)!', isSuccess: true);
                          }
                        },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('G', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFDB4437))),
                      SizedBox(width: 8),
                      Text('Verifikasi Cepat dengan Google', style: TextStyle(fontWeight: FontWeight.w700, color: JpColors.navy)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => MissionDetailPage(ctrl: widget.ctrl, missionId: 'perm_verify_email')));
                },
                child: const Text('Atau verifikasi manual lewat Link Email >'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showInputReferralDialog() async {
    final codeC = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Masukkan Kode Referral Teman'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Klaim +50 Member Poin ekstra (1x per akun) dengan memasukkan kode referral teman Anda.', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
            const SizedBox(height: 10),
            TextField(
              controller: codeC,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Kode Referral (contoh: 2S-1234)', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6A1B9A)),
            onPressed: _applyingRef
                ? null
                : () async {
                    final code = codeC.text.trim().toUpperCase();
                    if (code.isEmpty) return;
                    setState(() => _applyingRef = true);
                    final err = await widget.ctrl.claimMissionV2('perm_use_referral', referralCode: code);
                    if (!mounted) return;
                    setState(() => _applyingRef = false);
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (err != null) {
                      _showMsg(err, isError: true);
                    } else {
                      _showMsg('Kode referral $code berhasil dipakai! +50 Member Poin masuk!', isSuccess: true);
                    }
                  },
            child: const Text('Klaim +50 Poin'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text('Anda harus login kembali untuk mengecek nota servis, poin, dan voucher.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.ctrl.logout();
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _openHelpWa(MemberUser u) async {
    final text = 'Halo Admin Bantuan 2S Service HP (Member: ${u.name} - ${u.phone}), saya butuh bantuan terkait pengaturan akun 2S Member.';
    await launchUrl(Uri.parse('https://wa.me/${AppConfig.businessWaNumber}?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 0.7, color: JpColors.navyMuted),
        ),
      );

  Widget _groupCard(List<Widget> children) {
    final items = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(const Divider(height: 1, thickness: 1, indent: 54, endIndent: 14, color: Color(0xFFF3E9D8)));
      }
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF0DFC2), width: 1.2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: items),
    );
  }

  Widget _statusPill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: color)),
      );

  Widget _settingTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: JpColors.navy)),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: JpColors.navyMuted)),
        trailing: trailing ?? const Icon(Icons.chevron_right, size: 19, color: JpColors.navyMuted),
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final u = widget.ctrl.currentUser;
        if (u == null) {
          return Scaffold(
            appBar: AppBar(
              backgroundColor: JpColors.creamLight,
              title: const Text('Pengaturan Akun', style: TextStyle(fontWeight: FontWeight.w900, color: JpColors.navy)),
            ),
            body: const Center(child: Text('Silakan login terlebih dahulu.')),
          );
        }

        final profileOk = LoyaltyEngine.validateProfileCompleteness(
          name: u.name,
          phone: u.phone,
          isWaVerified: u.isWaVerified,
          birthDate: u.birthDateParsed,
          cityOrAddress: u.city,
        ).ok;
        final emailVerified = u.isEmailVerified && u.email.isNotEmpty;

        return Scaffold(
          body: JpBackdrop(
            topFuji: false,
            bottomFuji: true,
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: Colors.white.withValues(alpha: 0.9),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                        const Expanded(
                          child: Text(
                            'Pengaturan Akun',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w900, color: JpColors.navy),
                          ),
                        ),
                        const SizedBox(width: 36),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      children: [
                        _sectionLabel('Profil Pribadi'),
                        _groupCard([
                          _settingTile(
                            icon: Icons.camera_alt_outlined,
                            iconColor: JpColors.orange,
                            title: 'Foto Profil',
                            subtitle: u.photoUrl.isNotEmpty ? 'Foto sudah terpasang • Tap untuk ganti' : 'Belum ada foto • Upload untuk +20 Poin',
                            trailing: _uploadingAvatar
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 15,
                                        backgroundColor: const Color(0xFFFFF4DC),
                                        backgroundImage: u.photoUrl.isNotEmpty ? NetworkImage(u.photoUrl) : null,
                                        child: u.photoUrl.isEmpty ? const Icon(Icons.person, size: 16, color: JpColors.navy) : null,
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.chevron_right, size: 19, color: JpColors.navyMuted),
                                    ],
                                  ),
                            onTap: _uploadingAvatar ? null : () => _changeProfilePhoto(u),
                          ),
                          _settingTile(
                            icon: Icons.badge_outlined,
                            iconColor: const Color(0xFF1E56A0),
                            title: 'Data Diri',
                            subtitle: profileOk ? '${u.name} • ${u.city} • ${u.birthDate}' : 'Lengkapi Nama, Tgl Lahir & Kota (+30 Poin)',
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _statusPill(profileOk ? 'Lengkap' : '+30 Poin', profileOk ? const Color(0xFF1E8E3E) : JpColors.orange),
                                const SizedBox(width: 4),
                                const Icon(Icons.chevron_right, size: 19, color: JpColors.navyMuted),
                              ],
                            ),
                            onTap: () => _showEditProfileDialog(u),
                          ),
                        ]),

                        _sectionLabel('Keamanan & Verifikasi'),
                        _groupCard([
                          _settingTile(
                            icon: Icons.phone_android,
                            iconColor: const Color(0xFF1E8E3E),
                            title: 'Nomor WhatsApp',
                            subtitle: u.phone,
                            trailing: _statusPill(u.isWaVerified ? 'Terverifikasi' : 'Belum', u.isWaVerified ? const Color(0xFF1E8E3E) : Colors.orange),
                          ),
                          _settingTile(
                            icon: Icons.mark_email_read_outlined,
                            iconColor: const Color(0xFFDB4437),
                            title: 'Email / Gmail',
                            subtitle: emailVerified ? u.email : 'Belum ditautkan • Verifikasi untuk +50 Poin',
                            trailing: _verifyingGoogle
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _statusPill(emailVerified ? 'Aktif' : '+50 Poin', emailVerified ? const Color(0xFF1E8E3E) : const Color(0xFFDB4437)),
                                      if (!emailVerified) ...[
                                        const SizedBox(width: 4),
                                        const Icon(Icons.chevron_right, size: 19, color: JpColors.navyMuted),
                                      ],
                                    ],
                                  ),
                            onTap: emailVerified || _verifyingGoogle ? null : () => _showVerifyEmailSheet(u),
                          ),
                          _settingTile(
                            icon: Icons.lock_reset_outlined,
                            iconColor: Colors.indigo,
                            title: 'Ubah / Buat Password',
                            subtitle: 'Verifikasi via WhatsApp untuk mengganti password login',
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AuthPage(ctrl: widget.ctrl, initialTab: 2))),
                          ),
                        ]),

                        _sectionLabel('ID Member & Referral'),
                        _groupCard([
                          _settingTile(
                            icon: Icons.qr_code_outlined,
                            iconColor: const Color(0xFF6A1B9A),
                            title: 'ID & Kode Referral Saya',
                            subtitle: '${u.referralCode} • Tap untuk salin kode',
                            trailing: const Icon(Icons.copy, size: 18, color: Color(0xFF6A1B9A)),
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: u.referralCode));
                              _showMsg('Kode referral ${u.referralCode} disalin!', isSuccess: true);
                            },
                          ),
                          _settingTile(
                            icon: Icons.card_giftcard_outlined,
                            iconColor: Colors.deepPurple,
                            title: 'Kode Referral Pengundang',
                            subtitle: u.referredBy.isNotEmpty ? 'Terhubung dengan: ${u.referredBy}' : 'Belum memasukkan kode teman (+50 Poin)',
                            trailing: u.referredBy.isNotEmpty
                                ? _statusPill('Terhubung', const Color(0xFF1E8E3E))
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _statusPill('+50 Poin', const Color(0xFF6A1B9A)),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.chevron_right, size: 19, color: JpColors.navyMuted),
                                    ],
                                  ),
                            onTap: u.referredBy.isNotEmpty ? null : _showInputReferralDialog,
                          ),
                        ]),

                        _sectionLabel('Lainnya'),
                        _groupCard([
                          _settingTile(
                            icon: Icons.support_agent_outlined,
                            iconColor: const Color(0xFF1E8E3E),
                            title: 'Pusat Bantuan & Aduan',
                            subtitle: 'Hubungi CS 2S Service HP via WhatsApp',
                            onTap: () => _openHelpWa(u),
                          ),
                          _settingTile(
                            icon: Icons.info_outline,
                            iconColor: JpColors.navyMuted,
                            title: 'Tentang Aplikasi',
                            subtitle: '2S Member • Versi Resmi 2S Service HP & Komputer',
                            trailing: const SizedBox.shrink(),
                          ),
                        ]),

                        const SizedBox(height: 18),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.red[700],
                              side: BorderSide(color: Colors.red.shade300, width: 1.3),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: _confirmLogout,
                            icon: const Icon(Icons.logout_rounded, size: 19),
                            label: const Text('Keluar dari Akun', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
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
      },
    );
  }
}
