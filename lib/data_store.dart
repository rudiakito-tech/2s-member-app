import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_config.dart';
import 'models.dart';
export 'models.dart';

class AppDataController extends ChangeNotifier {
  static const List<String> serviceStages = ['Diterima', 'Dicek', 'Diperbaiki', 'Selesai', 'Diambil', 'Dibatalkan'];

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  SplashConfig splashConfig = const SplashConfig();
  MemberUser? currentUser;
  bool isInitialized = false;
  int extraStoreDiscount = 0;

  bool _googleReady = false, _seededProducts = false, _seededPromos = false;
  String? pendingGoogleEmail, pendingGoogleName, pendingRegisterPhotoUrl, verifiedResetPhone;

  StreamSubscription<DocumentSnapshot>? _otpSub, _splashSub;
  StreamSubscription<QuerySnapshot>? _srvSub, _prodSub, _vouchSub, _ordSub, _promoSub, _custSub, _ledgerSub;

  List<PromoBannerItem> promos = [];
  List<ServiceOrder> services = [];
  List<StoreProduct> products = [];
  List<VoucherItem> vouchers = [];
  List<StoreOrder> storeOrders = [];
  List<PointHistory> pointHistories = [];
  List<Map<String, dynamic>> leaderboard = [];
  List<MemberUser> allCustomers = [];
  List<CashLedgerItem> cashLedgers = [];

  bool get isGuest => currentUser == null;
  bool get canUseAdmin => !isGuest && AppConfig.adminWaNumbers.contains(currentUser!.phone);

  // ADMIN MODE LANGSUNG OTOMATIS & PERMANEN JIKA NOMOR TERDAFTAR SEBAGAI ADMIN
  bool get isAdminMode => canUseAdmin;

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

  // SISA KAS TUNAI REAL-TIME DI LACI TOKO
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
      if (isNonCashPayment(s.paymentMethod)) {
        srvNonCashIn += paid;
      } else {
        srvCashIn += paid;
      }
      if (s.sparepartSource == 'Kas Toko') {
        spCash += s.sparepartCost;
      } else if (s.sparepartSource == 'TF dari Owner') {
        spOwner += s.sparepartCost;
      } else if (s.sparepartCost > 0) {
        spCash += s.sparepartCost;
      }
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
    final cashDrawerDelta = cashInDrawer - cashOutDrawer;

    return {
      'srvCashIn': srvCashIn,
      'srvNonCashIn': srvNonCashIn,
      'ledIn': ledIn,
      'grossIncome': grossIncome,
      'spCash': spCash,
      'spOwner': spOwner,
      'ledOut': ledOut,
      'totalExpense': totalExpense,
      'netProfit': netProfit,
      'ledOwner': ledOwner,
      'ledSetor': ledSetor,
      'cashInDrawer': cashInDrawer,
      'cashOutDrawer': cashOutDrawer,
      'cashDrawerDelta': cashDrawerDelta,
    };
  }

  String normalizeStage(String raw) {
    if (serviceStages.contains(raw)) return raw;
    if (raw == 'Batal') return 'Dibatalkan';
    if (raw == 'Dikerjakan') return 'Diperbaiki';
    return 'Diterima';
  }

  String get todayKey {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  bool _isSameDay(DateTime? d) => d != null && d.year == DateTime.now().year && d.month == DateTime.now().month && d.day == DateTime.now().day;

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

  String formatDateTime(DateTime dt) => '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} • ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String buildWaOtpMessage(String code) => '*Konfirmasi Akun 2S Member*\n\nPesan ini digunakan untuk mengonfirmasi kepemilikan nomor WhatsApp akun Anda. Setelah mengirim pesan ini, silakan buka kembali aplikasi *2S Member*.\n\nKode Verifikasi: *$code*';

  List<MemberUser> searchCustomersRealtime(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return allCustomers.where((m) => !m.id.startsWith('TEMP-')).take(25).toList();
    final digits = rawQuery.replaceAll(RegExp(r'\D'), '');
    final altDigits = digits.startsWith('0') && digits.length > 1 ? '62${digits.substring(1)}' : digits;
    return allCustomers.where((m) {
      if (m.id.startsWith('TEMP-')) return false;
      if (digits.isNotEmpty) {
        if (m.phone.contains(digits) || m.phone.contains(altDigits)) return true;
      }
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
      int commissionPts = 0;
      for (final h in pointHistories) {
        if (h.title.startsWith('Komisi Affiliate')) commissionPts += h.amount;
      }
      return {'total': total, 'success': success, 'commission': commissionPts * 100};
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
        notifyListeners();
      }
      _listenSplashConfig();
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

  Future<void> updateSplashConfig(SplashConfig cfg) async {
    splashConfig = cfg;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('2s_splash_config', jsonEncode(cfg.toMap()));
    await _db.collection('app_settings').doc('splash').set({...cfg.toMap(), 'updatedAt': FieldValue.serverTimestamp()});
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
          sortOrder: ((d['sortOrder'] ?? 0) as num).toInt(),
          startAt: (d['startAt'] as Timestamp?)?.toDate(),
          endAt: (d['endAt'] as Timestamp?)?.toDate(),
          isActive: d['isActive'] ?? true, createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        );
      }).toList()
        ..sort((a, b) {
          final cmp = a.sortOrder.compareTo(b.sortOrder);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        });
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
      'imageUrl': imageUrl, 'terms': terms, 'validUntil': validUntil,
      'actionType': actionType, 'actionLabel': actionLabel, 'actionTarget': actionTarget,
      'sortOrder': sortOrder,
      'startAt': startAt != null ? Timestamp.fromDate(startAt) : null,
      'endAt': endAt != null ? Timestamp.fromDate(endAt) : null,
      'isActive': isActive,
    };
    if (id != null && id.isNotEmpty) { await _db.collection('promos').doc(id).update(payload); }
    else { await _db.collection('promos').add({...payload, 'createdAt': FieldValue.serverTimestamp()}); }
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
    _vouchSub = _db.collection('vouchers').snapshots().listen((snap) {
      vouchers = snap.docs.map((doc) {
        final d = doc.data();
        return VoucherItem(id: doc.id, code: (d['code'] ?? '').toString().toUpperCase(), discountAmount: (d['discountAmount'] ?? 0) as int, minSpend: (d['minSpend'] ?? 0) as int, isActive: d['isActive'] ?? true);
      }).toList();
      notifyListeners();
    });
  }

  void _listenAllCustomers() {
    _custSub?.cancel();
    _custSub = _db.collection('users').limit(500).snapshots().listen((snap) {
      allCustomers = snap.docs.map((doc) {
        final d = doc.data();
        return MemberUser(
          id: doc.id,
          name: d['name'] ?? 'Member 2S',
          phone: (d['phone'] ?? doc.id).toString(),
          email: d['email'] ?? '',
          photoUrl: d['photoUrl'] ?? '',
          isEmailVerified: d['isEmailVerified'] ?? false,
          isWaVerified: d['isWaVerified'] ?? false,
          points: (d['points'] ?? 0) as int,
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
          id: doc.id,
          title: (d['title'] ?? '-').toString(),
          type: (d['type'] ?? 'OUT').toString(),
          amount: ((d['amount'] ?? 0) as num).toInt(),
          category: (d['category'] ?? 'Lainnya').toString(),
          note: (d['note'] ?? '').toString(),
          createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        );
      }).toList();
      notifyListeners();
    });
  }

  Future<void> addCashLedger({
    required String title,
    required String type,
    required int amount,
    required String category,
    String note = '',
    DateTime? createdAt,
  }) async {
    final dt = createdAt ?? DateTime.now();
    await _db.collection('cash_ledgers').add({
      'title': title.trim(),
      'type': type,
      'amount': amount,
      'category': category.trim(),
      'note': note.trim(),
      'createdBy': currentUser?.name ?? 'Admin',
      'createdAt': Timestamp.fromDate(dt),
    });
  }

  Future<void> deleteCashLedger(String id) async {
    await _db.collection('cash_ledgers').doc(id).delete();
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
    final prefs = await SharedPreferences.getInstance();
    if (rememberMe) { await prefs.setString('2s_logged_phone', phone); } else { await prefs.remove('2s_logged_phone'); }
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
      final userDoc = q.docs.first, prefs = await SharedPreferences.getInstance();
      if (rememberMe) { await prefs.setString('2s_logged_phone', userDoc.id); } else { await prefs.remove('2s_logged_phone'); }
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
      await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      final email = account.email.trim().toLowerCase();
      final q = await _db.collection('users').where('email', isEqualTo: email).limit(1).get();
      if (q.docs.isNotEmpty) {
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
    if (AppConfig.googleWebClientId.contains('ISI_WEB_CLIENT_ID')) {
      return 'googleWebClientId di app_config.dart belum diisi!';
    }
    try {
      if (!_googleReady) {
        await GoogleSignIn.instance.initialize(serverClientId: AppConfig.googleWebClientId);
        _googleReady = true;
      }
      final GoogleSignInAccount? account = await GoogleSignIn.instance.authenticate();
      if (account == null) return 'Verifikasi Google dibatalkan.';

      final idToken = account.authentication.idToken;
      if (idToken != null) {
        try {
          await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
        } catch (_) {}
      }

      final email = account.email.trim().toLowerCase();
      final q = await _db.collection('users').where('email', isEqualTo: email).limit(1).get();
      if (q.docs.isNotEmpty && q.docs.first.id != currentUser!.id) {
        return 'Email $email sudah digunakan oleh akun member lain.';
      }

      await markEmailVerifiedInDb(email);
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return 'Verifikasi Google dibatalkan.';
      return 'Gagal menghubungkan Google: ${e.description ?? e.code.name}';
    } catch (e) {
      return 'Error verifikasi Google: $e';
    }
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
        await userRef.set({'name': finalName, 'phone': phone, 'photoUrl': '', 'passwordHash': passHash, 'isWaVerified': true, 'email': '', 'isEmailVerified': false, 'emailMissionClaimed': false, 'points': bonusTransferPts, 'referralCode': '2S-$suffix', 'checkInStreak': 0, 'lastCheckInDate': null, 'lastSpinDate': null, 'claimedMissionDate': '', 'claimedDailyMissions': [], 'createdAt': FieldValue.serverTimestamp()});
        await userRef.collection('point_histories').add({'title': 'Klaim Nota & Aktivasi Akun 2S', 'amount': bonusTransferPts, 'date': FieldValue.serverTimestamp()});
      } else { await userRef.update({'passwordHash': passHash, 'isWaVerified': true}); }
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
        if (refSnap.docs.isNotEmpty) {
          validReferrerCode = refCode; startPts += 50;
          await refSnap.docs.first.reference.update({'points': FieldValue.increment(100)});
          await refSnap.docs.first.reference.collection('point_histories').add({'title': 'Komisi Affiliate ($name)', 'amount': 100, 'date': FieldValue.serverTimestamp()});
        }
      }
      final hasGoogle = pendingGoogleEmail != null && pendingGoogleEmail!.isNotEmpty;
      if (hasGoogle) startPts += 50;
      await userRef.set({
        'name': name, 'phone': phone, 'photoUrl': pendingRegisterPhotoUrl ?? (doc.data()?['photoUrl'] ?? ''), 'passwordHash': passHash, 'isWaVerified': true,
        'email': hasGoogle ? pendingGoogleEmail : (doc.data()?['email'] ?? ''), 'isEmailVerified': hasGoogle ? true : (doc.data()?['isEmailVerified'] ?? false),
        'emailMissionClaimed': doc.data()?['emailMissionClaimed'] ?? false, 'points': doc.exists ? (doc.data()?['points'] ?? startPts) : startPts,
        'referralCode': doc.data()?['referralCode'] ?? '2S-$suffix', 'referredBy': validReferrerCode, 'checkInStreak': doc.data()?['checkInStreak'] ?? 0,
        'lastCheckInDate': doc.data()?['lastCheckInDate'], 'lastSpinDate': doc.data()?['lastSpinDate'], 'claimedMissionDate': doc.data()?['claimedMissionDate'] ?? '',
        'claimedDailyMissions': doc.data()?['claimedDailyMissions'] ?? [], 'createdAt': doc.data()?['createdAt'] ?? FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (!doc.exists) await userRef.collection('point_histories').add({'title': hasGoogle ? 'Bonus Daftar + Google Terverifikasi' : 'Bonus Member Baru 2S', 'amount': startPts, 'date': FieldValue.serverTimestamp()});
      pendingGoogleEmail = null; pendingGoogleName = null; pendingRegisterPhotoUrl = null;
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

  // AUTO-SET ISADMINMODE JIKA NOMOR ADMIN LOGIN
  Future<void> _applyLoggedInUser(String phone, Map<String, dynamic> d) async {
    final savedDate = (d['claimedMissionDate'] ?? '').toString();
    final List<String> dailyList = savedDate == todayKey ? List<String>.from(d['claimedDailyMissions'] ?? []) : <String>[];
    currentUser = MemberUser(id: phone, name: d['name'] ?? 'Member 2S', phone: phone, email: d['email'] ?? '', photoUrl: d['photoUrl'] ?? '', isEmailVerified: d['isEmailVerified'] ?? false, isWaVerified: d['isWaVerified'] ?? true, emailMissionClaimed: d['emailMissionClaimed'] ?? false, points: (d['points'] ?? 150) as int, referralCode: d['referralCode'] ?? '2S-$phone', checkInStreak: (d['checkInStreak'] ?? 0) as int, lastCheckInDate: (d['lastCheckInDate'] as Timestamp?)?.toDate(), lastSpinDate: (d['lastSpinDate'] as Timestamp?)?.toDate(), claimedMissionDate: todayKey, claimedDailyMissions: dailyList);

    await _loadUserHistories(); await _loadLeaderboard(); _listenServices(); _listenStoreOrders();
    if (isAdminMode) {
      _listenAllCustomers();
      _listenCashLedgers();
    }
    notifyListeners();
  }

  Future<void> updateProfilePhoto(String url) async {
    if (currentUser == null) return;
    currentUser!.photoUrl = url;
    await _db.collection('users').doc(currentUser!.id).update({'photoUrl': url});
    notifyListeners();
  }

  Future<MemberUser?> lookupMemberByPhone(String rawInput) async {
    var clean = rawInput.trim();
    if (clean.startsWith('2SMEMBER|')) clean = clean.replaceFirst('2SMEMBER|', '');
    final isTemp = clean.toUpperCase().startsWith('TEMP-'), phone = isTemp ? clean.toUpperCase() : normalizePhone(clean);
    if (!isTemp && phone.length < 9) return null;
    final doc = await _db.collection('users').doc(phone).get();
    if (!doc.exists) return null;
    final d = doc.data()!;
    return MemberUser(id: phone, name: d['name'] ?? 'Member 2S', phone: phone, email: d['email'] ?? '', photoUrl: d['photoUrl'] ?? '', isEmailVerified: d['isEmailVerified'] ?? false, isWaVerified: d['isWaVerified'] ?? true, points: (d['points'] ?? 0) as int, referralCode: d['referralCode'] ?? '2S-$phone');
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('2s_logged_phone');
    try { await FirebaseAuth.instance.signOut(); if (_googleReady) await GoogleSignIn.instance.signOut(); } catch (_) {}
    await _srvSub?.cancel(); await _ordSub?.cancel(); await _custSub?.cancel(); await _ledgerSub?.cancel();
    currentUser = null; services = []; storeOrders = []; pointHistories = []; allCustomers = []; cashLedgers = [];
    notifyListeners();
  }

  void _listenServices() {
    _srvSub?.cancel();
    _srvSub = _db.collection('services').orderBy('createdAt', descending: true).snapshots().listen((snap) {
      services = snap.docs.map((doc) {
        final d = doc.data();
        final rawW = (d['warrantyItems'] as List?) ?? [];
        final wItems = rawW.map((e) => WarrantyPartItem(componentName: e['componentName'] ?? '-', durationDays: (e['durationDays'] ?? 0) as int, terms: e['terms'] ?? 'Berlaku untuk kerusakan atau komponen yang sama.')).toList();
        final rawH = (d['statusHistory'] as List?) ?? [];
        final hItems = rawH.map((e) => ServiceStatusStep(title: e['title'] ?? '-', timestamp: (e['timestamp'] as Timestamp?)?.toDate(), note: e['note'] ?? '', isDone: e['isDone'] ?? false, isActive: e['isActive'] ?? false)).toList();

        return ServiceOrder(
          id: doc.id, invoiceNo: d['invoiceNo'] ?? '-', customerPhone: d['customerPhone'] ?? '', customerName: d['customerName'] ?? '',
          brand: d['brand'] ?? '', deviceType: d['deviceType'] ?? '', deviceName: d['deviceName'] ?? '-', complaint: d['complaint'] ?? '-', replacedPart: d['replacedPart'] ?? '-',
          beforePhotoUrl: (d['beforePhotoUrl'] ?? d['photoUrl'] ?? '').toString(), afterPhotoUrl: (d['afterPhotoUrl'] ?? '').toString(),
          claimCode: d['claimCode'] ?? '', claimUsed: d['claimUsed'] ?? false, paymentStatus: d['paymentStatus'] ?? 'Belum Bayar', paidAmount: (d['paidAmount'] ?? 0) as int,
          sparepartCost: (d['sparepartCost'] ?? 0) as int, sparepartSource: d['sparepartSource'] ?? 'Kas Toko', sparepartNote: d['sparepartNote'] ?? '', techNote: d['techNote'] ?? '',
          branchName: d['branchName'] ?? '2S Service Pusat', branchAddress: d['branchAddress'] ?? 'Jl. Contoh Alamat Toko No. 12', technician: d['technician'] ?? '',
          paymentMethod: d['paymentMethod'] ?? '-', laborCost: (d['laborCost'] ?? 0) as int, customerPartsCost: (d['customerPartsCost'] ?? 0) as int, discount: (d['discount'] ?? 0) as int,
          isCostConfirmed: d['isCostConfirmed'] ?? true, estimatedCompletionAt: (d['estimatedCompletionAt'] as Timestamp?)?.toDate(), completedAt: (d['completedAt'] as Timestamp?)?.toDate(),
          warrantyItems: wItems, statusHistory: hItems, status: normalizeStage((d['status'] ?? 'Diterima').toString()), totalCost: (d['totalCost'] ?? 0) as int,
          createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(), warrantyDays: (d['warrantyDays'] ?? 30) as int,
          warrantyClaimed: d['warrantyClaimed'] ?? false, pointsAwarded: d['pointsAwarded'] ?? false,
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

  Future<void> _loadUserHistories() async {
    if (currentUser == null) return;
    final snap = await _db.collection('users').doc(currentUser!.id).collection('point_histories').orderBy('date', descending: true).limit(20).get();
    pointHistories = snap.docs.map((doc) { final d = doc.data(); return PointHistory(d['title'] ?? 'Poin', (d['amount'] ?? 0) as int, (d['date'] as Timestamp?)?.toDate() ?? DateTime.now()); }).toList();
  }

  Future<void> _loadLeaderboard() async {
    final snap = await _db.collection('users').orderBy('points', descending: true).limit(10).get();
    leaderboard = snap.docs.map((doc) { final d = doc.data(), pts = (d['points'] ?? 0) as int; return {'name': d['name'] ?? 'Member', 'points': pts, 'tier': pts >= 2000 ? 'Platinum' : (pts >= 1000 ? 'Gold' : (pts >= 400 ? 'Silver' : 'Bronze'))}; }).toList();
  }

  Future<bool> checkEmailVerificationStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    await user.reload();
    final refreshed = FirebaseAuth.instance.currentUser;
    if (refreshed != null && refreshed.emailVerified) { await markEmailVerifiedInDb((refreshed.email ?? '').toLowerCase()); return true; }
    return false;
  }

  Future<void> markEmailVerifiedInDb(String email) async {
    if (currentUser == null) return;
    currentUser!.email = email.toLowerCase();
    currentUser!.isEmailVerified = true;
    await _db.collection('users').doc(currentUser!.id).update({'email': email.toLowerCase(), 'isEmailVerified': true});
    if (!currentUser!.emailMissionClaimed) {
      await claimMission('m_email', 50, 'Verifikasi Akun Gmail');
    } else {
      notifyListeners();
    }
  }

  bool canCheckInToday() => currentUser != null && !_isSameDay(currentUser!.lastCheckInDate);
  bool canSpinFreeToday() => currentUser != null && !_isSameDay(currentUser!.lastSpinDate);
  bool isMissionClaimed(String id) => currentUser != null && (id == 'm_email' ? currentUser!.emailMissionClaimed : (currentUser!.claimedMissionDate == todayKey && currentUser!.claimedDailyMissions.contains(id)));
  bool isMissionCompleted(String id) => currentUser != null && (id == 'm_email' ? currentUser!.isEmailVerified : (id == 'm_checkin' ? !canCheckInToday() : (id == 'm_spin' ? !canSpinFreeToday() : false)));

  Future<void> claimMission(String id, int reward, String title) async {
    if (currentUser == null) return;
    if (id == 'm_email') {
      if (currentUser!.emailMissionClaimed) return;
      currentUser!.emailMissionClaimed = true;
      await _db.collection('users').doc(currentUser!.id).update({'emailMissionClaimed': true});
    } else {
      if (isMissionClaimed(id) || !isMissionCompleted(id)) return;
      currentUser!.claimedDailyMissions = currentUser!.claimedMissionDate != todayKey ? [id] : [...currentUser!.claimedDailyMissions, id];
      currentUser!.claimedMissionDate = todayKey;
      await _db.collection('users').doc(currentUser!.id).update({'claimedMissionDate': todayKey, 'claimedDailyMissions': currentUser!.claimedDailyMissions});
    }
    await addPoints(reward, 'Klaim Misi: $title');
  }

  Future<int> performDailyCheckIn() async {
    if (currentUser == null || !canCheckInToday()) return 0;
    currentUser!.checkInStreak = (currentUser!.checkInStreak % 7) + 1; currentUser!.lastCheckInDate = DateTime.now();
    final reward = 15 + (currentUser!.checkInStreak * 5);
    await _db.collection('users').doc(currentUser!.id).update({'checkInStreak': currentUser!.checkInStreak, 'lastCheckInDate': Timestamp.fromDate(currentUser!.lastCheckInDate!)});
    await addPoints(reward, 'Check-in Hari ke-${currentUser!.checkInStreak}');
    return reward;
  }

  Future<String> spinWheelReward() async {
    if (currentUser == null) return '';
    if (!canSpinFreeToday()) {
      if (currentUser!.points < 20) return 'Poin tidak cukup (butuh 20 poin)';
      await addPoints(-20, 'Tiket Putar Mini Game');
    } else {
      currentUser!.lastSpinDate = DateTime.now();
      await _db.collection('users').doc(currentUser!.id).update({'lastSpinDate': Timestamp.fromDate(currentUser!.lastSpinDate!)});
    }
    final win = [10, 25, 50, 100, 0][Random().nextInt(5)];
    if (win == 0) { extraStoreDiscount = 15000; notifyListeners(); return 'Menang Voucher Diskon Store Rp 15.000!'; }
    await addPoints(win, 'Hadiah Mini Game Spin Wheel');
    return 'Selamat! Dapat +$win Poin!';
  }

  Future<void> addPoints(int amount, String title) async {
    if (currentUser == null) return;
    currentUser!.points += amount;
    pointHistories.insert(0, PointHistory(title, amount, DateTime.now()));
    await _db.collection('users').doc(currentUser!.id).update({'points': FieldValue.increment(amount)});
    await _db.collection('users').doc(currentUser!.id).collection('point_histories').add({'title': title, 'amount': amount, 'date': FieldValue.serverTimestamp()});
    await _loadLeaderboard(); notifyListeners();
  }

  Future<ServiceOrder> addNewService({
    required String custPhone, required String custName, required String brand, required String deviceType,
    required String complaint, required String repairAction, required int cost, required int warrantyDays,
    String paymentStatus = 'Belum Bayar', int paidAmount = 0, String beforePhotoUrl = '', String afterPhotoUrl = '',
    String branchName = '2S Service Pusat', String branchAddress = 'Jl. Contoh Alamat Toko No. 12',
    String technician = '', int laborCost = 0, int customerPartsCost = 0, int discount = 0,
    bool isCostConfirmed = true, String paymentMethod = 'Cash / Tunai', DateTime? estimatedCompletionAt,
    List<WarrantyPartItem> warrantyItems = const [],
  }) async {
    final trimmed = custPhone.trim().toUpperCase(), isTemp = trimmed.startsWith('TEMP-'), phone = isTemp ? trimmed : normalizePhone(custPhone), finalName = custName.trim().isEmpty ? 'Member 2S' : custName.trim();
    if (isTemp || phone.length >= 9) {
      final userRef = _db.collection('users').doc(phone);
      if (!(await userRef.get()).exists) {
        final suffix = phone.length >= 4 ? phone.substring(phone.length - 4) : phone;
        await userRef.set({'name': finalName, 'phone': phone, 'photoUrl': '', 'passwordHash': '', 'isTempAccount': isTemp, 'isWaVerified': false, 'email': '', 'isEmailVerified': false, 'emailMissionClaimed': false, 'points': 150, 'referralCode': '2S-$suffix', 'checkInStreak': 0, 'lastCheckInDate': null, 'lastSpinDate': null, 'claimedMissionDate': '', 'claimedDailyMissions': [], 'createdByCashier': true, 'createdAt': FieldValue.serverTimestamp()});
        await userRef.collection('point_histories').add({'title': 'Bonus Member Baru (Terdaftar via Nota)', 'amount': 150, 'date': FieldValue.serverTimestamp()});
      }
    }

    final now = DateTime.now();
    final yymmdd = '${(now.year % 100).toString().padLeft(2, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final prefix = 'SRV-$yymmdd-';
    int seq = services.where((s) => s.id.startsWith(prefix)).length + 1;
    String serviceId = '$prefix${seq.toString().padLeft(3, '0')}';
    while ((await _db.collection('services').doc(serviceId).get()).exists) {
      seq++;
      serviceId = '$prefix${seq.toString().padLeft(3, '0')}';
    }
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
      'discount': discount, 'isCostConfirmed': isCostConfirmed, 'estimatedCompletionAt': estimatedCompletionAt != null ? Timestamp.fromDate(estimatedCompletionAt) : null, 'completedAt': null,
      'warrantyItems': wSerialized, 'statusHistory': initialHistory, 'status': 'Diterima', 'totalCost': cost, 'warrantyDays': warrantyDays, 'warrantyClaimed': false, 'pointsAwarded': false, 'createdAt': Timestamp.fromDate(now),
    });

    return ServiceOrder(
      id: serviceId, invoiceNo: inv, customerPhone: phone, customerName: finalName, brand: brand.trim(), deviceType: deviceType.trim(), deviceName: fullDevice.isEmpty ? 'Handphone' : fullDevice,
      complaint: complaint.trim(), replacedPart: repairAction.trim(), beforePhotoUrl: beforePhotoUrl, afterPhotoUrl: afterPhotoUrl, claimCode: claimCode,
      paymentStatus: paymentStatus, paidAmount: finalPaid, branchName: branchName, branchAddress: branchAddress, technician: technician.trim(), paymentMethod: paymentMethod,
      laborCost: laborCost, customerPartsCost: customerPartsCost, discount: discount, isCostConfirmed: isCostConfirmed, estimatedCompletionAt: estimatedCompletionAt,
      warrantyItems: warrantyItems, statusHistory: [ServiceStatusStep(title: 'Service Diterima', timestamp: now, note: 'Unit diterima di $branchName', isDone: true, isActive: true)],
      status: 'Diterima', totalCost: cost, createdAt: now, warrantyDays: warrantyDays,
    );
  }

  Future<void> updateServiceProgress(
    ServiceOrder s, {
    required String status, required String complaint, required String repairAction, required int totalCost, required int warrantyDays,
    required String paymentStatus, required int paidAmount, required String beforePhotoUrl, required String afterPhotoUrl,
    required int sparepartCost, required String sparepartSource, required String sparepartNote, required String techNote,
    String? technician, int? laborCost, int? customerPartsCost, int? discount, bool? isCostConfirmed,
    String? paymentMethod, DateTime? estimatedCompletionAt, List<WarrantyPartItem>? warrantyItems,
  }) async {
    final normalizedPaid = paymentStatus == 'Lunas' ? totalCost : (paymentStatus == 'Belum Bayar' ? 0 : paidAmount);
    final now = DateTime.now();
    final updatedHist = s.statusHistory.map((h) => {'title': h.title, 'timestamp': h.timestamp != null ? Timestamp.fromDate(h.timestamp!) : null, 'note': h.note, 'isDone': true, 'isActive': false}).toList();
    if (s.status != status || updatedHist.isEmpty) {
      updatedHist.add({'title': status, 'timestamp': Timestamp.fromDate(now), 'note': techNote.trim().isNotEmpty ? techNote.trim() : 'Status diperbarui ke $status', 'isDone': status == 'Selesai' || status == 'Diambil', 'isActive': true});
    }
    final payload = <String, dynamic>{
      'status': status, 'complaint': complaint.trim(), 'replacedPart': repairAction.trim(), 'totalCost': totalCost, 'warrantyDays': warrantyDays,
      'paymentStatus': paymentStatus, 'paidAmount': normalizedPaid, 'beforePhotoUrl': beforePhotoUrl, 'photoUrl': beforePhotoUrl, 'afterPhotoUrl': afterPhotoUrl,
      'sparepartCost': sparepartCost, 'sparepartSource': sparepartSource, 'sparepartNote': sparepartNote.trim(), 'techNote': techNote.trim(),
      'statusHistory': updatedHist,
      if (technician != null) 'technician': technician.trim(),
      if (laborCost != null) 'laborCost': laborCost,
      if (customerPartsCost != null) 'customerPartsCost': customerPartsCost,
      if (discount != null) 'discount': discount,
      if (isCostConfirmed != null) 'isCostConfirmed': isCostConfirmed else 'isCostConfirmed': totalCost > 0,
      if (paymentMethod != null) 'paymentMethod': paymentStatus == 'Belum Bayar' ? '-' : paymentMethod,
      if (estimatedCompletionAt != null) 'estimatedCompletionAt': Timestamp.fromDate(estimatedCompletionAt),
      if (warrantyItems != null) 'warrantyItems': warrantyItems.map((w) => {'componentName': w.componentName, 'durationDays': w.durationDays, 'terms': w.terms}).toList(),
      if (status == 'Selesai' || status == 'Diambil') 'completedAt': Timestamp.fromDate(now),
    };
    await _db.collection('services').doc(s.id).update(payload);
    if ((status == 'Selesai' || status == 'Diambil') && !s.pointsAwarded && s.customerPhone.isNotEmpty) {
      await _db.collection('services').doc(s.id).update({'pointsAwarded': true});
      await _db.collection('users').doc(s.customerPhone).set({'points': FieldValue.increment(50)}, SetOptions(merge: true));
      if (s.customerPhone == currentUser?.id) { currentUser!.points += 50; pointHistories.insert(0, PointHistory('Poin Servis ${s.invoiceNo}', 50, now)); }
    }
    notifyListeners();
  }

  Future<String?> updateServiceCustomerPhone(ServiceOrder s, String newRawPhone) async {
    final newPhone = normalizePhone(newRawPhone);
    if (newPhone.length < 9) return 'Nomor WA baru tidak valid.';
    final userRef = _db.collection('users').doc(newPhone);
    if (!(await userRef.get()).exists) {
      final suffix = newPhone.length >= 4 ? newPhone.substring(newPhone.length - 4) : newPhone;
      await userRef.set({'name': s.customerName.isEmpty ? 'Member 2S' : s.customerName, 'phone': newPhone, 'photoUrl': '', 'passwordHash': '', 'isWaVerified': false, 'email': '', 'isEmailVerified': false, 'emailMissionClaimed': false, 'points': 150, 'referralCode': '2S-$suffix', 'checkInStreak': 0, 'createdByCashier': true, 'createdAt': FieldValue.serverTimestamp()});
    }
    await _db.collection('services').doc(s.id).update({'customerPhone': newPhone});
    return null;
  }

  Future<void> claimWarranty(ServiceOrder s) async => await _db.collection('services').doc(s.id).update({'warrantyClaimed': true});
  Future<void> addProduct({required String name, required String category, required int price, required int discountPercent, required int stock, String photoUrl = ''}) async => await _db.collection('products').add({'name': name.trim(), 'category': category.trim().isEmpty ? 'Aksesoris' : category.trim(), 'price': price, 'discountPercent': discountPercent.clamp(0, 90), 'stock': stock, 'photoUrl': photoUrl});
  Future<void> deleteProduct(String productId) async => await _db.collection('products').doc(productId).delete();
  Future<void> addVoucher({required String code, required int discountAmount, required int minSpend}) async => await _db.collection('vouchers').add({'code': code.trim().toUpperCase(), 'discountAmount': discountAmount, 'minSpend': minSpend, 'isActive': true});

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
    int usedPts = 0;
    if (usePoints && currentUser!.points > 0) {
      usedPts = (min(total, currentUser!.points * 100) / 100).floor();
      total -= usedPts * 100;
      if (usedPts > 0) await addPoints(-usedPts, 'Tukar Poin Beli ${p.name}');
    }
    final ordNo = '2S-ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    await _db.collection('store_orders').add({'orderNo': ordNo, 'customerPhone': currentUser!.phone, 'customerName': currentUser!.name, 'productId': p.id, 'productName': p.name, 'finalTotal': total, 'pointsUsed': usedPts, 'voucherCode': voucher?.code ?? '', 'deliveryType': deliveryType, 'status': 'Menunggu', 'createdAt': FieldValue.serverTimestamp()});
    await _db.collection('products').doc(p.id).update({'stock': FieldValue.increment(-1)});
    extraStoreDiscount = 0;
    await addPoints(20, 'Cashback Poin Order $ordNo');
    return 'Pesanan $ordNo berhasil! Total bayar: ${formatRupiah(total)}';
  }

  Future<void> updateStoreOrderStatus(StoreOrder o, String newStatus) async => await _db.collection('store_orders').doc(o.id).update({'status': newStatus});

  @override
  void dispose() {
    _otpSub?.cancel(); _splashSub?.cancel(); _promoSub?.cancel(); _srvSub?.cancel(); _prodSub?.cancel(); _vouchSub?.cancel(); _ordSub?.cancel(); _custSub?.cancel(); _ledgerSub?.cancel();
    super.dispose();
  }
}
