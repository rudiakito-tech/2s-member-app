import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'cloudinary_service.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';

class AdminAffiliatePage extends StatefulWidget {
  final AppDataController ctrl;
  const AdminAffiliatePage({super.key, required this.ctrl});

  @override
  State<AdminAffiliatePage> createState() => _AdminAffiliatePageState();
}

class _AdminAffiliatePageState extends State<AdminAffiliatePage> {
  String _filter = 'Menunggu'; // 'Semua', 'Menunggu', 'Diproses', 'Selesai', 'Ditolak'

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label berhasil disalin: $text')),
    );
  }

  Future<void> _chatMemberWa(AffiliateWithdrawal w) async {
    final phone = widget.ctrl.normalizePhone(w.userPhone);
    final text = 'Halo Kak ${w.userName}, kami dari Admin 2S Service Handphone mengenai pengajuan penarikan komisi afiliasi ${w.withdrawalNo} sebesar ${widget.ctrl.formatRupiah(w.amount)} ke ${w.paymentMethod} (${w.accountNumber} a.n ${w.accountHolderName}).';
    await launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  }

  Future<void> _showApproveDialog(AffiliateWithdrawal w) async {
    final noteC = TextEditingController(text: 'Transfer berhasil via ${w.paymentMethod}');
    String proofUrl = '';
    bool uploading = false;
    bool processing = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Konfirmasi Transfer (${w.withdrawalNo})'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pastikan Anda sudah mentransfer ${widget.ctrl.formatRupiah(w.amount)} ke rekening/e-wallet berikut:', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${w.paymentMethod}: ${w.accountNumber}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: JpColors.navy)),
                      Text('Atas Nama: ${w.accountHolderName}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JpColors.navyMuted)),
                      Text('Nominal: ${widget.ctrl.formatRupiah(w.amount)}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Color(0xFF1E8E3E))),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteC,
                  decoration: const InputDecoration(labelText: 'Catatan / No. Referensi Transfer', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                if (proofUrl.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(proofUrl, height: 100, width: double.infinity, fit: BoxFit.cover),
                  ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: uploading
                      ? null
                      : () async {
                          setDlg(() => uploading = true);
                          final res = await CloudinaryService.pickAndUpload(ctx, folder: '2s_member/transfers');
                          if (ctx.mounted) {
                            setDlg(() {
                              uploading = false;
                              if (res?.url != null) proofUrl = res!.url!;
                            });
                          }
                        },
                  icon: uploading ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.receipt_long, size: 16),
                  label: Text(proofUrl.isEmpty ? 'Upload Bukti Transfer (Opsional)' : 'Bukti Transfer OK'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E8E3E)),
              onPressed: processing
                  ? null
                  : () async {
                      setDlg(() => processing = true);
                      final err = await widget.ctrl.adminProcessWithdrawal(
                        w,
                        newStatus: 'Selesai',
                        adminNote: noteC.text.trim(),
                        proofPhotoUrl: proofUrl,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(err ?? 'Penarikan ${w.withdrawalNo} berhasil diselesaikan & dicatat!'),
                            backgroundColor: err == null ? const Color(0xFF1E8E3E) : Colors.red,
                          ),
                        );
                      }
                    },
              child: Text(processing ? 'Menyimpan...' : 'Validasi & Selesai'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRejectDialog(AffiliateWithdrawal w) async {
    final reasonC = TextEditingController(text: 'Nomor akun / e-wallet tidak valid');
    bool processing = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Tolak Penarikan (${w.withdrawalNo})'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Saldo ${widget.ctrl.formatRupiah(w.amount)} akan otomatis dikembalikan ke akun member.', style: TextStyle(fontSize: 12, color: JpColors.navyMuted)),
              const SizedBox(height: 10),
              TextField(
                controller: reasonC,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Alasan Penolakan (Wajib)', border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: processing
                  ? null
                  : () async {
                      if (reasonC.text.trim().isEmpty) return;
                      setDlg(() => processing = true);
                      final err = await widget.ctrl.adminProcessWithdrawal(
                        w,
                        newStatus: 'Ditolak',
                        adminNote: reasonC.text.trim(),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(err ?? 'Penarikan ditolak dan saldo dikembalikan ke member.'),
                            backgroundColor: err == null ? Colors.orange[800] : Colors.red,
                          ),
                        );
                      }
                    },
              child: Text(processing ? 'Memproses...' : 'Tolak & Kembalikan Saldo'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final ctrl = widget.ctrl;
        final all = ctrl.allAffiliateWithdrawals;
        final filtered = _filter == 'Semua' ? all : all.where((w) => w.status == _filter).toList();

        final pendingCount = all.where((w) => w.isPending).length;

        return Scaffold(
          backgroundColor: JpColors.creamBg,
          appBar: AppBar(
            backgroundColor: JpColors.creamLight,
            title: const Text('Validasi Penarikan Komisi', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16.5, color: JpColors.navy)),
          ),
          body: Column(
            children: [
              // FILTER TABS
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: ['Menunggu', 'Diproses', 'Selesai', 'Ditolak', 'Semua'].map((st) {
                    final sel = _filter == st;
                    final count = st == 'Semua' ? all.length : all.where((w) => w.status == st).length;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('$st ($count)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: sel ? Colors.white : JpColors.navy)),
                        selected: sel,
                        selectedColor: st == 'Menunggu' && count > 0 ? Colors.deepOrange : JpColors.orange,
                        backgroundColor: Colors.white,
                        onSelected: (_) => setState(() => _filter = st),
                      ),
                    );
                  }).toList(),
                ),
              ),

              if (pendingCount > 0)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: const Color(0xFFFFF4DC), borderRadius: BorderRadius.circular(10), border: Border.all(color: JpColors.gold)),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Colors.deepOrange, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Ada $pendingCount pengajuan penarikan yang menunggu transfer!', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: JpColors.navy)),
                      ),
                    ],
                  ),
                ),

              Expanded(
                child: filtered.isEmpty
                    ? Center(child: Text('Tidak ada pengajuan pada filter "$_filter".', style: const TextStyle(color: JpColors.navyMuted)))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) => _adminWithdrawalCard(filtered[i]),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _adminWithdrawalCard(AffiliateWithdrawal w) {
    Color statusBg = Colors.orange.withValues(alpha: 0.15);
    Color statusFg = Colors.deepOrange;

    if (w.isCompleted) {
      statusBg = const Color(0xFFE6F6EC);
      statusFg = const Color(0xFF1E8E3E);
    } else if (w.isRejected) {
      statusBg = const Color(0xFFFDECEC);
      statusFg = Colors.red;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(w.withdrawalNo, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: JpColors.navy)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(8)),
                  child: Text(w.status, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: statusFg)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(widget.ctrl.formatRupiah(w.amount), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: JpColors.navy)),
            const SizedBox(height: 4),
            Text('Pemohon: ${w.userName} (${w.userPhone})', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF1E56A0))),
            const Divider(height: 16),

            // KOTAK DATA REKENING / E-WALLET DENGAN TOMBOL SALIN
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tujuan Transfer: ${w.paymentMethod}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: JpColors.navy)),
                        const SizedBox(height: 2),
                        SelectableText('No. Rek / HP: ${w.accountNumber}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF6A1B9A))),
                        Text('Atas Nama: ${w.accountHolderName}', style: const TextStyle(fontSize: 12, color: JpColors.navyMuted)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Salin Nomor Rekening / E-Wallet',
                    icon: const Icon(Icons.copy, color: Color(0xFF6A1B9A)),
                    onPressed: () => _copyToClipboard(w.accountNumber, 'Nomor ${w.paymentMethod}'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text('Waktu Diajukan: ${widget.ctrl.formatDateTime(w.createdAt)}', style: const TextStyle(fontSize: 11, color: JpColors.navyMuted)),
            if (w.adminNote.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Catatan Admin: ${w.adminNote}', style: const TextStyle(fontSize: 11.5, color: Colors.black87, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 12),

            // TOMBOL AKSI ADMIN
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                    onPressed: () => _chatMemberWa(w),
                    icon: const Icon(Icons.chat, color: Colors.green, size: 16),
                    label: const Text('Chat WA', style: TextStyle(fontSize: 12)),
                  ),
                ),
                if (w.isPending || w.status == 'Diproses') ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red)),
                      onPressed: () => _showRejectDialog(w),
                      child: const Text('Tolak', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E8E3E)),
                      onPressed: () => _showApproveDialog(w),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Selesai TF', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
