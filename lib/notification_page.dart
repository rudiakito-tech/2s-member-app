import 'package:flutter/material.dart';
import 'affiliate_page.dart';
import 'checkin_mission_page.dart';
import 'data_store.dart';
import 'jp_theme_widgets.dart';
import 'my_vouchers_page.dart';
import 'point_history_page.dart';
import 'promo_page.dart';
import 'service_detail_page.dart';
import 'service_history_page.dart';

class StoreOrdersPage extends StatelessWidget {
  final AppDataController ctrl;
  const StoreOrdersPage({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final orders = ctrl.storeOrders.where((o) => o.customerPhone == ctrl.currentUser?.phone).toList();
    return Scaffold(
      backgroundColor: JpColors.creamBg,
      appBar: AppBar(
        backgroundColor: JpColors.creamLight,
        title: const Text('Pesanan Store Saya', style: TextStyle(fontWeight: FontWeight.w900, color: JpColors.navy)),
      ),
      body: orders.isEmpty
          ? const Center(child: Text('Belum ada pesanan store.', style: TextStyle(color: JpColors.navyMuted)))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, index) {
                final order = orders[index];
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFFF4DC),
                      child: Icon(Icons.shopping_bag, color: JpColors.orange),
                    ),
                    title: Text('${order.orderNo} • ${order.productName}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text('${ctrl.formatRupiah(order.finalTotal)} • ${order.deliveryType}\n${ctrl.formatDateTime(order.createdAt)}'),
                    isThreeLine: true,
                    trailing: Chip(
                      label: Text(order.status, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800)),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

Future<void> openRemoteNotification(
  BuildContext context,
  AppDataController ctrl,
  Map<String, dynamic> data,
) async {
  final type = (data['type'] ?? '').toString();
  final action = (data['action'] ?? '').toString();

  if (type == 'service_status') {
    final serviceId = (data['serviceId'] ?? '').toString();
    final match = ctrl.services.where((s) => s.id == serviceId).firstOrNull;
    if (match != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceDetailPage(ctrl: ctrl, order: match)));
      return;
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceHistoryPage(ctrl: ctrl)));
    return;
  }
  if (type == 'store_order') {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => StoreOrdersPage(ctrl: ctrl)));
    return;
  }
  if (type == 'affiliate_withdrawal') {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => AffiliatePage(ctrl: ctrl)));
    return;
  }
  if (type == 'voucher') {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => MyVouchersPage(ctrl: ctrl)));
    return;
  }
  if (type == 'loyalty') {
    if (action == 'check_in' || action == 'spin' || action == 'mission') {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInMissionPage(ctrl: ctrl)));
    } else {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => PointHistoryPage(ctrl: ctrl)));
    }
    return;
  }
  if (type == 'promo') {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PromoListPage(ctrl: ctrl)));
  }
}

class NotificationInboxPage extends StatelessWidget {
  final AppDataController ctrl;
  const NotificationInboxPage({super.key, required this.ctrl});

  IconData _iconFor(String type) {
    switch (type) {
      case 'service_status':
        return Icons.build_circle;
      case 'store_order':
        return Icons.shopping_bag;
      case 'affiliate_withdrawal':
        return Icons.account_balance_wallet;
      case 'voucher':
        return Icons.confirmation_number;
      case 'loyalty':
        return Icons.stars;
      default:
        return Icons.campaign;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'service_status':
        return const Color(0xFF246BCE);
      case 'store_order':
        return const Color(0xFF7B1FA2);
      case 'affiliate_withdrawal':
        return const Color(0xFF00897B);
      case 'voucher':
        return const Color(0xFFE65100);
      case 'loyalty':
        return JpColors.gold;
      default:
        return JpColors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final items = ctrl.notifications;
        return Scaffold(
          backgroundColor: JpColors.creamBg,
          appBar: AppBar(
            backgroundColor: JpColors.creamLight,
            title: const Text('Notifikasi', style: TextStyle(fontWeight: FontWeight.w900, color: JpColors.navy)),
            actions: [
              if (items.any((n) => !n.isRead))
                TextButton(
                  onPressed: ctrl.markAllNotificationsRead,
                  child: const Text('Baca semua', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              if (items.isNotEmpty)
                IconButton(
                  tooltip: 'Hapus semua',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Hapus semua notifikasi?'),
                        content: const Text('Riwayat notifikasi di aplikasi akan dihapus.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(_, false), child: const Text('Batal')),
                          FilledButton(onPressed: () => Navigator.pop(_, true), child: const Text('Hapus')),
                        ],
                      ),
                    );
                    if (ok == true) await ctrl.clearNotifications();
                  },
                ),
            ],
          ),
          body: items.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.notifications_none, size: 62, color: JpColors.navyMuted),
                        SizedBox(height: 10),
                        Text('Belum ada notifikasi', style: TextStyle(fontWeight: FontWeight.w800, color: JpColors.navy)),
                        SizedBox(height: 4),
                        Text('Update servis, promo, voucher, dan poin akan tampil di sini.', textAlign: TextAlign.center, style: TextStyle(color: JpColors.navyMuted)),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final color = _colorFor(item.type);
                    return Card(
                      color: item.isRead ? Colors.white : const Color(0xFFFFF8EA),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () async {
                          await ctrl.markNotificationRead(item);
                          if (context.mounted) {
                            await openRemoteNotification(context, ctrl, item.data);
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                backgroundColor: color.withValues(alpha: 0.14),
                                child: Icon(_iconFor(item.type), color: color),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: Text(item.title, style: TextStyle(fontWeight: item.isRead ? FontWeight.w700 : FontWeight.w900, color: JpColors.navy))),
                                        if (!item.isRead) Container(width: 8, height: 8, decoration: const BoxDecoration(color: JpColors.orange, shape: BoxShape.circle)),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(item.body, style: const TextStyle(fontSize: 13, height: 1.35, color: JpColors.navyMuted)),
                                    const SizedBox(height: 7),
                                    Text(
                                      ctrl.formatDateTime(item.createdAt),
                                      style: const TextStyle(fontSize: 10.5, color: JpColors.navyMuted),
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
                ),
        );
      },
    );
  }
}

class AdminSendNotificationPage extends StatefulWidget {
  final AppDataController ctrl;
  const AdminSendNotificationPage({super.key, required this.ctrl});

  @override
  State<AdminSendNotificationPage> createState() => _AdminSendNotificationPageState();
}

class _AdminSendNotificationPageState extends State<AdminSendNotificationPage> {
  final _titleC = TextEditingController();
  final _bodyC = TextEditingController();
  final _phoneC = TextEditingController();
  bool _sendAll = true;
  bool _busy = false;

  @override
  void dispose() {
    _titleC.dispose();
    _bodyC.dispose();
    _phoneC.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _titleC.text.trim();
    final body = _bodyC.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Judul dan isi promo wajib diisi.')));
      return;
    }

    setState(() => _busy = true);
    try {
      if (_sendAll) {
        final res = await widget.ctrl.broadcastPromotion(
          title: title,
          body: body,
          data: {'type': 'promo', 'action': 'open_promo'},
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.ok ? 'Promo terkirim ke ${res.sent} perangkat (${res.saved} member).' : (res.error ?? 'Gagal mengirim promo.'))),
        );
      } else {
        final phone = widget.ctrl.normalizePhone(_phoneC.text);
        if (phone.length < 9) throw Exception('Nomor pelanggan tidak valid.');
        final res = await widget.ctrl.sendPushNotification(
          targetPhone: phone,
          title: title,
          body: body,
          data: {'type': 'promo', 'action': 'open_promo'},
        );
        if (!mounted) return;
        if (res['ok'] == true) {
          final sent = ((res['sent'] ?? 0) as num).toInt();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(sent > 0 ? 'Promo dikirim ke $phone ($sent perangkat).' : 'Notifikasi tersimpan untuk $phone, tetapi tidak ada perangkat aktif yang terdaftar.')),
          );
        } else {
          throw Exception(res['error']?.toString() ?? 'Gagal mengirim promo.');
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: JpColors.creamBg,
      appBar: AppBar(
        backgroundColor: JpColors.creamLight,
        title: const Text('Kirim Notifikasi Promo', style: TextStyle(fontWeight: FontWeight.w900, color: JpColors.navy)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Penerima', style: TextStyle(fontWeight: FontWeight.w900, color: JpColors.navy)),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Semua Member'), icon: Icon(Icons.groups)),
                      ButtonSegment(value: false, label: Text('Per Nomor'), icon: Icon(Icons.person)),
                    ],
                    selected: {_sendAll},
                    onSelectionChanged: _busy ? null : (v) => setState(() => _sendAll = v.first),
                  ),
                  if (!_sendAll) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneC,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Nomor WhatsApp pelanggan',
                        hintText: '08xxxxxxxxxx',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleC,
            decoration: const InputDecoration(labelText: 'Judul Promo', hintText: 'Contoh: Diskon Ganti LCD 20%', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bodyC,
            minLines: 4,
            maxLines: 7,
            decoration: const InputDecoration(labelText: 'Isi Notifikasi', hintText: 'Tulis penawaran, periode, dan cara klaim...', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _busy ? null : _send,
              icon: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send),
              label: Text(_busy ? 'Mengirim...' : 'Kirim Notifikasi'),
            ),
          ),
        ],
      ),
    );
  }
}
