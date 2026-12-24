import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'app_config.dart';
import 'fcm_notification_service.dart';
import 'loyalty_api_service.dart';
import 'loyalty_engine.dart';
import 'loyalty_models.dart';
import 'models.dart';
export 'models.dart';
export 'loyalty_models.dart';
export 'loyalty_engine.dart';

class AppDataController extends ChangeNotifier {
  static const List<String> serviceStages = ['Diterima', 'Dicek', 'Diperbaiki', 'Selesai', 'Diambil', 'Dibatalkan'];

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  SplashConfig splashConfig = const SplashConfig();
  HomeHeaderConfig homeHeaderConfig = const HomeHeaderConfig();
  CheckInConfig checkInConfig = const CheckInConfig();
  MemberUser? currentUser;
  bool isInitialized = false;
  int extraStoreDiscount = 0;

  bool _googleReady = false, _seededProducts = false, _seededPromos = false, _seededBranches = false, _seededVouchers = false;
  String? pendingGoogleEmail, pendingGoogleName, pendingRegisterPhotoUrl, verifiedResetPhone, _sessionToken;
  DateTime? _serverUtcAtSync, _deviceUtcAtSync;
  String _sharedAppTodayKey = '';
  bool _hasVerifiedReferralFriend = false;
  final Set<String> _completedLocalEventIds = {};

  StreamSubscription<DocumentSnapshot>? _otpSub, _splashSub, _homeHeaderSub, _userDocSub, _checkInCfgSub;
  StreamSubscription<QuerySnapshot>? _srvSub, _prodSub, _vouchSub, _eventVouchSub, _ordSub, _promoSub, _custSub, _ledgerSub, _checkInsSub, _missionCfgSub, _missionClaimSub, _pointTxSub, _refFriendSub, _branchSub, _withdrawSub, _myVouchersSub, _notificationsSub;

  List<PromoBannerItem> promos = [];
  List<BranchItem> branches = [];
  List<ServiceOrder> services = [];
  List<StoreProduct> products = [];
  List<VoucherItem> vouchers = [];
  List<EventVoucher> eventVouchers = [];
  List<UserVoucher> myUserVouchers = [];
  List<StoreOrder> storeOrders = [];
  List<PointHistory> pointHistories = [];
  List<PointTransaction> pointTransactions = [];
  List<Map<String, dynamic>> leaderboard = [];
  List<MemberUser> allCustomers = [];
  List<CashLedgerItem> cashLedgers = [];
  List<AffiliateWithdrawal> allAffiliateWithdrawals = [];
  List<AppNotificationItem> notifications = [];
  Map<String, CheckInRecord> checkInRecords = {};
  List<MissionConfig> missionConfigs = [];
  Map<String, DateTime> missionClaims = {};

  bool get isGuest => currentUser == null;
  bool get canUseAdmin => !isGuest && AppConfig.adminWaNumbers.contains(currentUser!.phone);
  bool get isAdminMode => canUseAdmin;
  bool get hasTrustedSession => _sessionToken != null && _sessionToken!.isNotEmpty;

  List<AffiliateWithdrawal> get myAffiliateWithdrawals => allAffiliateWithdrawals.where((w) => w.userId == currentUser?.phone).toList();
  int get pendingWithdrawalsCount => allAffiliateWithdrawals.where((w) => w.isPending).length;
  List<PointTransaction> get myAffiliateCommissionTransactions => pointTransactions.where((t) => t.source == 'referral' || t.description.startsWith('Komisi Affiliate') || t.referenceId.startsWith('perm_first_referral')).toList();

  int get effectiveAffiliateBalance {
    if (currentUser == null) return 0;
    int totalEarned = currentUser!.affiliateBalance;
    for (final t in myAffiliateCommissionTransactions) {
      totalEarned += (t.points * 100);
    }
    int usedOrPending = 0;
    for (final w in myAffiliateWithdrawals) {
      if (w.status != 'Ditolak') {
        usedOrPending += w.amount;
      }
    }
    final bal = totalEarned - usedOrPending;
    return bal < 0 ? 0 : bal;
  }

  DateTime get currentServerUtc {
    if (_serverUtcAtSync != null && _deviceUtcAtSync != null) {
      return _serverUtcAtSync!.add(DateTime.now().toUtc().difference(_deviceUtcAtSync!));
    }
    return DateTime.now().toUtc();
  }

  String get currentWitaDateKey => LoyaltyEngine.dateKeyForServerTime(currentServerUtc);
  String get currentWitaWeekKey => LoyaltyEngine.weekKeyForServerTime(currentServerUtc);

  Future<void> syncServerTime() async {
    final res = await LoyaltyApiService.fetchServerTimeAndConfig();
    if (res['ok'] == true && res['serverTimeUtc'] != null) {
      _serverUtcAtSync = DateTime.tryParse(res['serverTimeUtc'].toString())?.toUtc();
      _deviceUtcAtSync = DateTime.now().toUtc();
      if (res['checkInConfig'] is Map<String, dynamic>) {
        checkInConfig = CheckInConfig.fromMap(res['checkInConfig'] as Map<String, dynamic>);
      }
      notifyListeners();
    }
  }

  int servicePaidAmount(ServiceOrder s) {
    if (s.status == 'Dibatalkan') return 0;
    if (s.paymentStatus == 'Lunas') return s.totalCost < 0 ? 0 : s.totalCost;
    if (s.paymentStatus == 'Belum Bayar') return 0;
    return s.paidAmount < 0 ? 0 : s.paidAmount;
  }

  bool isNonCashPayment(String method) {
    final m = method.toLowerCase();
    return m.contains('transfer') || m.contains('qris') || m.contains('bank') || m.contains('seabank');
  }

  int get totalCashInFromCustomers => services.where((s) => !isNonCashPayment(s.paymentMethod)).fold(0, (sum, s) => sum + servicePaidAmount(s));
  int get totalNonCashInFromCustomers => services.where((s) => isNonCashPayment(s.paymentMethod)).fold(0, (sum, s) => sum + servicePaidAmount(s));
  int get totalServiceRevenueAll => totalCashInFromCustomers + totalNonCashInFromCustomers;
  int get totalSparepartFromCash => services.where((s) => s.sparepartSource == 'Kas Toko').fold(0, (sum, s) => sum + s.sparepartCost);
  int get totalSparepartFromOwner => services.where((s) => s.sparepartSource == 'TF dari Owner').fold(0, (sum, s) => sum + s.sparepartCost);
  int get totalLedgerIn => cashLedgers.where((l) => l.type == 'IN').fold(0, (sum, l) => sum + l.amount);
  int get totalLedgerOut => cashLedgers.where((l) => l.type == 'OUT').fold(0, (sum, l) => sum + l.amount);
  int get totalOwnerCashIn => cashLedgers.where((l) => l.type == 'OWNER').fold(0, (sum, l) => sum + l.amount);
  int get totalSetorToOwner => cashLedgers.where((l) => l.type == 'SETOR').fold(0, (sum, l) => sum + l.amount);
  int get netStoreCash => (totalCashInFromCustomers + totalLedgerIn + totalOwnerCashIn) - (totalSparepartFromCash + totalLedgerOut + totalSetorToOwner);

  Map<String, int> calculateFinancialSummary({DateTime? startDate, DateTime? endDate}) {
    final DateTime? start = startDate != null ? DateTime(startDate.year, startDate.month, startDate.day) : null;
    final DateTime? endExcl = endDate != null ? DateTime(endDate.year, endDate.month, endDate.day).add(const Duration(days: 1)) : null;
    bool inRange(DateTime dt) {
      if (start != null && dt.isBefore(start)) return false;
      if (endExcl != null && !dt.isBefore(endExcl)) return false;
      return true;
    }

    int srvCashIn = 0, srvNonCashIn = 0, spCash = 0, spOwner = 0;
    for (final s in services) {
      if (!inRange(s.createdAt)) continue;
      final paid = servicePaidAmount(s);
      if (isNonCashPayment(s.paymentMethod)) srvNonCashIn += paid;
      else srvCashIn += paid;
      if (s.sparepartSource == 'Kas Toko') spCash += s.sparepartCost;
      else if (s.sparepartSource == 'TF dari Owner') spOwner += s.sparepartCost;
      else if (s.sparepartCost > 0) spCash += s.sparepartCost;
    }

    int ledIn = 0, ledOut = 0, ledOwner = 0, ledSetor = 0;
    for (final l in cashLedgers) {
      if (!inRange(l.createdAt)) continue;
      if (l.type == 'IN') ledIn += l.amount;
      else if (l.type == 'OUT') ledOut += l.amount;
      else if (l.type == 'OWNER') ledOwner += l.amount;
      else if (l.type == 'SETOR') ledSetor += l.amount;
    }

    final grossIncome = srvCashIn + srvNonCashIn + ledIn;
    final totalExpense = spCash + spOwner + ledOut;
    final netProfit = grossIncome - totalExpense;
    final cashInDrawer = srvCashIn + ledIn + ledOwner;
    final cashOutDrawer = spCash + ledOut + ledSetor;
    return {
      'srvCashIn': srvCashIn, 'srvNonCashIn': srvNonCashIn, 'ledIn': ledIn, 'grossIncome': grossIncome,
      'spCash': spCash, 'spOwner': spOwner, 'ledOut': ledOut, 'totalExpense': totalExpense, 'netProfit': netProfit,
      'ledOwner': ledOwner, 'ledSetor': ledSetor, 'cashInDrawer': cashInDrawer, 'cashOutDrawer': cashOutDrawer,
      'cashDrawerDelta': cashInDrawer - cashOutDrawer,
    };
  }

  String normalizeStage(String raw) {
    if (serviceStages.contains(raw)) return raw;
    if (raw == 'Batal') return 'Dibatalkan';
    if (raw == 'Dikerjakan') return 'Diperbaiki';
    return 'Diterima';
  }

  String get todayKey => currentWitaDateKey;
  String normalizePhone(String p) {
    var d = p.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('0')) d = '62${d.substring(1)}';
    return d;
  }

  String _hashPassword(String phone, String password) => sha256.convert(utf8.encode('2S_HP_SALT_${phone}_$password')).toString();

  String formatRupiah(int value) {
    final s = value.abs().toString(), buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return '${value < 0 ? "-" : ""}Rp $buf';
  }

  String formatDateTime(DateTime dt) {
    final w = LoyaltyEngine.toWitaClock(dt);
    return '${w.day.toString().padLeft(2, '0')}/${w.month.toString().padLeft(2, '0')}/${w.year} • ${w.hour.toString().padLeft(2, '0')}:${w.minute.toString().padLeft(2, '0')}';
  }

  String buildWaOtpMessage(String code) =>
      '*Konfirmasi Akun 2S Member*\n\n'
      'Pesan ini digunakan untuk mengonfirmasi kepemilikan nomor WhatsApp akun Anda. '
      'Setelah mengirim pesan ini, silakan klik link di bawah untuk kembali ke aplikasi *2S Member*.\n\n'
      'Kode Verifikasi: *$code*\n\n'
      'Klik di sini untuk kembali ke aplikasi:\n'
      'https://2s-member-app.vercel.app/api/open';

  List<MemberUser> searchCustomersRealtime(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return allCustomers.where((m) => !m.id.startsWith('TEMP-')).take(25).toList();
    final digits = rawQuery.replaceAll(RegExp(r'\D'), '');
    final altDigits = digits.startsWith('0') && digits.length > 1 ? '62${digits.substring(1)}' : digits;
    return allCustomers.where((m) {
      if (m.id.startsWith('TEMP-')) return false;
      if (digits.isNotEmpty && (m.phone.contains(digits) || m.phone.contains(altDigits))) return true;
      return m.name.toLowerCase().contains(q);
    }).take(25).toList();
  }

  Future<String> checkPhoneAccountStatus(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.contains('@')) return 'email';
    final phone = normalizePhone(trimmed);
    if (phone.length < 10) return 'incomplete';
    try {
      final doc = await _db.collection('users').doc(phone).get();
      if (!doc.exists) return 'not_found';
      return (doc.data()?['passwordHash'] ?? '').toString().isNotEmpty ? 'has_password' : 'no_password';
    } catch (_) {
      return 'error';
    }
  }

  Future<Map<String, int>> fetchAffiliateStats() async {
    if (currentUser == null) return {'total': 0, 'success': 0, 'commission': 0};
    try {
      final refSnap = await _db.collection('users').where('referredBy', isEqualTo: currentUser!.referralCode).get();
      final total = refSnap.docs.length;
      final success = refSnap.docs.where((d) => (d.data()['isWaVerified'] ?? false) == true).length;
      _hasVerifiedReferralFriend = success > 0;
      int commissionPts = 0;
      for (final t in myAffiliateCommissionTransactions) {
        commissionPts += t.points;
      }
      return {'total': total, 'success': success, 'commission': (commissionPts * 100) + currentUser!.affiliateBalance};
    } catch (_) {
      return {'total': 0, 'success': 0, 'commission': 0};
    }
  }

  Future<void> initSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedSplash = prefs.getString('2s_splash_config');
      if (cachedSplash != null && cachedSplash.isNotEmpty) {
        splashConfig = SplashConfig.fromMap(jsonDecode(cachedSplash) as Map<String, dynamic>);
      }
      final cachedHeader = prefs.getString('2s_home_header_config');
      if (cachedHeader != null && cachedHeader.isNotEmpty) {
        homeHeaderConfig = HomeHeaderConfig.fromMap(jsonDecode(cachedHeader) as Map<String, dynamic>);
      }
      notifyListeners();
      _sessionToken = prefs.getString('2s_session_token');
      _sharedAppTodayKey = prefs.getString('2s_shared_app_date') ?? '';
      await syncServerTime();
      _listenSplashConfig();
      _listenHomeHeaderConfig();
      _listenCheckInConfig();
      _listenMissionConfigs();
      _listenBranches();
      _listenAffiliateWithdrawals();
      _listenPromos();
      _listenStoreCatalog();
      await _loadLeaderboard();
      final savedPhone = prefs.getString('2s_logged_phone');
      if (savedPhone != null && savedPhone.isNotEmpty) {
        final doc = await _db.collection('users').doc(savedPhone).get();
        if (doc.exists) await _applyLoggedInUser(savedPhone, doc.data()!);
      }
    } catch (_) {}
    isInitialized = true;
    notifyListeners();
  }

  void _listenAffiliateWithdrawals() {
    _withdrawSub?.cancel();
    _withdrawSub = _db.collection('affiliate_withdrawals').orderBy('createdAt', descending: true).snapshots().listen((snap) {
      allAffiliateWithdrawals = snap.docs.map((doc) {
        final d = doc.data();
        return AffiliateWithdrawal(
          id: doc.id,
          withdrawalNo: (d['withdrawalNo'] ?? doc.id).toString(),
          userId: (d['userId'] ?? '').toString(),
          userName: (d['userName'] ?? '').toString(),
          userPhone: (d['userPhone'] ?? '').toString(),
          amount: ((d['amount'] ?? 0) as num).toInt(),
          paymentMethod: (d['paymentMethod'] ?? 'DANA').toString(),
          accountNumber: (d['accountNumber'] ?? '').toString(),
          accountHolderName: (d['accountHolderName'] ?? '').toString(),
          status: (d['status'] ?? 'Menunggu').toString(),
          adminNote: (d['adminNote'] ?? '').toString(),
          proofPhotoUrl: (d['proofPhotoUrl'] ?? '').toString(),
          createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
          processedAt: (d['processedAt'] as Timestamp?)?.toDate(),
        );
      }).toList();
      notifyListeners();
    });
  }

  Future<String?> requestAffiliateWithdrawal({
    required int amount,
    required String paymentMethod,
    required String accountNumber,
    required String accountHolderName,
  }) async {
    if (currentUser == null) return 'Silakan login terlebih dahulu.';
    if (amount < 20000) return 'Minimal penarikan adalah Rp 20.000.';
    if (amount > effectiveAffiliateBalance) return 'Saldo komisi Anda tidak mencukupi.';

    final now = DateTime.now();
    final yymmdd = '${(now.year % 100).toString().padLeft(2, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final seq = allAffiliateWithdrawals.where((w) => w.withdrawalNo.contains(yymmdd)).length + 1;
    final withdrawalNo = 'WD$yymmdd${seq.toString().padLeft(3, '0')}';

    final docRef = _db.collection('affiliate_withdrawals').doc();
    await docRef.set({
      'id': docRef.id,
      'withdrawalNo': withdrawalNo,
      'userId': currentUser!.phone,
      'userName': currentUser!.name,
      'userPhone': currentUser!.phone,
      'amount': amount,
      'paymentMethod': paymentMethod,
      'accountNumber': accountNumber,
      'accountHolderName': accountHolderName,
      'status': 'Menunggu',
      'adminNote': '',
      'proofPhotoUrl': '',
      'createdAt': FieldValue.serverTimestamp(),
    });

    notifyListeners();
    return null;
  }

  Future<String?> adminProcessWithdrawal(
    AffiliateWithdrawal w, {
    required String newStatus,
    String adminNote = '',
    String proofPhotoUrl = '',
  }) async {
    if (!canUseAdmin) return 'Akses ditolak: Hanya admin yang dapat memproses penarikan.';

    await _db.collection('affiliate_withdrawals').doc(w.id).update({
      'status': newStatus,
      'adminNote': adminNote.trim(),
      if (proofPhotoUrl.isNotEmpty) 'proofPhotoUrl': proofPhotoUrl,
      'processedAt': FieldValue.serverTimestamp(),
    });

    if (newStatus == 'Selesai') {
      await _db.collection('users').doc(w.userId).update({
        'totalAffiliateWithdrawn': FieldValue.increment(w.amount),
      }).catchError((_) {});
    }

    await sendPushNotification(
      targetPhone: w.userPhone,
      title: 'Update Penarikan Komisi',
      body: 'Penarikan Rp ${formatRupiah(w.amount)} sekarang berstatus: $newStatus.',
      data: {'type': 'affiliate_withdrawal', 'withdrawalId': w.id, 'status': newStatus},
    );

    notifyListeners();
    return null;
  }

  void _listenBranches() {
    _branchSub?.cancel();
    _branchSub = _db.collection('branches').orderBy('sortOrder').snapshots().listen((snap) async {
      if (snap.docs.isEmpty && !_seededBranches) {
        _seededBranches = true;
        final batch = _db.batch();
        batch.set(_db.collection('branches').doc(), {
          'name': 'Saka Permai', 'address': 'Jl. Saka Permai, Seberang Gg. Rindu No.10, Banjarmasin Selatan',
          'phone': AppConfig.businessWaNumber, 'hours': '08.00 - 22.00 WITA', 'latitude': -3.324200, 'longitude': 114.588900,
          'city': 'Banjarmasin', 'isMainBranch': true, 'storeArea': '50 m²', 'mapsUrl': '',
          'description': '2S Member Service Saka Permai hadir untuk memberikan layanan service handphone dan komputer dengan cepat, profesional dan bergaransi.',
          'isActive': true, 'sortOrder': 1, 'photoUrl': '', 'createdAt': FieldValue.serverTimestamp(),
        });
        batch.set(_db.collection('branches').doc(), {
          'name': 'HKSN', 'address': 'Jl. HKSN No.43 RT.17/RW.12 Bangunan, Banjarmasin Utara',
          'phone': AppConfig.businessWaNumber, 'hours': '08.00 - 22.00 WITA', 'latitude': -3.298500, 'longitude': 114.591200,
          'city': 'Banjarmasin', 'isMainBranch': false, 'storeArea': '45 m²', 'mapsUrl': '',
          'description': '2S Member Cabang HKSN melayani pergantian LCD, baterai, software, dan perbaikan mesin bergaransi.',
          'isActive': true, 'sortOrder': 2, 'photoUrl': '', 'createdAt': FieldValue.serverTimestamp(),
        });
        batch.set(_db.collection('branches').doc(), {
          'name': 'Berangas Barat', 'address': 'Jl. Berangas Barat, Alalak, Barito Kuala',
          'phone': AppConfig.businessWaNumber, 'hours': '08.30 - 21.30 WITA', 'latitude': -3.279800, 'longitude': 114.575600,
          'city': 'Barito Kuala', 'isMainBranch': false, 'storeArea': '40 m²', 'mapsUrl': '',
          'description': '2S Member Berangas Barat siap melayani konsultasi kerusakan dan service cepat untuk seluruh warga Alalak dan sekitarnya.',
          'isActive': true, 'sortOrder': 3, 'photoUrl': '', 'createdAt': FieldValue.serverTimestamp(),
        });
        await batch.commit();
        return;
      }
      branches = snap.docs.map((doc) {
        final d = doc.data();
        return BranchItem(
          id: doc.id, name: (d['name'] ?? 'Cabang 2S').toString(), address: (d['address'] ?? '-').toString(),
          phone: (d['phone'] ?? AppConfig.businessWaNumber).toString(), hours: (d['hours'] ?? '08.00 - 22.00 WITA').toString(),
          latitude: ((d['latitude'] ?? -3.324200) as num).toDouble(), longitude: ((d['longitude'] ?? 114.588900) as num).toDouble(),
          isActive: d['isActive'] ?? true, sortOrder: ((d['sortOrder'] ?? 0) as num).toInt(),
          photoUrl: (d['photoUrl'] ?? '').toString(), city: (d['city'] ?? 'Banjarmasin').toString(),
          isMainBranch: d['isMainBranch'] ?? false, storeArea: (d['storeArea'] ?? '50 m²').toString(),
          mapsUrl: (d['mapsUrl'] ?? '').toString(), description: (d['description'] ?? '').toString(),
        );
      }).toList();
      notifyListeners();
    });
  }

  Future<void> addOrUpdateBranch({
    String? id, required String name, required String address, required String phone, required String hours,
    required double latitude, required double longitude, bool isActive = true, int sortOrder = 1,
    String photoUrl = '', String city = 'Banjarmasin', bool isMainBranch = false, String storeArea = '50 m²',
    String mapsUrl = '', String description = '',
  }) async {
    final payload = {
      'name': name.trim(), 'address': address.trim(), 'phone': normalizePhone(phone.trim().isEmpty ? AppConfig.businessWaNumber : phone),
      'hours': hours.trim(), 'latitude': latitude, 'longitude': longitude, 'photoUrl': photoUrl.trim(),
      'city': city.trim().isEmpty ? 'Banjarmasin' : city.trim(), 'isMainBranch': isMainBranch,
      'storeArea': storeArea.trim().isEmpty ? '50 m²' : storeArea.trim(), 'mapsUrl': mapsUrl.trim(),
      'description': description.trim(), 'isActive': isActive, 'sortOrder': sortOrder,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (id != null && id.isNotEmpty) await _db.collection('branches').doc(id).update(payload);
    else await _db.collection('branches').add({...payload, 'createdAt': FieldValue.serverTimestamp()});
  }

  Future<void> deleteBranch(String id) async => await _db.collection('branches').doc(id).delete();

  // MENGAMBIL VOUCHER LANGSUNG DARI AKUN PELANGGAN (UNTUK KASIR)
  Future<List<UserVoucher>> fetchUserVouchersDirect(String phone) async {
    final cleanPhone = normalizePhone(phone);
    if (cleanPhone.length < 9) return [];
    try {
      final snap = await _db.collection('users').doc(cleanPhone).collection('myVouchers').orderBy('redeemedAt', descending: true).get();
      return snap.docs.map((doc) {
        final d = doc.data();
        return UserVoucher(
          id: (d['id'] ?? doc.id).toString(),
          voucherId: (d['voucherId'] ?? '').toString(),
          code: (d['code'] ?? '').toString(),
          title: (d['title'] ?? 'Voucher Diskon').toString(),
          description: (d['description'] ?? '').toString(),
          terms: (d['terms'] ?? '').toString(),
          applicableTo: (d['applicableTo'] ?? 'Semua').toString(),
          discountAmount: ((d['discountAmount'] ?? 0) as num).toInt(),
          minSpend: ((d['minSpend'] ?? 0) as num).toInt(),
          pointsSpent: ((d['pointsSpent'] ?? 0) as num).toInt(),
          status: (d['status'] ?? 'available').toString(),
          usedRef: (d['usedRef'] ?? '').toString(),
          redeemedAt: (d['redeemedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
          expiresAt: (d['expiresAt'] as Timestamp?)?.toDate() ?? DateTime.now().add(const Duration(days: 30)),
          usedAt: (d['usedAt'] as Timestamp?)?.toDate(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  void _listenSplashConfig() {
    _splashSub?.cancel();
    _splashSub = _db.collection('app_settings').doc('splash').snapshots().listen((snap) async {
      final d = snap.data();
      if (d != null) {
        splashConfig = SplashConfig.fromMap(d);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('2s_splash_config', jsonEncode(splashConfig.toMap()));
        notifyListeners();
      }
    });
  }

  void _listenHomeHeaderConfig() {
    _homeHeaderSub?.cancel();
    _homeHeaderSub = _db.collection('app_settings').doc('home_header_promo').snapshots().listen((snap) async {
      final d = snap.data();
      if (d != null) {
        homeHeaderConfig = HomeHeaderConfig.fromMap(d);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('2s_home_header_config', jsonEncode(homeHeaderConfig.toMap()));
        notifyListeners();
      }
    });
  }

  void _listenCheckInConfig() {
    _checkInCfgSub?.cancel();
    _checkInCfgSub = _db.collection('checkInConfigs').doc('default').snapshots().listen((snap) {
      if (snap.exists && snap.data() != null) {
        checkInConfig = CheckInConfig.fromMap(snap.data()!);
        notifyListeners();
      }
    });
  }

  void _listenMissionConfigs() {
    _missionCfgSub?.cancel();
    _missionCfgSub = _db.collection('missionConfigs').orderBy('sortOrder').snapshots().listen((snap) {
      if (snap.docs.isEmpty) {
        missionConfigs = LoyaltyEngine.defaultMissionConfigs();
      } else {
        missionConfigs = snap.docs.map((doc) {
          final d = doc.data();
          return MissionConfig(
            missionId: (d['missionId'] ?? doc.id).toString(), title: (d['title'] ?? '-').toString(),
            description: (d['description'] ?? '').toString(), missionType: (d['missionType'] ?? 'event').toString(),
            category: (d['category'] ?? 'Event').toString(), rewardType: (d['rewardType'] ?? 'member_point').toString(),
            rewardAmount: ((d['rewardAmount'] ?? 0) as num).toInt(), startAt: (d['startAt'] as Timestamp?)?.toDate(),
            endAt: (d['endAt'] as Timestamp?)?.toDate(), resetType: (d['resetType'] ?? 'daily').toString(),
            maxClaim: ((d['maxClaim'] ?? 1) as num).toInt(), isActive: d['isActive'] ?? true,
            requirements: Map<String, dynamic>.from((d['requirements'] as Map?) ?? {}),
            icon: (d['icon'] ?? 'flag').toString(), bannerImage: (d['bannerImage'] ?? '').toString(),
            sortOrder: ((d['sortOrder'] ?? 0) as num).toInt(),
          );
        }).toList();
      }
      notifyListeners();
    });
  }

  Future<void> updateSplashConfig(SplashConfig cfg) async {
    splashConfig = cfg;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('2s_splash_config', jsonEncode(cfg.toMap()));
    await _db.collection('app_settings').doc('splash').set({...cfg.toMap(), 'updatedAt': FieldValue.serverTimestamp()});
    notifyListeners();
  }

  Future<void> updateHomeHeaderConfig(HomeHeaderConfig cfg) async {
    homeHeaderConfig = cfg;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('2s_home_header_config', jsonEncode(cfg.toMap()));
    await _db.collection('app_settings').doc('home_header_promo').set({...cfg.toMap(), 'updatedAt': FieldValue.serverTimestamp()});
    notifyListeners();
  }

  void _listenPromos() {
    _promoSub?.cancel();
    _promoSub = _db.collection('promos').orderBy('createdAt', descending: true).snapshots().listen((snap) async {
      if (snap.docs.isEmpty && !_seededPromos) {
        _seededPromos = true;
        final batch = _db.batch();
        batch.set(_db.collection('promos').doc(), {
          'title': 'Promo Ganti LCD & Baterai', 'subtitle': 'Bonus +100 Poin & Gratis Tempered Glass',
          'description': 'Dapatkan bonus poin dan gratis pelindung layar untuk setiap penggantian LCD atau baterai di 2S Service Handphone.',
          'tag': 'PROMO', 'imageUrl': '', 'terms': 'Berlaku untuk seluruh member aktif 2S.', 'validUntil': '31 Des 2026',
          'actionType': 'internal', 'actionLabel': 'Lihat Lokasi Cabang', 'actionTarget': 'lokasi',
          'sortOrder': 1, 'startAt': null, 'endAt': null, 'isActive': true, 'createdAt': FieldValue.serverTimestamp(),
        });
        batch.set(_db.collection('promos').doc(), {
          'title': 'Bonus Affiliate Member 2S', 'subtitle': 'Ajak teman bergabung & dapatkan +100 Poin!',
          'description': 'Bagikan kode referral Anda ke teman atau keluarga. Anda mendapat +100 Poin dan teman Anda mendapat +50 Poin ekstra.',
          'tag': 'EVENT', 'imageUrl': '', 'terms': 'Poin masuk otomatis setelah teman verifikasi WhatsApp.', 'validUntil': 'Berlaku Terus',
          'actionType': 'internal', 'actionLabel': 'Buka Program Affiliasi', 'actionTarget': 'affiliasi',
          'sortOrder': 2, 'startAt': null, 'endAt': null, 'isActive': true, 'createdAt': FieldValue.serverTimestamp(),
        });
        await batch.commit();
        return;
      }
      promos = snap.docs.map((doc) {
        final d = doc.data();
        return PromoBannerItem(
          id: doc.id, title: d['title'] ?? '-', subtitle: d['subtitle'] ?? '', description: d['description'] ?? '',
          tag: d['tag'] ?? 'PROMO', imageUrl: d['imageUrl'] ?? '', terms: d['terms'] ?? '', validUntil: d['validUntil'] ?? '',
          actionType: d['actionType'] ?? 'none', actionLabel: d['actionLabel'] ?? '', actionTarget: d['actionTarget'] ?? '',
          sortOrder: ((d['sortOrder'] ?? 0) as num).toInt(), startAt: (d['startAt'] as Timestamp?)?.toDate(),
          endAt: (d['endAt'] as Timestamp?)?.toDate(), isActive: d['isActive'] ?? true, createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        );
      }).toList()..sort((a, b) => a.sortOrder != b.sortOrder ? a.sortOrder.compareTo(b.sortOrder) : b.createdAt.compareTo(a.createdAt));
      notifyListeners();
    });
  }

  Future<void> addOrUpdatePromo({
    String? id, required String title, required String subtitle, required String description,
    required String tag, required String imageUrl, required String terms, required String validUntil,
    String actionType = 'none', String actionLabel = '', String actionTarget = '',
    int sortOrder = 0, DateTime? startAt, DateTime? endAt, required bool isActive,
  }) async {
    final payload = {
      'title': title, 'subtitle': subtitle, 'description': description, 'tag': tag,
      'imageUrl': imageUrl, 'terms': terms, 'validUntil': validUntil, 'actionType': actionType,
      'actionLabel': actionLabel, 'actionTarget': actionTarget, 'sortOrder': sortOrder,
      'startAt': startAt != null ? Timestamp.fromDate(startAt) : null,
      'endAt': endAt != null ? Timestamp.fromDate(endAt) : null, 'isActive': isActive,
    };
    if (id != null && id.isNotEmpty) await _db.collection('promos').doc(id).update(payload);
    else await _db.collection('promos').add({...payload, 'createdAt': FieldValue.serverTimestamp()});
  }

  Future<void> togglePromoActive(PromoBannerItem p) async => await _db.collection('promos').doc(p.id).update({'isActive': !p.isActive});
  Future<void> deletePromo(String id) async => await _db.collection('promos').doc(id).delete();

  void _listenStoreCatalog() {
    _prodSub?.cancel();
    _prodSub = _db.collection('products').orderBy('name').snapshots().listen((snap) async {
      if (snap.docs.isEmpty && !_seededProducts) {
        _seededProducts = true;
        final batch = _db.batch();
        for (final p in [
          {'name': 'Kabel Data Fast Charging 65W', 'category': 'Aksesoris', 'price': 65000, 'discountPercent': 20, 'stock': 15, 'photoUrl': ''},
          {'name': 'Tempered Glass Anti-Spy', 'category': 'Pelindung', 'price': 45000, 'discountPercent': 10, 'stock': 25, 'photoUrl': ''},
          {'name': 'Charger Adapter GaN 33W', 'category': 'Charger', 'price': 150000, 'discountPercent': 15, 'stock': 8, 'photoUrl': ''},
        ]) { batch.set(_db.collection('products').doc(), p); }
        await batch.commit();
        return;
      }
      products = snap.docs.map((doc) {
        final d = doc.data();
        return StoreProduct(id: doc.id, name: d['name'] ?? '-', category: d['category'] ?? 'Umum', price: (d['price'] ?? 0) as int, discountPercent: (d['discountPercent'] ?? 0) as int, stock: (d['stock'] ?? 0) as int, photoUrl: d['photoUrl'] ?? '');
      }).toList();
      notifyListeners();
    });

    _vouchSub?.cancel();
    _vouchSub = _db.collection('vouchers').snapshots().listen((snap) async {
      if (snap.docs.isEmpty && !_seededVouchers) {
        _seededVouchers = true;
        final batch = _db.batch();
        batch.set(_db.collection('vouchers').doc(), {
          'code': 'DISKON20K', 'title': 'Voucher Belanja Store Rp 20.000',
          'description': 'Potongan langsung Rp 20.000 untuk pembelian aksesoris di Store.',
          'terms': 'Berlaku 30 hari sejak penukaran. Min. belanja Rp 60.000.',
          'applicableTo': 'Store', 'discountAmount': 20000, 'minSpend': 60000,
          'pointCost': 200, 'validDays': 30, 'maxPerUser': 2, 'quota': 100, 'redeemedCount': 0, 'isActive': true,
        });
        batch.set(_db.collection('vouchers').doc(), {
          'code': 'SERVIS25K', 'title': 'Potongan Jasa Servis Rp 25.000',
          'description': 'Potongan biaya jasa perbaikan HP atau komputer di seluruh cabang 2S.',
          'terms': 'Tunjukkan voucher ke kasir saat konfirmasi nota. Min. transaksi Rp 80.000.',
          'applicableTo': 'Servis', 'discountAmount': 25000, 'minSpend': 80000,
          'pointCost': 250, 'validDays': 45, 'maxPerUser': 1, 'quota': 50, 'redeemedCount': 0, 'isActive': true,
        });
        await batch.commit();
        return;
      }
      vouchers = snap.docs.map((doc) {
        final d = doc.data();
        return VoucherItem(
          id: doc.id, code: (d['code'] ?? '').toString().toUpperCase(), title: (d['title'] ?? '').toString(),
          description: (d['description'] ?? '').toString(), terms: (d['terms'] ?? '').toString(),
          applicableTo: (d['applicableTo'] ?? 'Semua').toString(), discountAmount: ((d['discountAmount'] ?? 0) as num).toInt(),
          minSpend: ((d['minSpend'] ?? 0) as num).toInt(), pointCost: ((d['pointCost'] ?? 0) as num).toInt(),
          validDays: ((d['validDays'] ?? 30) as num).toInt(), maxPerUser: ((d['maxPerUser'] ?? 1) as num).toInt(),
          quota: ((d['quota'] ?? -1) as num).toInt(), redeemedCount: ((d['redeemedCount'] ?? 0) as num).toInt(),
          isActive: d['isActive'] ?? true,
        );
      }).toList();
      notifyListeners();
    });

    _eventVouchSub?.cancel();
    _eventVouchSub = _db.collection('event_vouchers').snapshots().listen((snap) {
      eventVouchers = snap.docs.map((doc) {
        final d = doc.data();
        return EventVoucher(
          id: doc.id,
          code: (d['code'] ?? '').toString().toUpperCase(),
          title: (d['title'] ?? 'Voucher Event').toString(),
          description: (d['description'] ?? '').toString(),
          terms: (d['terms'] ?? '').toString(),
          applicableTo: (d['applicableTo'] ?? 'Servis').toString(),
          discountAmount: ((d['discountAmount'] ?? 0) as num).toInt(),
          minSpend: ((d['minSpend'] ?? 0) as num).toInt(),
          quota: ((d['quota'] ?? -1) as num).toInt(),
          usedCount: ((d['usedCount'] ?? 0) as num).toInt(),
          maxPerUser: ((d['maxPerUser'] ?? 1) as num).toInt(),
          memberOnly: d['memberOnly'] ?? false,
          isActive: d['isActive'] ?? true,
          startAt: (d['startAt'] as Timestamp?)?.toDate(),
          expiresAt: (d['expiresAt'] as Timestamp?)?.toDate(),
          createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
        );
      }).toList()
        ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
      notifyListeners();
    });
  }

  void _listenAllCustomers() {
    _custSub?.cancel();
    _custSub = _db.collection('users').limit(500).snapshots().listen((snap) {
      allCustomers = snap.docs.map((doc) {
        final d = doc.data();
        return MemberUser(
          id: doc.id, name: d['name'] ?? 'Member 2S', phone: (d['phone'] ?? doc.id).toString(),
          email: d['email'] ?? '', photoUrl: d['photoUrl'] ?? '', isEmailVerified: d['isEmailVerified'] ?? false,
          isWaVerified: d['isWaVerified'] ?? false, points: (d['points'] ?? 0) as int,
          gameCoins: (d['gameCoins'] ?? 100) as int,
          affiliateBalance: ((d['affiliateBalance'] ?? 0) as num).toInt(),
          totalAffiliateWithdrawn: ((d['totalAffiliateWithdrawn'] ?? 0) as num).toInt(),
          referralCode: d['referralCode'] ?? '2S-${doc.id}',
        );
      }).toList();
      notifyListeners();
    });
  }

  void _listenCashLedgers() {
    _ledgerSub?.cancel();
    _ledgerSub = _db.collection('cash_ledgers').orderBy('createdAt', descending: true).snapshots().listen((snap) {
      cashLedgers = snap.docs.map((doc) {
        final d = doc.data();
        return CashLedgerItem(
          id: doc.id, title: (d['title'] ?? '-').toString(), type: (d['type'] ?? 'OUT').toString(),
          amount: ((d['amount'] ?? 0) as num).toInt(), category: (d['category'] ?? 'Lainnya').toString(),
          note: (d['note'] ?? '').toString(), createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        );
      }).toList();
      notifyListeners();
    });
  }

  Future<void> addCashLedger({required String title, required String type, required int amount, required String category, String note = '', DateTime? createdAt}) async {
    await _db.collection('cash_ledgers').add({
      'title': title.trim(), 'type': type, 'amount': amount, 'category': category.trim(),
      'note': note.trim(), 'createdBy': currentUser?.name ?? 'Admin',
      'createdAt': Timestamp.fromDate(createdAt ?? DateTime.now()),
    });
  }

  Future<void> deleteCashLedger(String id) async => await _db.collection('cash_ledgers').doc(id).delete();

  Future<void> _saveSessionToken(String? token) async {
    _sessionToken = token;
    final prefs = await SharedPreferences.getInstance();
    if (token != null && token.isNotEmpty) await prefs.setString('2s_session_token', token);
    else await prefs.remove('2s_session_token');
  }

  Future<String?> loginWithPassword(String rawInput, String password, {bool rememberMe = true}) async {
    final input = rawInput.trim();
    if (input.contains('@')) return loginWithGmail(input, password, rememberMe: rememberMe);
    final phone = normalizePhone(input);
    if (phone.length < 9) return 'Nomor WhatsApp / Email tidak valid.';
    if (password.length < 6) return 'Password minimal 6 karakter.';
    final doc = await _db.collection('users').doc(phone).get();
    if (!doc.exists) return 'Nomor WA belum terdaftar. Silakan Daftar Sekarang.';
    final data = doc.data()!, storedHash = (data['passwordHash'] ?? '').toString();
    if (storedHash.isEmpty) return 'PASSWORD_NOT_SET';
    if (storedHash != _hashPassword(phone, password)) return 'Password salah!';
    final sessRes = await LoyaltyApiService.postAction('issue_session_password', body: {'phone': phone, 'password': password});
    if (sessRes['ok'] == true) await _saveSessionToken(sessRes['sessionToken']?.toString());
    final prefs = await SharedPreferences.getInstance();
    if (rememberMe) await prefs.setString('2s_logged_phone', phone);
    else await prefs.remove('2s_logged_phone');
    await _applyLoggedInUser(phone, data);
    return null;
  }

  Future<String?> loginWithGmail(String rawEmail, String password, {bool rememberMe = true}) async {
    final email = rawEmail.trim().toLowerCase();
    if (!email.contains('@')) return 'Alamat email tidak valid.';
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
      if (cred.user == null) return 'Gagal login email.';
      if (!cred.user!.emailVerified) { await cred.user!.sendEmailVerification(); return 'Email belum diverifikasi. Link baru dikirim ke Inbox/Spam.'; }
      final q = await _db.collection('users').where('email', isEqualTo: email).limit(1).get();
      if (q.docs.isEmpty) return 'Email belum tertaut ke nomor WA. Masuk pakai No. WA dulu.';
      final idToken = await cred.user!.getIdToken();
      if (idToken != null) {
        final sessRes = await LoyaltyApiService.postAction('issue_session_firebase', body: {'firebaseIdToken': idToken});
        if (sessRes['ok'] == true) await _saveSessionToken(sessRes['sessionToken']?.toString());
      }
      final userDoc = q.docs.first, prefs = await SharedPreferences.getInstance();
      if (rememberMe) await prefs.setString('2s_logged_phone', userDoc.id);
      else await prefs.remove('2s_logged_phone');
      await _applyLoggedInUser(userDoc.id, userDoc.data());
      return null;
    } on FirebaseAuthException catch (e) { return 'Gagal login: ${e.message}'; } catch (e) { return 'Error: $e'; }
  }

  Future<GoogleAuthResult> signInWithGoogleButton() async {
    if (AppConfig.googleWebClientId.contains('ISI_WEB_CLIENT_ID')) return GoogleAuthResult(error: 'googleWebClientId di app_config.dart belum diisi!');
    try {
      if (!_googleReady) { await GoogleSignIn.instance.initialize(serverClientId: AppConfig.googleWebClientId); _googleReady = true; }
      final GoogleSignInAccount? account = await GoogleSignIn.instance.authenticate();
      if (account == null) return GoogleAuthResult(error: 'Login Google dibatalkan.');
      final idToken = account.authentication.idToken;
      if (idToken == null) return GoogleAuthResult(error: 'Token Google kosong. Cek Web Client ID & SHA-1.');
      final cred = await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      final email = account.email.trim().toLowerCase();
      final q = await _db.collection('users').where('email', isEqualTo: email).limit(1).get();
      if (q.docs.isNotEmpty) {
        final fbToken = await cred.user?.getIdToken();
        if (fbToken != null) {
          final sessRes = await LoyaltyApiService.postAction('issue_session_firebase', body: {'firebaseIdToken': fbToken});
          if (sessRes['ok'] == true) await _saveSessionToken(sessRes['sessionToken']?.toString());
        }
        final userDoc = q.docs.first, prefs = await SharedPreferences.getInstance();
        await prefs.setString('2s_logged_phone', userDoc.id);
        await _applyLoggedInUser(userDoc.id, userDoc.data());
        return GoogleAuthResult(loggedIn: true, email: email);
      }
      pendingGoogleEmail = email; pendingGoogleName = account.displayName ?? '';
      return GoogleAuthResult(needsWaRegistration: true, email: email, name: pendingGoogleName);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return GoogleAuthResult(error: 'Login Google dibatalkan.');
      return GoogleAuthResult(error: 'Google Sign-In gagal (${e.code.name}): ${e.description ?? "Cek SHA-1"}');
    } catch (e) { return GoogleAuthResult(error: 'Error Google Sign-In: $e'); }
  }

  Future<String?> verifyEmailWithGoogle() async {
    if (currentUser == null) return 'Silakan login terlebih dahulu.';
    if (AppConfig.googleWebClientId.contains('ISI_WEB_CLIENT_ID')) return 'googleWebClientId di app_config.dart belum diisi!';
    try {
      if (!_googleReady) { await GoogleSignIn.instance.initialize(serverClientId: AppConfig.googleWebClientId); _googleReady = true; }
      final GoogleSignInAccount? account = await GoogleSignIn.instance.authenticate();
      if (account == null) return 'Verifikasi Google dibatalkan.';
      final idToken = account.authentication.idToken;
      if (idToken == null) return 'Token Google kosong.';
      await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      final fbUser = FirebaseAuth.instance.currentUser;
      await fbUser?.reload();
      if (fbUser == null || !fbUser.emailVerified) return 'Status emailVerified di Firebase belum valid.';
      return await claimMissionV2('perm_verify_email');
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return 'Verifikasi Google dibatalkan.';
      return 'Gagal menghubungkan Google: ${e.description ?? e.code.name}';
    } catch (e) { return 'Error verifikasi Google: $e'; }
  }

  Future<String> sendFirebaseEmailVerification(String email, String password) async {
    try {
      final cleanEmail = email.trim().toLowerCase();
      UserCredential cred;
      try {
        cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: cleanEmail, password: password);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use') {
          cred = await FirebaseAuth.instance.signInWithEmailAndPassword(email: cleanEmail, password: password);
        } else {
          return e.message ?? 'Gagal mendaftarkan email.';
        }
      }
      if (cred.user != null && !cred.user!.emailVerified) {
        await cred.user!.sendEmailVerification();
        return 'OK';
      }
      if (cred.user?.emailVerified == true) {
        final err = await claimMissionV2('perm_verify_email');
        return err ?? 'VERIFIED';
      }
      return 'Gagal mengirim verifikasi.';
    } catch (e) {
      return 'Error: $e';
    }
  }

  Future<bool> checkEmailVerificationStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    await user.reload();
    final refreshed = FirebaseAuth.instance.currentUser;
    if (refreshed != null && refreshed.emailVerified) {
      final err = await claimMissionV2('perm_verify_email');
      return err == null || err.contains('sudah pernah diklaim');
    }
    return false;
  }

  Future<OtpStartResult> startReverseOtp({required String mode, required String rawPhone, String name = '', String password = '', String refCode = '', String claimInvoice = '', String claimCode = '', required void Function(String wrongPhone) onMismatch, required void Function(String? error) onCompleted}) async {
    final expectedPhone = normalizePhone(rawPhone);
    if (expectedPhone.length < 9) return OtpStartResult(error: 'Nomor WhatsApp wajib diisi dengan benar.');
    String? claimServiceDocId, claimOldPhone;

    if (mode == 'claim') {
      final inv = claimInvoice.trim().toUpperCase(), cCode = claimCode.trim().toUpperCase();
      if (inv.isEmpty || cCode.length < 6) return OtpStartResult(error: 'Masukkan No. Nota dan 6 digit Kode Klaim dengan benar.');
      final srvSnap = await _db.collection('services').where('invoiceNo', isEqualTo: inv).limit(1).get();
      if (srvSnap.docs.isEmpty) return OtpStartResult(error: 'Nomor Nota $inv tidak ditemukan.');
      final srvDoc = srvSnap.docs.first, sd = srvDoc.data();
      if ((sd['claimCode'] ?? '').toString().toUpperCase() != cCode) return OtpStartResult(error: 'Kode Klaim tidak cocok untuk nota $inv.');
      if (sd['claimUsed'] == true) return OtpStartResult(error: 'Kode Klaim nota $inv sudah pernah digunakan.');
      final oldPhone = (sd['customerPhone'] ?? '').toString();
      if (oldPhone.isNotEmpty && oldPhone != expectedPhone) {
        final oldUserDoc = await _db.collection('users').doc(oldPhone).get();
        if (oldUserDoc.exists && (oldUserDoc.data()?['passwordHash'] ?? '').toString().isNotEmpty) return OtpStartResult(error: 'Nota ini terhubung ke akun aktif ber-password. Hubungi Admin.');
      }
      claimServiceDocId = srvDoc.id; claimOldPhone = oldPhone;
    } else {
      final existing = await _db.collection('users').doc(expectedPhone).get();
      if (mode == 'register' && existing.exists) return OtpStartResult(error: (existing.data()?['passwordHash'] ?? '').toString().isNotEmpty ? 'Nomor WA $expectedPhone sudah terdaftar! Silakan Login.' : 'PASSWORD_NOT_SET');
      if (mode == 'reset' && !existing.exists) return OtpStartResult(error: 'Nomor WA $expectedPhone belum terdaftar! Silakan Daftar Akun.');
    }

    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random(), code = List.generate(6, (_) => chars[rnd.nextInt(chars.length)]).join();
    final sessionDoc = await _db.collection('otp_sessions').add({'code': code, 'mode': mode, 'expectedPhone': expectedPhone, 'status': 'pending', 'createdAt': FieldValue.serverTimestamp()});

    Timestamp? lastMismatchTs;
    await _otpSub?.cancel();
    _otpSub = sessionDoc.snapshots().listen((snap) async {
      final d = snap.data();
      if (d == null) return;
      if (d['status'] == 'pending' && d['mismatchSender'] != null) {
        final ts = d['mismatchAt'] as Timestamp?;
        if (ts != null && ts != lastMismatchTs) { lastMismatchTs = ts; onMismatch(d['mismatchSender'].toString()); }
        return;
      }
      if (d['status'] == 'verified') {
        final phone = normalizePhone(d['phone'] ?? '');
        if (phone != expectedPhone) { onMismatch(phone); return; }
        await _otpSub?.cancel();
        final waName = (d['waName'] ?? '').toString();
        final err = await _finishWaVerification(mode: mode, phone: phone, name: name.trim().isNotEmpty ? name.trim() : (waName.isNotEmpty ? waName : 'Member 2S'), password: password, refCode: refCode.trim().toUpperCase(), claimServiceDocId: claimServiceDocId, claimOldPhone: claimOldPhone);
        onCompleted(err);
      }
    });
    return OtpStartResult(code: code, expectedPhone: expectedPhone);
  }

  Future<void> cancelOtpWait() async => await _otpSub?.cancel();

  Future<String?> _finishWaVerification({required String mode, required String phone, required String name, required String password, required String refCode, String? claimServiceDocId, String? claimOldPhone}) async {
    final userRef = _db.collection('users').doc(phone), doc = await userRef.get();
    if (mode == 'claim') {
      final passHash = _hashPassword(phone, password);
      String finalName = name; int bonusTransferPts = 150;
      if (claimServiceDocId != null) {
        final sDoc = await _db.collection('services').doc(claimServiceDocId).get(), sName = (sDoc.data()?['customerName'] ?? '').toString();
        if (sName.isNotEmpty && finalName == 'Member 2S') finalName = sName;
        await _db.collection('services').doc(claimServiceDocId).update({'customerPhone': phone, 'claimUsed': true});
      }
      if (claimOldPhone != null && claimOldPhone.isNotEmpty && claimOldPhone != phone) {
        final otherSrvs = await _db.collection('services').where('customerPhone', isEqualTo: claimOldPhone).get();
        for (final os in otherSrvs.docs) { await os.reference.update({'customerPhone': phone}); }
        final oldDoc = await _db.collection('users').doc(claimOldPhone).get();
        if (oldDoc.exists) { bonusTransferPts = (oldDoc.data()?['points'] ?? 150) as int; await oldDoc.reference.update({'mergedTo': phone, 'points': 0}); }
      }
      final suffix = phone.length >= 4 ? phone.substring(phone.length - 4) : phone;
      if (!doc.exists) {
        await userRef.set({'name': finalName, 'phone': phone, 'photoUrl': '', 'passwordHash': passHash, 'isWaVerified': true, 'email': '', 'isEmailVerified': false, 'emailMissionClaimed': false, 'points': bonusTransferPts, 'gameCoins': 100, 'affiliateBalance': 0, 'totalAffiliateWithdrawn': 0, 'referralCode': '2S-$suffix', 'checkInStreak': 0, 'createdAt': FieldValue.serverTimestamp()});
        await userRef.collection('pointTransactions').doc('claim_nota_$phone').set({'transactionId': 'claim_nota_$phone', 'userId': phone, 'type': 'credit', 'source': 'admin_adjustment', 'referenceId': claimServiceDocId ?? phone, 'description': 'Klaim Nota & Aktivasi Akun 2S', 'points': bonusTransferPts, 'balanceAfter': bonusTransferPts, 'status': 'completed', 'idempotencyKey': 'claim_nota_$phone', 'createdAt': FieldValue.serverTimestamp()});
      } else { await userRef.update({'passwordHash': passHash, 'isWaVerified': true}); }
      final sessRes = await LoyaltyApiService.postAction('issue_session_password', body: {'phone': phone, 'password': password});
      if (sessRes['ok'] == true) await _saveSessionToken(sessRes['sessionToken']?.toString());
      final fresh = await userRef.get(), prefs = await SharedPreferences.getInstance();
      await prefs.setString('2s_logged_phone', phone);
      await _applyLoggedInUser(phone, fresh.data()!);
      return null;
    }

    if (mode == 'register') {
      final passHash = _hashPassword(phone, password);
      if (doc.exists && (doc.data()?['passwordHash'] ?? '').toString().isNotEmpty) return 'Nomor WA $phone sudah terdaftar! Silakan Login.';
      final suffix = phone.length >= 4 ? phone.substring(phone.length - 4) : phone;
      int startPts = 150; String validReferrerCode = '';
      if (refCode.isNotEmpty) {
        final refSnap = await _db.collection('users').where('referralCode', isEqualTo: refCode).limit(1).get();
        if (refSnap.docs.isNotEmpty && refSnap.docs.first.id != phone) {
          validReferrerCode = refCode; startPts += 50;
          await _db.collection('referralRecords').doc(phone).set({'referredUserId': phone, 'referrerUserId': refSnap.docs.first.id, 'referralCode': refCode, 'createdAt': FieldValue.serverTimestamp()});
          await userRef.collection('missionClaims').doc('perm_use_referral_permanent').set({'claimId': 'perm_use_referral_permanent', 'missionId': 'perm_use_referral', 'periodKey': 'permanent', 'rewardAmount': 50, 'claimedAt': FieldValue.serverTimestamp()});
        }
      }
      final hasGoogle = pendingGoogleEmail != null && pendingGoogleEmail!.isNotEmpty;
      if (hasGoogle) startPts += 50;
      await userRef.set({
        'name': name, 'phone': phone, 'photoUrl': pendingRegisterPhotoUrl ?? (doc.data()?['photoUrl'] ?? ''), 'passwordHash': passHash, 'isWaVerified': true,
        'email': hasGoogle ? pendingGoogleEmail : (doc.data()?['email'] ?? ''), 'isEmailVerified': hasGoogle ? true : (doc.data()?['isEmailVerified'] ?? false),
        'emailMissionClaimed': hasGoogle, 'points': doc.exists ? (doc.data()?['points'] ?? startPts) : startPts, 'gameCoins': doc.data()?['gameCoins'] ?? 100,
        'affiliateBalance': doc.data()?['affiliateBalance'] ?? 0, 'totalAffiliateWithdrawn': doc.data()?['totalAffiliateWithdrawn'] ?? 0,
        'referralCode': doc.data()?['referralCode'] ?? '2S-$suffix', 'referredBy': validReferrerCode, 'checkInStreak': doc.data()?['checkInStreak'] ?? 0,
        'createdAt': doc.data()?['createdAt'] ?? FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (!doc.exists) {
        await userRef.collection('pointTransactions').doc('reg_$phone').set({'transactionId': 'reg_$phone', 'userId': phone, 'type': 'credit', 'source': validReferrerCode.isNotEmpty ? 'referral' : 'admin_adjustment', 'referenceId': phone, 'description': hasGoogle ? 'Bonus Daftar + Google Terverifikasi' : 'Bonus Member Baru 2S', 'points': startPts, 'balanceAfter': startPts, 'status': 'completed', 'idempotencyKey': 'reg_$phone', 'createdAt': FieldValue.serverTimestamp()});
      }
      pendingGoogleEmail = null; pendingGoogleName = null; pendingRegisterPhotoUrl = null;
      final sessRes = await LoyaltyApiService.postAction('issue_session_password', body: {'phone': phone, 'password': password});
      if (sessRes['ok'] == true) await _saveSessionToken(sessRes['sessionToken']?.toString());
      final fresh = await userRef.get(), prefs = await SharedPreferences.getInstance();
      await prefs.setString('2s_logged_phone', phone);
      await _applyLoggedInUser(phone, fresh.data()!);
      return null;
    } else {
      if (!doc.exists) return 'Nomor WA $phone belum terdaftar.';
      verifiedResetPhone = phone;
      return null;
    }
  }

  Future<String?> saveNewPasswordAfterReset(String newPassword) async {
    final phone = verifiedResetPhone;
    if (phone == null || phone.isEmpty) return 'Sesi verifikasi habis. Ulangi Lupa Password.';
    final doc = await _db.collection('users').doc(phone).get();
    if (!doc.exists) return 'Akun tidak ditemukan.';
    final newHash = _hashPassword(phone, newPassword), oldHash = (doc.data()?['passwordHash'] ?? '').toString();
    if (oldHash.isNotEmpty && newHash == oldHash) return 'Password baru tidak boleh sama dengan password lama.';
    await _db.collection('users').doc(phone).update({'passwordHash': newHash, 'isWaVerified': true});
    verifiedResetPhone = null;
    return null;
  }

  MemberUser _mapMemberUser(String phone, Map<String, dynamic> d) => MemberUser(
        id: phone, name: d['name'] ?? 'Member 2S', phone: phone, email: d['email'] ?? '', photoUrl: d['photoUrl'] ?? '',
        isEmailVerified: d['isEmailVerified'] ?? false, isWaVerified: d['isWaVerified'] ?? true, emailMissionClaimed: d['emailMissionClaimed'] ?? false,
        points: ((d['points'] ?? 150) as num).toInt(), gameCoins: ((d['gameCoins'] ?? 100) as num).toInt(),
        affiliateBalance: ((d['affiliateBalance'] ?? 0) as num).toInt(),
        totalAffiliateWithdrawn: ((d['totalAffiliateWithdrawn'] ?? 0) as num).toInt(),
        referralCode: d['referralCode'] ?? '2S-$phone', checkInStreak: ((d['checkInStreak'] ?? 0) as num).toInt(),
        totalCheckIns: ((d['totalCheckIns'] ?? 0) as num).toInt(), birthDate: (d['birthDate'] ?? '').toString(),
        city: (d['city'] ?? d['address'] ?? '').toString(), gender: (d['gender'] ?? '').toString(),
        profileCompleted: d['profileCompleted'] ?? false, referredBy: (d['referredBy'] ?? '').toString(),
        firstReferralRewarded: d['firstReferralRewarded'] ?? false, lastCheckInDateKey: (d['lastCheckInDateKey'] ?? '').toString(),
        lastSpinDateKey: (d['lastSpinDateKey'] ?? '').toString(), extraGameStoreDiscount: ((d['extraGameStoreDiscount'] ?? 0) as num).toInt(),
        lastCheckInDate: (d['lastCheckInDate'] as Timestamp?)?.toDate(), lastSpinDate: (d['lastSpinDate'] as Timestamp?)?.toDate(),
      );

  void _listenNotifications(String phone) {
    _notificationsSub?.cancel();
    _notificationsSub = _db
        .collection('users')
        .doc(phone)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .listen((snap) {
      notifications = snap.docs.map((doc) {
        final d = doc.data();
        final rawData = d['data'];
        return AppNotificationItem(
          id: doc.id,
          title: (d['title'] ?? '2S Member').toString(),
          body: (d['body'] ?? '').toString(),
          type: (d['type'] ?? 'promo').toString(),
          data: rawData is Map ? Map<String, dynamic>.from(rawData) : {},
          createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
          isRead: d['isRead'] ?? false,
        );
      }).toList();
      notifyListeners();
    });
  }

  int get unreadNotificationCount => notifications.where((n) => !n.isRead).length;

  Future<void> markNotificationRead(AppNotificationItem item) async {
    if (currentUser == null || item.isRead) return;
    await _db
        .collection('users')
        .doc(currentUser!.phone)
        .collection('notifications')
        .doc(item.id)
        .update({'isRead': true});
  }

  Future<void> markAllNotificationsRead() async {
    if (currentUser == null) return;
    final batch = _db.batch();
    for (final item in notifications.where((n) => !n.isRead)) {
      batch.update(
        _db.collection('users').doc(currentUser!.phone).collection('notifications').doc(item.id),
        {'isRead': true},
      );
    }
    await batch.commit();
  }

  Future<void> clearNotifications() async {
    if (currentUser == null) return;
    final batch = _db.batch();
    for (final item in notifications) {
      batch.delete(
        _db.collection('users').doc(currentUser!.phone).collection('notifications').doc(item.id),
      );
    }
    await batch.commit();
  }

  Future<void> _applyLoggedInUser(String phone, Map<String, dynamic> d) async {
    currentUser = _mapMemberUser(phone, d);
    extraStoreDiscount = currentUser!.extraGameStoreDiscount;
    await FcmNotificationService.initialize(onToken: (token) => _registerFcmToken(token));
    _listenUserLoyaltyStreams(phone, currentUser!.referralCode);
    _listenNotifications(phone);
    await _loadLeaderboard();
    _listenServices();
    _listenStoreOrders();
    if (isAdminMode) { _listenAllCustomers(); _listenCashLedgers(); }
    notifyListeners();
  }

  void _listenUserLoyaltyStreams(String phone, String refCode) {
    _userDocSub?.cancel();
    _userDocSub = _db.collection('users').doc(phone).snapshots().listen((snap) {
      if (snap.exists && snap.data() != null) {
        currentUser = _mapMemberUser(phone, snap.data()!);
        extraStoreDiscount = currentUser!.extraGameStoreDiscount;
        notifyListeners();
      }
    });

    _checkInsSub?.cancel();
    _checkInsSub = _db.collection('users').doc(phone).collection('checkIns').snapshots().listen((snap) {
      final map = <String, CheckInRecord>{};
      for (final doc in snap.docs) {
        final d = doc.data();
        final dateKey = (d['dateKey'] ?? doc.id).toString();
        map[dateKey] = CheckInRecord(
          dateKey: dateKey, weekKey: (d['weekKey'] ?? '').toString(),
          dayOfWeek: ((d['dayOfWeek'] ?? 1) as num).toInt(), points: ((d['points'] ?? 0) as num).toInt(),
          isPerfectWeekSoFar: d['isPerfectWeekSoFar'] ?? true, isStreakBroken: d['isStreakBroken'] ?? false,
          createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        );
      }
      checkInRecords = map;
      notifyListeners();
    });

    _missionClaimSub?.cancel();
    _missionClaimSub = _db.collection('users').doc(phone).collection('missionClaims').snapshots().listen((snap) {
      final map = <String, DateTime>{};
      for (final doc in snap.docs) {
        final d = doc.data();
        map[(d['claimId'] ?? doc.id).toString()] = (d['claimedAt'] as Timestamp?)?.toDate() ?? DateTime.now();
      }
      missionClaims = map;
      notifyListeners();
    });

    _pointTxSub?.cancel();
    _pointTxSub = _db.collection('users').doc(phone).collection('pointTransactions').orderBy('createdAt', descending: true).limit(100).snapshots().listen((snap) {
      pointTransactions = snap.docs.map((doc) {
        final d = doc.data();
        return PointTransaction(
          transactionId: (d['transactionId'] ?? doc.id).toString(), userId: (d['userId'] ?? phone).toString(),
          type: (d['type'] ?? 'credit').toString(), source: (d['source'] ?? 'other').toString(),
          referenceId: (d['referenceId'] ?? '').toString(), description: (d['description'] ?? 'Poin').toString(),
          points: ((d['points'] ?? 0) as num).toInt(), balanceAfter: (d['balanceAfter'] as num?)?.toInt(),
          createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
          status: (d['status'] ?? 'completed').toString(), idempotencyKey: (d['idempotencyKey'] ?? doc.id).toString(),
        );
      }).toList();
      pointHistories = pointTransactions.map((t) => PointHistory(t.description, t.points, t.createdAt, source: t.source, balanceAfter: t.balanceAfter)).toList();
      notifyListeners();
    });

    _refFriendSub?.cancel();
    _refFriendSub = _db.collection('users').where('referredBy', isEqualTo: refCode).where('isWaVerified', isEqualTo: true).limit(1).snapshots().listen((snap) {
      _hasVerifiedReferralFriend = snap.docs.any((d) => d.id != phone);
      notifyListeners();
    });

    _myVouchersSub?.cancel();
    _myVouchersSub = _db.collection('users').doc(phone).collection('myVouchers').orderBy('redeemedAt', descending: true).snapshots().listen((snap) {
      myUserVouchers = snap.docs.map((doc) {
        final d = doc.data();
        return UserVoucher(
          id: (d['id'] ?? doc.id).toString(),
          voucherId: (d['voucherId'] ?? '').toString(),
          code: (d['code'] ?? '').toString(),
          title: (d['title'] ?? 'Voucher Diskon').toString(),
          description: (d['description'] ?? '').toString(),
          terms: (d['terms'] ?? '').toString(),
          applicableTo: (d['applicableTo'] ?? 'Semua').toString(),
          discountAmount: ((d['discountAmount'] ?? 0) as num).toInt(),
          minSpend: ((d['minSpend'] ?? 0) as num).toInt(),
          pointsSpent: ((d['pointsSpent'] ?? 0) as num).toInt(),
          status: (d['status'] ?? 'available').toString(),
          usedRef: (d['usedRef'] ?? '').toString(),
          redeemedAt: (d['redeemedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
          expiresAt: (d['expiresAt'] as Timestamp?)?.toDate() ?? DateTime.now().add(const Duration(days: 30)),
          usedAt: (d['usedAt'] as Timestamp?)?.toDate(),
        );
      }).toList();
      notifyListeners();
    });
  }

  Future<Map<String, dynamic>> _postNotificationsApi(Map<String, dynamic> payload) async {
    final fbToken = await _tryFbToken();
    final uri = Uri.parse('${AppConfig.backendBaseUrl}/api/notifications');
    try {
      final resp = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (_sessionToken != null) 'Authorization': 'Bearer $_sessionToken',
        },
        body: jsonEncode({
          ...payload,
          if (fbToken != null) 'firebaseIdToken': fbToken,
        }),
      ).timeout(const Duration(seconds: 15));
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    } catch (_) {
      return {'ok': false, 'error': 'Gagal terhubung ke server FCM.'};
    }
  }

  Future<void> _registerFcmToken(String token) async {
    await _postNotificationsApi({
      'action': 'register_device_token',
      'token': token,
      'platform': 'android',
    });
  }

  Future<Map<String, dynamic>> sendPushNotification({
    required String targetPhone,
    required String title,
    required String body,
    Map<String, dynamic> data = const {},
  }) async {
    return await _postNotificationsApi({
      'action': 'send_notification',
      'targetPhone': targetPhone,
      'title': title,
      'body': body,
      'data': data,
    });
  }

  Future<({bool ok, int sent, int saved, String? error})> broadcastPromotion({
    required String title,
    required String body,
    Map<String, dynamic> data = const {},
  }) async {
    final res = await _postNotificationsApi({
      'action': 'broadcast_notification',
      'title': title,
      'body': body,
      'data': data,
    });
    if (res['ok'] == true) {
      return (
        ok: true,
        sent: ((res['sent'] ?? 0) as num).toInt(),
        saved: ((res['saved'] ?? 0) as num).toInt(),
        error: null,
      );
    }
    return (ok: false, sent: 0, saved: 0, error: res['error']?.toString());
  }

  Future<Map<String, dynamic>> _postVouchersApi(Map<String, dynamic> payload) async {
    if (currentUser == null) return {'ok': false, 'error': 'Silakan login terlebih dahulu.'};
    final fbToken = await _tryFbToken();
    final uri = Uri.parse('${AppConfig.backendBaseUrl}/api/vouchers');
    try {
      final resp = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (_sessionToken != null) 'Authorization': 'Bearer $_sessionToken',
        },
        body: jsonEncode({
          ...payload,
          if (fbToken != null) 'firebaseIdToken': fbToken,
        }),
      ).timeout(const Duration(seconds: 15));
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    } catch (e) {
      return {'ok': false, 'error': 'Gagal terhubung ke server: $e'};
    }
  }

  Future<String?> redeemStoreVoucher(VoucherItem v) async {
    final res = await _postVouchersApi({'action': 'redeem_store_voucher', 'voucherId': v.id});
    if (res['ok'] == true) {
      await sendPushNotification(
        targetPhone: currentUser!.phone,
        title: 'Voucher Berhasil Ditukar',
        body: '${v.title} sudah masuk ke Voucher Saya.',
        data: {'type': 'voucher', 'voucherId': v.id},
      );
      return null;
    }
    return res['error']?.toString() ?? 'Gagal menukarkan voucher.';
  }

  Future<String?> useUserVoucher(UserVoucher uv, {String usedRef = '', String targetType = '', String? targetPhone, int? subtotal}) async {
    final res = await _postVouchersApi({
      'action': 'use_user_voucher',
      'userVoucherId': uv.id,
      'usedRef': usedRef,
      'targetType': targetType,
      if (targetPhone != null && targetPhone.isNotEmpty) 'targetPhone': targetPhone,
      if (subtotal != null) 'subtotal': subtotal,
    });
    return res['ok'] == true ? null : (res['error']?.toString() ?? 'Gagal menggunakan voucher.');
  }

  Future<({AppliedServiceVoucher? voucher, String? ownerPhoneFromQr, String? error})> validateVoucherCode({
    required String rawInput,
    required String targetPhone,
    String targetType = 'Servis',
    int? subtotal,
  }) async {
    final cleanInput = rawInput.trim();
    if (cleanInput.isEmpty) {
      return (voucher: null, ownerPhoneFromQr: null, error: 'Kode atau QR voucher kosong.');
    }

    final res = await _postVouchersApi({
      'action': 'validate_voucher',
      'rawInput': cleanInput,
      'targetPhone': targetPhone,
      'targetType': targetType,
      if (subtotal != null) 'subtotal': subtotal,
    });

    if (res['ok'] != true) {
      return (voucher: null, ownerPhoneFromQr: null, error: res['error']?.toString() ?? 'Voucher tidak valid.');
    }

    final vMap = Map<String, dynamic>.from((res['voucher'] as Map?) ?? {});
    final kind = (res['voucherKind'] ?? 'user').toString();
    final owner = (res['ownerPhone'] ?? '').toString();

    return (
      voucher: AppliedServiceVoucher(
        id: (vMap['id'] ?? '').toString(),
        kind: kind,
        code: (vMap['code'] ?? '').toString(),
        title: (vMap['title'] ?? 'Voucher Diskon').toString(),
        applicableTo: (vMap['applicableTo'] ?? 'Semua').toString(),
        discountAmount: ((vMap['discountAmount'] ?? 0) as num).toInt(),
        minSpend: ((vMap['minSpend'] ?? 0) as num).toInt(),
        ownerPhone: owner,
      ),
      ownerPhoneFromQr: owner.isNotEmpty ? owner : null,
      error: null,
    );
  }

  Future<String?> useAppliedServiceVoucher(
    AppliedServiceVoucher av, {
    required String usedRef,
    required String targetPhone,
    int? subtotal,
  }) async {
    if (av.isUserVoucher) {
      final res = await _postVouchersApi({
        'action': 'use_user_voucher',
        'userVoucherId': av.id,
        'targetPhone': targetPhone,
        'usedRef': usedRef,
        'targetType': 'Servis',
        if (subtotal != null) 'subtotal': subtotal,
      });
      return res['ok'] == true ? null : (res['error']?.toString() ?? 'Gagal memproses voucher member.');
    } else {
      final res = await _postVouchersApi({
        'action': 'use_event_voucher',
        'eventVoucherId': av.id,
        'code': av.code,
        'targetPhone': targetPhone,
        'usedRef': usedRef,
        'targetType': 'Servis',
        if (subtotal != null) 'subtotal': subtotal,
      });
      return res['ok'] == true ? null : (res['error']?.toString() ?? 'Gagal memproses voucher event.');
    }
  }

  Future<String?> upsertEventVoucherAdmin(Map<String, dynamic> eventVoucherMap) async {
    final res = await _postVouchersApi({
      'action': 'admin_upsert_event_voucher',
      'eventVoucher': eventVoucherMap,
    });
    return res['ok'] == true ? null : (res['error']?.toString() ?? 'Gagal menyimpan voucher event.');
  }

  Future<String?> toggleEventVoucherAdmin(EventVoucher ev) async {
    final res = await _postVouchersApi({
      'action': 'admin_toggle_event_voucher',
      'id': ev.id,
      'isActive': !ev.isActive,
    });
    return res['ok'] == true ? null : (res['error']?.toString() ?? 'Gagal mengubah status voucher event.');
  }

  Future<void> updateProfilePhoto(String url) async {
    if (currentUser == null) return;
    currentUser!.photoUrl = url;
    await _db.collection('users').doc(currentUser!.id).update({'photoUrl': url});
    notifyListeners();
  }

  Future<String?> updateMemberProfile({required String name, required String birthDate, required String city, String gender = ''}) async {
    if (currentUser == null) return 'Silakan login terlebih dahulu.';
    final res = await LoyaltyApiService.postAction('update_profile', sessionToken: _sessionToken, body: {'name': name, 'birthDate': birthDate, 'city': city, 'gender': gender, 'firebaseIdToken': await _tryFbToken()});
    if (res['ok'] != true) return res['error']?.toString() ?? 'Gagal update profil.';
    currentUser!.name = name.trim();
    currentUser!.birthDate = birthDate.trim();
    currentUser!.city = city.trim();
    currentUser!.gender = gender.trim();
    notifyListeners();
    return null;
  }

  Future<String?> _tryFbToken({bool forceRefresh = false}) async {
    try { return await FirebaseAuth.instance.currentUser?.getIdToken(forceRefresh); } catch (_) { return null; }
  }

  Future<MemberUser?> lookupMemberByPhone(String rawInput) async {
    var clean = rawInput.trim();
    if (clean.startsWith('2SMEMBER|')) clean = clean.replaceFirst('2SMEMBER|', '');
    final isTemp = clean.toUpperCase().startsWith('TEMP-'), phone = isTemp ? clean.toUpperCase() : normalizePhone(clean);
    if (!isTemp && phone.length < 9) return null;
    final doc = await _db.collection('users').doc(phone).get();
    return doc.exists ? _mapMemberUser(phone, doc.data()!) : null;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('2s_logged_phone');
    if (FcmNotificationService.currentToken != null) {
      await _postNotificationsApi({
        'action': 'remove_device_token',
        'token': FcmNotificationService.currentToken,
      });
    }
    await FcmNotificationService.deleteToken();
    await _saveSessionToken(null);
    try { await FirebaseAuth.instance.signOut(); if (_googleReady) await GoogleSignIn.instance.signOut(); } catch (_) {}
    for (final sub in [_srvSub, _ordSub, _custSub, _ledgerSub, _userDocSub, _checkInsSub, _missionClaimSub, _pointTxSub, _refFriendSub, _withdrawSub, _myVouchersSub, _notificationsSub]) {
      await sub?.cancel();
    }
    currentUser = null; services = []; storeOrders = []; pointHistories = []; pointTransactions = []; notifications = [];
    allCustomers = []; cashLedgers = []; allAffiliateWithdrawals = []; myUserVouchers = []; checkInRecords = {}; missionClaims = {}; _hasVerifiedReferralFriend = false;
    notifyListeners();
  }

  void _listenServices() {
    _srvSub?.cancel();
    _srvSub = _db.collection('services').orderBy('createdAt', descending: true).snapshots().listen((snap) {
      services = snap.docs.map((doc) {
        final d = doc.data();
        final wItems = ((d['warrantyItems'] as List?) ?? []).map((e) => WarrantyPartItem(componentName: e['componentName'] ?? '-', durationDays: (e['durationDays'] ?? 0) as int, terms: e['terms'] ?? 'Berlaku untuk kerusakan atau komponen yang sama.')).toList();
        final hItems = ((d['statusHistory'] as List?) ?? []).map((e) => ServiceStatusStep(title: e['title'] ?? '-', timestamp: (e['timestamp'] as Timestamp?)?.toDate(), note: e['note'] ?? '', isDone: e['isDone'] ?? false, isActive: e['isActive'] ?? false)).toList();
        return ServiceOrder(
          id: doc.id, invoiceNo: d['invoiceNo'] ?? '-', customerPhone: d['customerPhone'] ?? '', customerName: d['customerName'] ?? '',
          brand: d['brand'] ?? '', deviceType: d['deviceType'] ?? '', deviceName: d['deviceName'] ?? '-', complaint: d['complaint'] ?? '-', replacedPart: d['replacedPart'] ?? '-',
          beforePhotoUrl: (d['beforePhotoUrl'] ?? d['photoUrl'] ?? '').toString(), afterPhotoUrl: (d['afterPhotoUrl'] ?? '').toString(),
          claimCode: d['claimCode'] ?? '', claimUsed: d['claimUsed'] ?? false, paymentStatus: d['paymentStatus'] ?? 'Belum Bayar', paidAmount: (d['paidAmount'] ?? 0) as int,
          sparepartCost: (d['sparepartCost'] ?? 0) as int, sparepartSource: d['sparepartSource'] ?? 'Kas Toko', sparepartNote: d['sparepartNote'] ?? '', techNote: d['techNote'] ?? '',
          branchName: d['branchName'] ?? '2S Service Pusat', branchAddress: d['branchAddress'] ?? 'Jl. Contoh Alamat Toko No. 12', technician: d['technician'] ?? '',
          paymentMethod: d['paymentMethod'] ?? '-', laborCost: (d['laborCost'] ?? 0) as int, customerPartsCost: (d['customerPartsCost'] ?? 0) as int, discount: (d['discount'] ?? 0) as int,
          voucherCode: (d['voucherCode'] ?? '').toString(),
          voucherTitle: (d['voucherTitle'] ?? '').toString(),
          voucherKind: (d['voucherKind'] ?? '').toString(),
          voucherDiscount: ((d['voucherDiscount'] ?? 0) as num).toInt(),
          isCostConfirmed: d['isCostConfirmed'] ?? true, estimatedCompletionAt: (d['estimatedCompletionAt'] as Timestamp?)?.toDate(), completedAt: (d['completedAt'] as Timestamp?)?.toDate(),
          warrantyItems: wItems, statusHistory: hItems, status: normalizeStage((d['status'] ?? 'Diterima').toString()), totalCost: (d['totalCost'] ?? 0) as int,
          createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(), warrantyDays: (d['warrantyDays'] ?? 30) as int,
          warrantyClaimed: d['warrantyClaimed'] ?? false, pointsAwarded: d['pointsAwarded'] ?? false,
          awardedPointsAmount: ((d['awardedPointsAmount'] ?? 0) as num).toInt(), pointsReversed: d['pointsReversed'] ?? false,
        );
      }).toList();
      notifyListeners();
    });
  }

  void _listenStoreOrders() {
    _ordSub?.cancel();
    _ordSub = _db.collection('store_orders').orderBy('createdAt', descending: true).limit(50).snapshots().listen((snap) {
      storeOrders = snap.docs.map((doc) {
        final d = doc.data();
        return StoreOrder(id: doc.id, orderNo: d['orderNo'] ?? '-', customerPhone: d['customerPhone'] ?? '', customerName: d['customerName'] ?? '-', productName: d['productName'] ?? '-', finalTotal: (d['finalTotal'] ?? 0) as int, pointsUsed: (d['pointsUsed'] ?? 0) as int, voucherCode: d['voucherCode'] ?? '', deliveryType: d['deliveryType'] ?? 'Ambil di Toko', status: d['status'] ?? 'Menunggu', createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now());
      }).toList();
      notifyListeners();
    });
  }

  Future<void> refreshLeaderboard() async {
    await _loadLeaderboard();
    notifyListeners();
  }

  int? get myLeaderboardRank {
    if (currentUser == null) return null;
    final idx = leaderboard.indexWhere((e) => e['id'] == currentUser!.id);
    return idx >= 0 ? idx + 1 : null;
  }

  Future<void> _loadLeaderboard() async {
    final snap = await _db.collection('users').orderBy('points', descending: true).limit(100).get();
    final filtered = <Map<String, dynamic>>[];
    for (final doc in snap.docs) {
      final id = doc.id;
      if (id.startsWith('TEMP-') || AppConfig.adminWaNumbers.contains(id)) continue;
      final d = doc.data();
      if (d['mergedTo'] != null && d['mergedTo'].toString().isNotEmpty) continue;
      final pts = ((d['points'] ?? 0) as num).toInt();
      filtered.add({
        'id': id,
        'name': (d['name'] ?? 'Member 2S').toString(),
        'points': pts,
        'photoUrl': (d['photoUrl'] ?? '').toString(),
        'isWaVerified': d['isWaVerified'] ?? false,
        'referralCode': (d['referralCode'] ?? '2S-$id').toString(),
        'totalCheckIns': ((d['totalCheckIns'] ?? 0) as num).toInt(),
        'tier': pts >= 2000 ? 'Platinum' : (pts >= 1000 ? 'Gold' : (pts >= 400 ? 'Silver' : 'Bronze')),
      });
      if (filtered.length >= 50) break;
    }
    leaderboard = filtered;
  }

  CheckInDayEvaluation getCurrentWeekEvaluation() => LoyaltyEngine.evaluateCheckIn(serverTimeUtc: currentServerUtc, recordsByDateKey: checkInRecords, config: checkInConfig);

  bool canCheckInToday() => currentUser != null && getCurrentWeekEvaluation().canCheckInToday;
  bool canSpinFreeToday() => currentUser != null && currentUser!.lastSpinDateKey != currentWitaDateKey;

  Future<({bool ok, int reward, String message})> performDailyCheckInV2() async {
    if (currentUser == null) return (ok: false, reward: 0, message: 'Silakan login terlebih dahulu.');
    await syncServerTime();
    final res = await LoyaltyApiService.postAction('check_in', sessionToken: _sessionToken, body: {'firebaseIdToken': await _tryFbToken()});
    if (res['ok'] != true) return (ok: false, reward: 0, message: res['error']?.toString() ?? 'Check-in gagal.');
    await sendPushNotification(
      targetPhone: currentUser!.phone,
      title: 'Check-in Berhasil',
      body: 'Anda mendapatkan ${res['reward']} Member Poin.',
      data: {'type': 'loyalty', 'action': 'check_in'},
    );
    return (ok: true, reward: ((res['reward'] ?? 0) as num).toInt(), message: 'Check-in berhasil! +${res['reward']} Member Poin');
  }

  Future<int> performDailyCheckIn() async => (await performDailyCheckInV2()).reward;

  Future<void> markAppSharedToday() async {
    _sharedAppTodayKey = currentWitaDateKey;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('2s_shared_app_date', _sharedAppTodayKey);
    notifyListeners();
  }

  void markLocalEventCompleted(String missionId) {
    _completedLocalEventIds.add(missionId);
    notifyListeners();
  }

  List<MissionViewItem> buildMissionViewItems() {
    final u = currentUser;
    final list = missionConfigs.isEmpty ? LoyaltyEngine.defaultMissionConfigs() : missionConfigs;
    final srvNow = currentServerUtc;
    final todayWita = currentWitaDateKey;

    return list.where((m) => m.isWithinSchedule(srvNow)).map((m) {
      final periodKey = LoyaltyEngine.missionPeriodKey(m, srvNow);
      final claimId = '${m.missionId}_$periodKey';
      final claimedAt = missionClaims[claimId];
      if (claimedAt != null) {
        return MissionViewItem(config: m, status: MissionStatus.rewardDiterima, progressCurrent: 1, progressTarget: 1, periodKey: periodKey, claimedAt: claimedAt, instruction: 'Reward telah diterima');
      }

      bool met = false;
      String hint = m.description;
      final reqType = (m.requirements['type'] ?? m.missionId).toString();
      if (u != null) {
        if (reqType == 'email_verified') {
          met = u.isEmailVerified && u.email.isNotEmpty;
          hint = 'Verifikasi Gmail via Firebase Auth di menu Profil.';
        } else if (reqType == 'profile_complete') {
          met = LoyaltyEngine.validateProfileCompleteness(name: u.name, phone: u.phone, isWaVerified: u.isWaVerified, birthDate: u.birthDateParsed, cityOrAddress: u.city).ok;
          hint = 'Lengkapi Nama, Tanggal Lahir, dan Kota/Alamat di Profil.';
        } else if (reqType == 'profile_photo') {
          met = u.photoUrl.trim().startsWith('http');
          hint = 'Upload foto profil pribadi terlebih dahulu.';
        } else if (reqType == 'first_referral') {
          met = _hasVerifiedReferralFriend || u.firstReferralRewarded;
          hint = 'Ajak 1 teman daftar memakai kode referral kamu.';
        } else if (reqType == 'use_referral') {
          met = u.referredBy.isNotEmpty;
          hint = 'Masukkan kode referral milik teman (1x per akun).';
        } else if (reqType == 'share_app') {
          met = _sharedAppTodayKey == todayWita;
          hint = 'Tekan tombol Bagikan Aplikasi 2S Member hari ini.';
        } else if (reqType == 'service_daily') {
          met = services.any((s) => s.customerPhone == u.phone && s.paymentStatus == 'Lunas' && s.status != 'Dibatalkan' && s.isCostConfirmed && LoyaltyEngine.dateKeyForServerTime((s.completedAt ?? s.createdAt).toUtc()) == todayWita);
          hint = 'Selesaikan transaksi service Lunas hari ini di cabang 2S.';
        } else if (reqType == 'use_voucher') {
          final minSpend = ((m.requirements['minSpend'] ?? 0) as num).toInt();
          met = storeOrders.any((o) => o.customerPhone == u.phone && o.finalTotal >= minSpend && (m.resetType != 'daily' || LoyaltyEngine.dateKeyForServerTime(o.createdAt.toUtc()) == todayWita));
          hint = 'Belanja di Store minimal ${formatRupiah(minSpend)}.';
        } else {
          met = _completedLocalEventIds.contains(m.missionId);
        }
      }

      return MissionViewItem(
        config: m,
        status: met ? MissionStatus.selesai : MissionStatus.belumDimulai,
        progressCurrent: met ? 1 : 0,
        progressTarget: 1,
        periodKey: periodKey,
        instruction: hint,
      );
    }).toList();
  }

  Future<String?> claimMissionV2(String missionId, {String? referralCode}) async {
    if (currentUser == null) return 'Silakan login terlebih dahulu.';
    final fbToken = await _tryFbToken(forceRefresh: missionId == 'perm_verify_email');
    final res = await LoyaltyApiService.postAction('claim_mission', sessionToken: _sessionToken, body: {
      'missionId': missionId,
      if (referralCode != null) 'referralCode': referralCode,
      if (fbToken != null) 'firebaseIdToken': fbToken,
    });
    if (res['ok'] == true) {
      await sendPushNotification(
        targetPhone: currentUser!.phone,
        title: 'Reward Misi Diterima',
        body: 'Misi berhasil diklaim. +${res['reward']} Member Poin.',
        data: {'type': 'loyalty', 'action': 'mission', 'missionId': missionId},
      );
      return null;
    }
    return res['error']?.toString() ?? 'Gagal klaim misi.';
  }

  bool isMissionClaimed(String id) => buildMissionViewItems().any((m) => m.config.missionId == id && m.isClaimed);
  bool isMissionCompleted(String id) => buildMissionViewItems().any((m) => m.config.missionId == id && m.isClaimable);
  Future<void> claimMission(String id, int reward, String title) async => await claimMissionV2(id);

  Future<String> spinWheelReward() async {
    if (currentUser == null) return '';
    final res = await LoyaltyApiService.postAction('spin_game', sessionToken: _sessionToken, body: {'firebaseIdToken': await _tryFbToken()});
    if (res['ok'] != true) return res['error']?.toString() ?? 'Gagal memutar game.';
    if (res['discountVoucher'] != null && ((res['discountVoucher'] as num).toInt()) > 0) {
      extraStoreDiscount = (res['discountVoucher'] as num).toInt();
    }
    await sendPushNotification(
      targetPhone: currentUser!.phone,
      title: 'Spin & Win',
      body: res['message']?.toString() ?? 'Hadiah mini game sudah masuk.',
      data: {'type': 'loyalty', 'action': 'spin'},
    );
    notifyListeners();
    return res['message']?.toString() ?? 'Spin selesai!';
  }

  Future<ServiceOrder> addNewService({
    required String custPhone, required String custName, required String brand, required String deviceType,
    required String complaint, required String repairAction, required int cost, required int warrantyDays,
    String paymentStatus = 'Belum Bayar', int paidAmount = 0, String beforePhotoUrl = '', String afterPhotoUrl = '',
    String branchName = '2S Service Pusat', String branchAddress = 'Jl. Contoh Alamat Toko No. 12',
    String technician = '', int laborCost = 0, int customerPartsCost = 0, int discount = 0,
    String voucherCode = '', String voucherTitle = '', String voucherKind = '', int voucherDiscount = 0,
    bool isCostConfirmed = true, String paymentMethod = 'Cash / Tunai', DateTime? estimatedCompletionAt,
    List<WarrantyPartItem> warrantyItems = const [],
  }) async {
    final trimmed = custPhone.trim().toUpperCase(), isTemp = trimmed.startsWith('TEMP-'), phone = isTemp ? trimmed : normalizePhone(custPhone), finalName = custName.trim().isEmpty ? 'Member 2S' : custName.trim();
    if (isTemp || phone.length >= 9) {
      final userRef = _db.collection('users').doc(phone);
      if (!(await userRef.get()).exists) {
        final suffix = phone.length >= 4 ? phone.substring(phone.length - 4) : phone;
        await userRef.set({'name': finalName, 'phone': phone, 'photoUrl': '', 'passwordHash': '', 'isTempAccount': isTemp, 'isWaVerified': false, 'email': '', 'isEmailVerified': false, 'emailMissionClaimed': false, 'points': 150, 'gameCoins': 100, 'affiliateBalance': 0, 'totalAffiliateWithdrawn': 0, 'referralCode': '2S-$suffix', 'checkInStreak': 0, 'createdByCashier': true, 'createdAt': FieldValue.serverTimestamp()});
      }
    }

    final now = DateTime.now();
    final yymmdd = '${(now.year % 100).toString().padLeft(2, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final prefix = 'SRV-$yymmdd-';
    int seq = services.where((s) => s.id.startsWith(prefix)).length + 1;
    String serviceId = '$prefix${seq.toString().padLeft(3, '0')}';
    while ((await _db.collection('services').doc(serviceId).get()).exists) { seq++; serviceId = '$prefix${seq.toString().padLeft(3, '0')}'; }
    final inv = 'SV$yymmdd${seq.toString().padLeft(3, '0')}';
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random(), claimCode = List.generate(6, (_) => chars[rnd.nextInt(chars.length)]).join(), finalPaid = paymentStatus == 'Lunas' ? cost : (paymentStatus == 'Belum Bayar' ? 0 : paidAmount), fullDevice = '$brand $deviceType'.trim();
    final wSerialized = warrantyItems.map((w) => {'componentName': w.componentName, 'durationDays': w.durationDays, 'terms': w.terms}).toList();
    final initialHistory = [{'title': 'Service Diterima', 'timestamp': Timestamp.fromDate(now), 'note': 'Unit diterima di $branchName', 'isDone': true, 'isActive': true}];

    await _db.collection('services').doc(serviceId).set({
      'serviceId': serviceId, 'invoiceNo': inv, 'customerPhone': phone, 'customerName': finalName, 'brand': brand.trim(), 'deviceType': deviceType.trim(), 'deviceName': fullDevice.isEmpty ? 'Handphone' : fullDevice,
      'complaint': complaint.trim(), 'replacedPart': repairAction.trim(), 'beforePhotoUrl': beforePhotoUrl, 'photoUrl': beforePhotoUrl, 'afterPhotoUrl': afterPhotoUrl,
      'claimCode': claimCode, 'claimUsed': false, 'paymentStatus': paymentStatus, 'paidAmount': finalPaid, 'sparepartCost': 0, 'sparepartSource': 'Kas Toko', 'sparepartNote': '', 'techNote': '',
      'branchName': branchName, 'branchAddress': branchAddress, 'technician': technician.trim(), 'paymentMethod': paymentMethod, 'laborCost': laborCost, 'customerPartsCost': customerPartsCost,
      'discount': discount,
      'voucherCode': voucherCode.trim().toUpperCase(),
      'voucherTitle': voucherTitle.trim(),
      'voucherKind': voucherKind.trim(),
      'voucherDiscount': voucherDiscount,
      'isCostConfirmed': isCostConfirmed, 'estimatedCompletionAt': estimatedCompletionAt != null ? Timestamp.fromDate(estimatedCompletionAt) : null, 'completedAt': null,
      'warrantyItems': wSerialized, 'statusHistory': initialHistory, 'status': 'Diterima', 'totalCost': cost, 'warrantyDays': warrantyDays, 'warrantyClaimed': false, 'pointsAwarded': false, 'createdAt': Timestamp.fromDate(now),
    });

    if (paymentStatus == 'Lunas' && isCostConfirmed && cost > 0) {
      await LoyaltyApiService.postAction('award_service_points', sessionToken: _sessionToken, body: {'serviceId': serviceId, 'firebaseIdToken': await _tryFbToken()});
    }

    return ServiceOrder(
      id: serviceId, invoiceNo: inv, customerPhone: phone, customerName: finalName, brand: brand.trim(), deviceType: deviceType.trim(), deviceName: fullDevice.isEmpty ? 'Handphone' : fullDevice,
      complaint: complaint.trim(), replacedPart: repairAction.trim(), beforePhotoUrl: beforePhotoUrl, afterPhotoUrl: afterPhotoUrl, claimCode: claimCode,
      paymentStatus: paymentStatus, paidAmount: finalPaid, branchName: branchName, branchAddress: branchAddress, technician: technician.trim(), paymentMethod: paymentMethod,
      laborCost: laborCost, customerPartsCost: customerPartsCost, discount: discount,
      voucherCode: voucherCode.trim().toUpperCase(), voucherTitle: voucherTitle.trim(), voucherKind: voucherKind.trim(), voucherDiscount: voucherDiscount,
      isCostConfirmed: isCostConfirmed, estimatedCompletionAt: estimatedCompletionAt,
      warrantyItems: warrantyItems, statusHistory: [ServiceStatusStep(title: 'Service Diterima', timestamp: now, note: 'Unit diterima di $branchName', isDone: true, isActive: true)],
      status: 'Diterima', totalCost: cost, createdAt: now, warrantyDays: warrantyDays,
    );
  }

  Future<void> updateServiceProgress(
    ServiceOrder s, {
    required String status, required String complaint, required String repairAction, required int totalCost, required int warrantyDays,
    required String paymentStatus, required int paidAmount, required String beforePhotoUrl, required String afterPhotoUrl,
    required int sparepartCost, required String sparepartSource, required String sparepartNote, required String techNote,
    String? technician, int? laborCost, int? customerPartsCost, int? discount,
    String? voucherCode, String? voucherTitle, String? voucherKind, int? voucherDiscount,
    bool? isCostConfirmed, String? paymentMethod, DateTime? estimatedCompletionAt, List<WarrantyPartItem>? warrantyItems,
  }) async {
    final normalizedPaid = paymentStatus == 'Lunas' ? totalCost : (paymentStatus == 'Belum Bayar' ? 0 : paidAmount);
    final now = DateTime.now();
    final updatedHist = s.statusHistory.map((h) => {'title': h.title, 'timestamp': h.timestamp != null ? Timestamp.fromDate(h.timestamp!) : null, 'note': h.note, 'isDone': true, 'isActive': false}).toList();
    if (s.status != status || updatedHist.isEmpty) {
      updatedHist.add({'title': status, 'timestamp': Timestamp.fromDate(now), 'note': techNote.trim().isNotEmpty ? techNote.trim() : 'Status diperbarui ke $status', 'isDone': status == 'Selesai' || status == 'Diambil', 'isActive': true});
    }
    final confirmed = isCostConfirmed ?? (totalCost > 0);
    await _db.collection('services').doc(s.id).update({
      'status': status, 'complaint': complaint.trim(), 'replacedPart': repairAction.trim(), 'totalCost': totalCost, 'warrantyDays': warrantyDays,
      'paymentStatus': paymentStatus, 'paidAmount': normalizedPaid, 'beforePhotoUrl': beforePhotoUrl, 'photoUrl': beforePhotoUrl, 'afterPhotoUrl': afterPhotoUrl,
      'sparepartCost': sparepartCost, 'sparepartSource': sparepartSource, 'sparepartNote': sparepartNote.trim(), 'techNote': techNote.trim(), 'statusHistory': updatedHist,
      if (technician != null) 'technician': technician.trim(), if (laborCost != null) 'laborCost': laborCost,
      if (customerPartsCost != null) 'customerPartsCost': customerPartsCost, if (discount != null) 'discount': discount,
      if (voucherCode != null) 'voucherCode': voucherCode.trim().toUpperCase(),
      if (voucherTitle != null) 'voucherTitle': voucherTitle.trim(),
      if (voucherKind != null) 'voucherKind': voucherKind.trim(),
      if (voucherDiscount != null) 'voucherDiscount': voucherDiscount,
      'isCostConfirmed': confirmed,
      if (paymentMethod != null) 'paymentMethod': paymentStatus == 'Belum Bayar' ? '-' : paymentMethod,
      if (estimatedCompletionAt != null) 'estimatedCompletionAt': Timestamp.fromDate(estimatedCompletionAt),
      if (warrantyItems != null) 'warrantyItems': warrantyItems.map((w) => {'componentName': w.componentName, 'durationDays': w.durationDays, 'terms': w.terms}).toList(),
      if (status == 'Selesai' || status == 'Diambil') 'completedAt': Timestamp.fromDate(now),
    });

    if (status == 'Dibatalkan' && s.pointsAwarded && !s.pointsReversed) {
      await LoyaltyApiService.postAction('reverse_service_points', sessionToken: _sessionToken, body: {'serviceId': s.id, 'reason': 'Transaksi dibatalkan', 'firebaseIdToken': await _tryFbToken()});
    } else if (status != 'Dibatalkan' && paymentStatus == 'Lunas' && confirmed && totalCost > 0 && !s.pointsAwarded) {
      await LoyaltyApiService.postAction('award_service_points', sessionToken: _sessionToken, body: {'serviceId': s.id, 'firebaseIdToken': await _tryFbToken()});
    }
    if (s.status != status && s.customerPhone.isNotEmpty && !s.customerPhone.startsWith('TEMP-')) {
      await sendPushNotification(
        targetPhone: s.customerPhone,
        title: 'Update Status Servis',
        body: 'Nota ${s.invoiceNo}: status sekarang $status.',
        data: {'type': 'service_status', 'serviceId': s.id, 'status': status},
      );
    }
    notifyListeners();
  }

  Future<String?> updateServiceCustomerPhone(ServiceOrder s, String newRawPhone) async {
    final newPhone = normalizePhone(newRawPhone);
    if (newPhone.length < 9) return 'Nomor WA baru tidak valid.';
    final userRef = _db.collection('users').doc(newPhone);
    if (!(await userRef.get()).exists) {
      final suffix = newPhone.length >= 4 ? newPhone.substring(newPhone.length - 4) : newPhone;
      await userRef.set({'name': s.customerName.isEmpty ? 'Member 2S' : s.customerName, 'phone': newPhone, 'photoUrl': '', 'passwordHash': '', 'isWaVerified': false, 'email': '', 'isEmailVerified': false, 'emailMissionClaimed': false, 'points': 150, 'gameCoins': 100, 'affiliateBalance': 0, 'totalAffiliateWithdrawn': 0, 'referralCode': '2S-$suffix', 'checkInStreak': 0, 'createdByCashier': true, 'createdAt': FieldValue.serverTimestamp()});
    }
    await _db.collection('services').doc(s.id).update({'customerPhone': newPhone});
    return null;
  }

  Future<void> claimWarranty(ServiceOrder s) async => await _db.collection('services').doc(s.id).update({'warrantyClaimed': true});
  Future<void> addProduct({required String name, required String category, required int price, required int discountPercent, required int stock, String photoUrl = ''}) async => await _db.collection('products').add({'name': name.trim(), 'category': category.trim().isEmpty ? 'Aksesoris' : category.trim(), 'price': price, 'discountPercent': discountPercent.clamp(0, 90), 'stock': stock, 'photoUrl': photoUrl});
  Future<void> deleteProduct(String productId) async => await _db.collection('products').doc(productId).delete();
  Future<void> addVoucher({required String code, required int discountAmount, required int minSpend, String title = '', String description = '', String terms = '', String applicableTo = 'Semua', int pointCost = 0, int validDays = 30, int maxPerUser = 1, int quota = -1}) async {
    await _db.collection('vouchers').add({
      'code': code.trim().toUpperCase(), 'title': title.trim().isEmpty ? 'Voucher Diskon ${code.trim().toUpperCase()}' : title.trim(),
      'description': description.trim(), 'terms': terms.trim(), 'applicableTo': applicableTo,
      'discountAmount': discountAmount, 'minSpend': minSpend, 'pointCost': pointCost, 'validDays': validDays,
      'maxPerUser': maxPerUser, 'quota': quota, 'redeemedCount': 0, 'isActive': true, 'createdAt': FieldValue.serverTimestamp(),
    });
  }

  VoucherItem? findValidVoucher(String rawCode, int subtotal) {
    final c = rawCode.trim().toUpperCase();
    if (c.isEmpty) return null;
    for (final v in vouchers) { if (v.isActive && v.code == c && subtotal >= v.minSpend) return v; }
    return null;
  }

  Future<String> checkoutProduct(StoreProduct p, {required bool usePoints, String voucherCode = '', String deliveryType = 'Ambil di Toko'}) async {
    if (currentUser == null) return 'Silakan login terlebih dahulu.';
    if (p.stock <= 0) return 'Maaf, stok ${p.name} sedang habis.';
    int total = p.finalPrice - extraStoreDiscount;
    final voucher = findValidVoucher(voucherCode, p.finalPrice);
    if (voucherCode.trim().isNotEmpty && voucher == null) return 'Kode voucher tidak valid atau belum memenuhi minimal belanja.';
    if (voucher != null) total -= voucher.discountAmount;
    if (total < 0) total = 0;

    final ordNo = '2S-ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    int usedPts = 0;
    if (usePoints && currentUser!.points > 0) {
      usedPts = (min(total, currentUser!.points * 100) / 100).floor();
      if (usedPts > 0) {
        final spendRes = await LoyaltyApiService.postAction('spend_points', sessionToken: _sessionToken, body: {'pointsToSpend': usedPts, 'referenceId': ordNo, 'description': 'Tukar Poin Beli ${p.name}', 'firebaseIdToken': await _tryFbToken()});
        if (spendRes['ok'] != true) return spendRes['error']?.toString() ?? 'Gagal tukar poin.';
        total -= usedPts * 100;
      }
    }

    await _db.collection('store_orders').add({'orderNo': ordNo, 'customerPhone': currentUser!.phone, 'customerName': currentUser!.name, 'productId': p.id, 'productName': p.name, 'finalTotal': total, 'pointsUsed': usedPts, 'voucherCode': voucher?.code ?? '', 'deliveryType': deliveryType, 'status': 'Menunggu', 'createdAt': FieldValue.serverTimestamp()});
    await _db.collection('products').doc(p.id).update({'stock': FieldValue.increment(-1)});
    if (extraStoreDiscount > 0) {
      extraStoreDiscount = 0;
      await _db.collection('users').doc(currentUser!.id).update({'extraGameStoreDiscount': 0});
    }
    await sendPushNotification(
      targetPhone: currentUser!.phone,
      title: 'Pesanan Berhasil Dibuat',
      body: 'Pesanan $ordNo sedang menunggu konfirmasi toko.',
      data: {'type': 'store_order', 'orderNo': ordNo, 'status': 'Menunggu'},
    );
    return 'Pesanan $ordNo berhasil! Total bayar: ${formatRupiah(total)}';
  }

  Future<void> updateStoreOrderStatus(StoreOrder o, String newStatus) async {
    await _db.collection('store_orders').doc(o.id).update({'status': newStatus});
    await sendPushNotification(
      targetPhone: o.customerPhone,
      title: 'Update Pesanan Store',
      body: 'Pesanan ${o.orderNo}: status sekarang $newStatus.',
      data: {'type': 'store_order', 'orderId': o.id, 'status': newStatus},
    );
  }

  Future<String?> seedDefaultLoyaltyConfigs() async {
    final res = await LoyaltyApiService.postAction('seed_default_configs', sessionToken: _sessionToken, body: {'firebaseIdToken': await _tryFbToken()});
    return res['ok'] == true ? null : (res['error']?.toString() ?? 'Gagal inisialisasi config.');
  }

  Future<String?> upsertMissionConfigAdmin(Map<String, dynamic> missionMap) async {
    final res = await LoyaltyApiService.postAction('admin_upsert_mission', sessionToken: _sessionToken, body: {'mission': missionMap, 'firebaseIdToken': await _tryFbToken()});
    return res['ok'] == true ? null : (res['error']?.toString() ?? 'Gagal simpan misi.');
  }

  Future<String?> updateCheckInConfigAdmin(CheckInConfig cfg) async {
    final res = await LoyaltyApiService.postAction('admin_update_checkin_config', sessionToken: _sessionToken, body: {'config': cfg.toMap(), 'firebaseIdToken': await _tryFbToken()});
    return res['ok'] == true ? null : (res['error']?.toString() ?? 'Gagal simpan konfigurasi check-in.');
  }

  Future<String?> adjustMemberPointsAdmin({required String targetPhone, required int points, required String description}) async {
    final res = await LoyaltyApiService.postAction('admin_adjust_points', sessionToken: _sessionToken, body: {'targetPhone': targetPhone, 'points': points, 'description': description, 'firebaseIdToken': await _tryFbToken()});
    if (res['ok'] == true) {
      await sendPushNotification(
        targetPhone: targetPhone,
        title: 'Poin Member Diperbarui',
        body: '$description. Perubahan: ${points >= 0 ? '+' : ''}$points poin.',
        data: {'type': 'loyalty', 'action': 'point_adjustment'},
      );
      return null;
    }
    return res['error']?.toString() ?? 'Gagal penyesuaian poin.';
  }

  @override
  void dispose() {
    for (final sub in [_otpSub, _splashSub, _homeHeaderSub, _checkInCfgSub, _missionCfgSub, _branchSub, _promoSub, _srvSub, _prodSub, _vouchSub, _eventVouchSub, _ordSub, _custSub, _ledgerSub, _userDocSub, _checkInsSub, _missionClaimSub, _pointTxSub, _refFriendSub, _withdrawSub, _myVouchersSub, _notificationsSub]) {
      sub?.cancel();
    }
    super.dispose();
  }
}
