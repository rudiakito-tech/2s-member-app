import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'affiliate_wallet_page.dart';
import 'auth_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class AffiliatePage extends StatefulWidget {
  final AppDataController ctrl;
  const AffiliatePage({super.key, required this.ctrl});

  @override
  State<AffiliatePage> createState() => _AffiliatePageState();
}

class _AffiliatePageState extends State<AffiliatePage> {
  int _totalReferral = 0;
  int _successReferral = 0;
  int _totalCommission = 0;
  bool _loadingStats = true;
  bool _applyingRef = false;
  final _refInputC = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  @override
  void dispose() {
    _refInputC.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    final stats = await widget.ctrl.fetchAffiliateStats();
    if (!mounted) return;
    setState(() {
      _totalReferral = stats['total'] ?? 0;
      _successReferral = stats['success'] ?? 0;
      _totalCommission = stats['commission'] ?? 0;
      _loadingStats = false;
    });
  }

  String get _refCode => widget.ctrl.currentUser?.referralCode ?? 'MASUK-DULU';
  String get _refLink => 'https://2s-member-app.vercel.app/api/ref?code=$_refCode';

  void _requireLogin() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => AuthPage(ctrl: widget.ctrl, initialTab: 0)));
  }

  void _copyText(String text, String label) {
    if (widget.ctrl.isGuest) return _requireLogin();
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label disalin: $text')));
  }

  Future<void> _shareToWhatsapp() async {
    if (widget.ctrl.isGuest) return _requireLogin();
    final msg = 'Yuk gabung jadi member *2S Service Handphone*! Pakai kode referral aku: *$_refCode* (atau buka $_refLink) untuk langsung dapat bonus poin ekstra saat daftar!';
    await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  Future<void> _submitFriendReferralCode() async {
    if (widget.ctrl.isGuest) return _requireLogin();
    final code = _refInputC.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() => _applyingRef = true);
    final err = await widget.ctrl.claimMissionV2('perm_use_referral', referralCode: code);
    if (!mounted) return;
    setState(() => _applyingRef = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Kode referral $code berhasil dipakai! +50 Member Poin masuk!'),
        backgroundColor: err == null ? const Color(0xFF1E8E3E) : Colors.red[700],
      ),
    );
    if (err == null) _refInputC.clear();
  }

  void _openWalletPage() {
    if (widget.ctrl.isGuest) return _requireLogin();
    Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliateWalletPage(ctrl: widget.ctrl)));
  }

  void _showQrReferralDialog() {
    if (widget.ctrl.isGuest) return _requireLogin();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('QR Referral Saya', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: JpColors.navy)),
              const SizedBox(height: 6),
              const Text('Minta teman scan QR ini atau catat kode referral Anda', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: JpColors.gold, width: 2)),
                child: QrImageView(data: _refLink, version: QrVersions.auto, size: 190, backgroundColor: Colors.white),
              ),
              const SizedBox(height: 10),
              Text(_refCode, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF6A1B9A))),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup'))),
            ],
          ),
        ),
      ),
    );
  }

  BoxDecoration _creamCard({double r = 16}) => BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: const Color(0xFFF0DFC2), width: 1.2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 3))],
      );

  @override
  Widget build(BuildContext context) {
    final u = widget.ctrl.currentUser;
    final canClaimFirstRef = u != null && _successReferral > 0 && !widget.ctrl.isMissionClaimed('perm_first_referral');

    return Scaffold(
      body: JpBackdrop(
        topFuji: true,
        bottomFuji: true,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white.withValues(alpha: 0.9),
                    child: IconButton(padding: EdgeInsets.zero, icon: const Icon(Icons.arrow_back_ios_new, size: 16, color: JpColors.navy), onPressed: () => Navigator.pop(context)),
                  ),
                  const TwoSMemberLogo(scale: 0.65),
                  const SizedBox(width: 36),
                ],
              ),
              const SizedBox(height: 4),
              const Text('Program Afiliasi', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: JpColors.navy)),
              const SizedBox(height: 2),
              RichText(
                textAlign: TextAlign.center,
                text: const TextSpan(
                  style: TextStyle(fontSize: 12.5, color: JpColors.navy),
                  children: [
                    TextSpan(text: 'Ajak Teman, Dapatkan Komisi '),
                    TextSpan(text: '10%', style: TextStyle(color: Color(0xFFD32F2F), fontWeight: FontWeight.w900)),
                    TextSpan(text: ' dari Setiap Transaksi!'),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Center(
                      child: Image.asset(
                        'assets/images/mascot_boy.png',
                        height: 98,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFFF8F00)]),
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: const Icon(Icons.emoji_people_rounded, size: 48, color: JpColors.navy),
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: _commissionVectorBadge()),
                ],
              ),
              const SizedBox(height: 10),

              if (canClaimFirstRef) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFE6F6EC), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF2E9E49), width: 1.4)),
                  child: Row(
                    children: [
                      const Icon(Icons.emoji_events, color: Color(0xFF1E8E3E), size: 28),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('Misi Ajak Teman Pertama Selesai! Klaim bonus +100 Member Poin sekarang.', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: JpColors.navy))),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E8E3E)),
                        onPressed: () async {
                          final err = await widget.ctrl.claimMissionV2('perm_first_referral');
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? '+100 Poin Ajak Teman Pertama diterima!')));
                        },
                        child: const Text('Klaim'),
                      ),
                    ],
                  ),
                ),
              ],

              // KARTU SUMMARY KOMISI & PENARIKAN (TAP UNTUK BUKA DOMPET / WITHDRAWAL)
              Container(
                padding: const EdgeInsets.all(6),
                decoration: _creamCard(r: 18),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: GestureDetector(
                        onTap: _openWalletPage,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: const LinearGradient(colors: [Color(0xFF7B1FA2), Color(0xFFAD1457)]),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.account_balance_wallet_rounded, color: JpColors.gold, size: 28),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Total Penghasilan >', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
                                    Text(
                                      _loadingStats ? '...' : widget.ctrl.formatRupiah(_totalCommission),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14.5),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right, color: Colors.white70, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                    _statMiniCol(Icons.group, const Color(0xFF6A1B9A), '$_totalReferral', 'Total\nReferral'),
                    _statMiniCol(Icons.check_circle, const Color(0xFF2E7D32), '$_successReferral', 'Referral\nBerhasil'),
                    _statMiniCol(Icons.monetization_on, JpColors.gold, widget.ctrl.formatRupiah(_totalCommission), 'Komisi\nDiterima'),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // TOMBOL TARIK SALDO KE EWALLET / BANK
              SizedBox(
                width: double.infinity,
                height: 42,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFF7B1FA2), width: 1.3),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _openWalletPage,
                  icon: const Icon(Icons.payments_rounded, color: Color(0xFF7B1FA2), size: 18),
                  label: const Text('Buka Dompet & Tarik Saldo (DANA, GoPay, Bank) >', style: TextStyle(color: Color(0xFF7B1FA2), fontWeight: FontWeight.w900, fontSize: 12)),
                ),
              ),
              const SizedBox(height: 10),

              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 13,
                      child: Column(
                        children: [
                          _copyBoxCard(title: 'Kode Referral Saya', value: _refCode, dashed: true, onCopy: () => _copyText(_refCode, 'Kode Referral')),
                          const SizedBox(height: 8),
                          _copyBoxCard(title: 'Link Referral Saya', value: _refLink, dashed: false, onCopy: () => _copyText(_refLink, 'Link Referral')),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 7,
                      child: Column(
                        children: [
                          Expanded(child: _sideActionTile(icon: Icons.qr_code_2_rounded, iconColor: const Color(0xFF6A1B9A), title: 'QR Referral', sub: 'Bagikan QR', onTap: _showQrReferralDialog)),
                          const SizedBox(height: 8),
                          Expanded(child: _sideActionTile(icon: Icons.share_rounded, iconColor: const Color(0xFF6A1B9A), title: 'Bagikan', sub: 'ke Teman', onTap: _shareToWhatsapp)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // MASUKKAN KODE REFERRAL TEMAN
              Container(
                padding: const EdgeInsets.all(12),
                decoration: _creamCard(r: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHeader(Icons.card_giftcard, 'Gunakan Kode Referral Teman (+50 Poin)'),
                    const SizedBox(height: 8),
                    if (u != null && u.referredBy.isNotEmpty)
                      Text('✅ Akun Anda sudah terhubung dengan kode referral: ${u.referredBy}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF1E8E3E)))
                    else
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _refInputC,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(hintText: 'Masukkan kode (mis: 2S-1234)', isDense: true, border: OutlineInputBorder()),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6A1B9A)),
                            onPressed: _applyingRef ? null : _submitFriendReferralCode,
                            child: Text(_applyingRef ? '...' : 'Klaim +50'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: _creamCard(r: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.card_giftcard_rounded, color: Color(0xFFE53935), size: 28),
                        SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Estimasi Pendapatan', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                              Text('Ilustrasi potensi komisi berdasarkan jumlah teman yang bertransaksi', style: TextStyle(fontSize: 10, color: JpColors.navyMuted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _estimateBox('10 Teman', '± Rp100.000'),
                        const SizedBox(width: 6),
                        _estimateBox('50 Teman', '± Rp500.000'),
                        const SizedBox(width: 6),
                        _estimateBox('100 Teman', '± Rp1.000.000'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: _creamCard(r: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHeader(Icons.workspace_premium, 'Keuntungan Program Afiliasi'),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _benefitCol(Icons.monetization_on_rounded, JpColors.gold, 'Komisi 10%', 'Dari setiap transaksi member baru'),
                        _benefitCol(Icons.confirmation_number_rounded, const Color(0xFFE91E63), 'Tanpa Modal', 'Cukup bagikan kode atau link Anda'),
                        _benefitCol(Icons.trending_up_rounded, const Color(0xFFFF5722), 'Pendapatan\nBertambah', 'Semakin banyak teman, makin besar komisi'),
                        _benefitCol(Icons.redeem_rounded, const Color(0xFFFF9800), 'Bonus &\nEvent', 'Bonus tambahan di event promosi'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: _creamCard(r: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionHeader(Icons.assignment_turned_in_rounded, 'Cara Kerja Afiliasi'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _stepCol('1', Icons.share, const Color(0xFF1976D2), 'Bagikan\nKode/Link Referral'),
                        const Icon(Icons.chevron_right, color: JpColors.navyMuted, size: 18),
                        _stepCol('2', Icons.person_add_alt_1_rounded, const Color(0xFF5E35B1), 'Teman Download,\nDaftar & Transaksi'),
                        const Icon(Icons.chevron_right, color: JpColors.navyMuted, size: 18),
                        _stepCol('3', Icons.savings_rounded, JpColors.gold, 'Dapatkan Komisi\n10% Otomatis'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              GestureDetector(
                onTap: _shareToWhatsapp,
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: const LinearGradient(colors: [Color(0xFF7B1FA2), Color(0xFF4A148C)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                    boxShadow: [BoxShadow(color: const Color(0xFF6A1B9A).withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 5))],
                    border: Border.all(color: const Color(0xFFCE93D8), width: 1),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.send_rounded, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text('Ajak Teman Sekarang', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _commissionVectorBadge() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF880E4F), Color(0xFFC2185B)]),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: JpColors.gold, width: 2.5),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: const Column(
          children: [
            Icon(Icons.workspace_premium, color: JpColors.gold, size: 22),
            Text('Komisi Referral', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
            Text('10%', style: TextStyle(color: Color(0xFFFFE082), fontSize: 28, fontWeight: FontWeight.w900, height: 1.05)),
          ],
        ),
      );

  Widget _statMiniCol(IconData icon, Color c, String val, String label) => Expanded(
        flex: 3,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            children: [
              Icon(icon, color: c, size: 17),
              const SizedBox(height: 2),
              Text(val, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: JpColors.navy)),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9, color: JpColors.navyMuted, height: 1.1)),
            ],
          ),
        ),
      );

  Widget _copyBoxCard({required String title, required String value, required bool dashed, required VoidCallback onCopy}) => Container(
        padding: const EdgeInsets.all(10),
        decoration: _creamCard(r: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const CircleAvatar(radius: 10, backgroundColor: Color(0xFF6A1B9A), child: Icon(Icons.link, color: Colors.white, size: 12)),
              const SizedBox(width: 6),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: JpColors.navy)),
            ]),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                    decoration: BoxDecoration(color: const Color(0xFFFFFBF2), borderRadius: BorderRadius.circular(10), border: Border.all(color: dashed ? const Color(0xFFD7B889) : const Color(0xFFE6D5B8))),
                    child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: dashed ? TextAlign.center : TextAlign.left, style: TextStyle(fontWeight: FontWeight.w800, fontSize: dashed ? 13 : 11, color: JpColors.navy)),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: onCopy,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFC107), Color(0xFFFF8F00)]), borderRadius: BorderRadius.circular(10)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.copy, size: 13, color: JpColors.navy), SizedBox(width: 3), Text('Salin', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, color: JpColors.navy))]),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _sideActionTile({required IconData icon, required Color iconColor, required String title, required String sub, required VoidCallback onTap}) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: _creamCard(r: 14),
          child: Row(
            children: [
              Icon(icon, color: iconColor, size: 24),
              const SizedBox(width: 6),
              Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: JpColors.navy)), Text(sub, style: const TextStyle(fontSize: 10, color: JpColors.navyMuted))])),
              const Icon(Icons.chevron_right, size: 16, color: JpColors.navyMuted),
            ],
          ),
        ),
      );

  Widget _estimateBox(String people, String money) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF0DFC2))),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.group, size: 12, color: Color(0xFF6A1B9A)), const SizedBox(width: 3), Text(people, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: JpColors.navy))]),
            const SizedBox(height: 3),
            Text(money, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFFD32F2F))),
          ]),
        ),
      );

  Widget _sectionHeader(IconData icon, String title) => Row(children: [CircleAvatar(radius: 11, backgroundColor: const Color(0xFF6A1B9A), child: Icon(icon, color: Colors.white, size: 13)), const SizedBox(width: 8), Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)))]);

  Widget _benefitCol(IconData icon, Color c, String title, String sub) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(children: [
            Icon(icon, color: c, size: 26),
            const SizedBox(height: 4),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: JpColors.navy, height: 1.15)),
            const SizedBox(height: 3),
            Text(sub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 8.8, color: JpColors.navyMuted, height: 1.2)),
          ]),
        ),
      );

  Widget _stepCol(String num, IconData icon, Color c, String label) => Expanded(
        child: Column(children: [
          CircleAvatar(radius: 9, backgroundColor: JpColors.gold, child: Text(num, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white))),
          const SizedBox(height: 4),
          Icon(icon, color: c, size: 24),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: JpColors.navy, height: 1.2)),
        ]),
      );
}
