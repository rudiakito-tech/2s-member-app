class SplashConfig {
  final String type, mediaUrl, title;
  final int durationSeconds;
  const SplashConfig({this.type = 'default', this.mediaUrl = '', this.title = '', this.durationSeconds = 3});
  Map<String, dynamic> toMap() => {'type': type, 'mediaUrl': mediaUrl, 'title': title, 'durationSeconds': durationSeconds};
  factory SplashConfig.fromMap(Map<String, dynamic> d) => SplashConfig(
        type: (d['type'] ?? 'default').toString(),
        mediaUrl: (d['mediaUrl'] ?? '').toString(),
        title: (d['title'] ?? '').toString(),
        durationSeconds: ((d['durationSeconds'] ?? 3) as num).toInt().clamp(2, 6),
      );
}

class BranchItem {
  final String id, name, address, phone, hours;
  final double latitude, longitude;
  final bool isActive;
  final int sortOrder;
  final String photoUrl;
  final String city;
  final bool isMainBranch;
  final String storeArea;
  final String description;
  final String mapsUrl;

  const BranchItem({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    required this.hours,
    required this.latitude,
    required this.longitude,
    this.isActive = true,
    this.sortOrder = 0,
    this.photoUrl = '',
    this.city = 'Banjarmasin',
    this.isMainBranch = false,
    this.storeArea = '50 m²',
    this.description = '',
    this.mapsUrl = '',
  });
}

class AffiliateWithdrawal {
  final String id;
  final String withdrawalNo;
  final String userId;
  final String userName;
  final String userPhone;
  final int amount; // dalam Rupiah
  final String paymentMethod; // DANA, GoPay, ShopeePay, BCA, BRI, dll.
  final String accountNumber; // No HP E-wallet atau No Rekening
  final String accountHolderName; // Nama pemilik rekening
  final String status; // 'Menunggu', 'Diproses', 'Selesai', 'Ditolak'
  final String adminNote;
  final String proofPhotoUrl;
  final DateTime createdAt;
  final DateTime? processedAt;

  const AffiliateWithdrawal({
    required this.id,
    required this.withdrawalNo,
    required this.userId,
    required this.userName,
    required this.userPhone,
    required this.amount,
    required this.paymentMethod,
    required this.accountNumber,
    required this.accountHolderName,
    required this.status,
    this.adminNote = '',
    this.proofPhotoUrl = '',
    required this.createdAt,
    this.processedAt,
  });

  bool get isPending => status == 'Menunggu';
  bool get isCompleted => status == 'Selesai';
  bool get isRejected => status == 'Ditolak';
}

class PromoBannerItem {
  final String id, title, subtitle, description, tag, imageUrl, terms, validUntil, actionType, actionLabel, actionTarget;
  final bool isActive;
  final int sortOrder;
  final DateTime? startAt, endAt;
  final DateTime createdAt;

  PromoBannerItem({
    required this.id,
    required this.title,
    required this.subtitle,
    this.description = '',
    this.tag = 'PROMO',
    this.imageUrl = '',
    this.terms = '',
    this.validUntil = '',
    this.actionType = 'none',
    this.actionLabel = '',
    this.actionTarget = '',
    this.isActive = true,
    this.sortOrder = 0,
    this.startAt,
    this.endAt,
    required this.createdAt,
  });

  String get targetType => actionType;
  String get targetId => actionTarget;

  bool get isCurrentlyScheduled {
    if (!isActive) return false;
    final now = DateTime.now();
    if (startAt != null && now.isBefore(startAt!)) return false;
    if (endAt != null && now.isAfter(endAt!)) return false;
    return true;
  }
}

class MemberUser {
  String id, name, phone, email, photoUrl, referralCode, claimedMissionDate;
  String birthDate, city, gender, referredBy, lastCheckInDateKey, lastSpinDateKey;
  bool isEmailVerified, isWaVerified, emailMissionClaimed, profileCompleted, firstReferralRewarded;
  int points, gameCoins, checkInStreak, totalCheckIns, extraGameStoreDiscount;
  int affiliateBalance; // Saldo komisi siap tarik (Rp)
  int totalAffiliateWithdrawn; // Total komisi yang sudah pernah ditarik (Rp)
  DateTime? lastCheckInDate, lastSpinDate;
  List<String> claimedDailyMissions;

  MemberUser({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    this.photoUrl = '',
    this.isEmailVerified = false,
    this.isWaVerified = true,
    this.emailMissionClaimed = false,
    this.points = 150,
    this.gameCoins = 100,
    this.affiliateBalance = 0,
    this.totalAffiliateWithdrawn = 0,
    required this.referralCode,
    this.checkInStreak = 0,
    this.totalCheckIns = 0,
    this.birthDate = '',
    this.city = '',
    this.gender = '',
    this.profileCompleted = false,
    this.referredBy = '',
    this.firstReferralRewarded = false,
    this.lastCheckInDateKey = '',
    this.lastSpinDateKey = '',
    this.extraGameStoreDiscount = 0,
    this.lastCheckInDate,
    this.lastSpinDate,
    this.claimedMissionDate = '',
    this.claimedDailyMissions = const [],
  });

  DateTime? get birthDateParsed => birthDate.isEmpty ? null : DateTime.tryParse(birthDate);
  String get tier => points >= 2000 ? 'Platinum' : (points >= 1000 ? 'Gold' : (points >= 400 ? 'Silver' : 'Bronze'));
}

class WarrantyPartItem {
  final String componentName;
  final int durationDays;
  final String terms;
  const WarrantyPartItem({
    required this.componentName,
    required this.durationDays,
    this.terms = 'Berlaku khusus kerusakan atau komponen yang sama, bukan akibat jatuh/terkena cairan.',
  });
}

class ServiceStatusStep {
  final String title;
  final DateTime? timestamp;
  final String note;
  final bool isDone;
  final bool isActive;
  const ServiceStatusStep({
    required this.title,
    this.timestamp,
    this.note = '',
    this.isDone = false,
    this.isActive = false,
  });
}

class ServiceOrder {
  final String id, invoiceNo, customerPhone, customerName, brand, deviceType, deviceName, complaint, replacedPart;
  final String beforePhotoUrl, afterPhotoUrl, claimCode, paymentStatus, sparepartSource, sparepartNote, techNote;
  final String branchName, branchAddress, technician, paymentMethod;
  String status;
  final int totalCost, paidAmount, sparepartCost, warrantyDays, laborCost, customerPartsCost, discount, awardedPointsAmount;
  final DateTime createdAt;
  final DateTime? estimatedCompletionAt, completedAt;
  final bool isCostConfirmed, pointsReversed;
  final List<WarrantyPartItem> warrantyItems;
  final List<ServiceStatusStep> statusHistory;
  bool warrantyClaimed, claimUsed, pointsAwarded;

  ServiceOrder({
    required this.id,
    required this.invoiceNo,
    required this.customerPhone,
    this.customerName = '',
    this.brand = '',
    this.deviceType = '',
    required this.deviceName,
    required this.complaint,
    required this.replacedPart,
    this.beforePhotoUrl = '',
    this.afterPhotoUrl = '',
    this.claimCode = '',
    this.claimUsed = false,
    this.paymentStatus = 'Belum Bayar',
    this.paidAmount = 0,
    this.sparepartCost = 0,
    this.sparepartSource = 'Kas Toko',
    this.sparepartNote = '',
    this.techNote = '',
    this.branchName = '2S Service Pusat',
    this.branchAddress = 'Jl. Contoh Alamat Toko No. 12',
    this.technician = '',
    this.paymentMethod = '-',
    this.laborCost = 0,
    this.customerPartsCost = 0,
    this.discount = 0,
    this.estimatedCompletionAt,
    this.completedAt,
    this.isCostConfirmed = true,
    this.warrantyItems = const [],
    this.statusHistory = const [],
    required this.status,
    required this.totalCost,
    required this.createdAt,
    this.warrantyDays = 30,
    this.warrantyClaimed = false,
    this.pointsAwarded = false,
    this.awardedPointsAmount = 0,
    this.pointsReversed = false,
  });

  String get fullDeviceName => '$brand $deviceType'.trim().isNotEmpty ? '$brand $deviceType'.trim() : deviceName;
  int get remainingPayment => paymentStatus == 'Lunas' ? 0 : ((totalCost - paidAmount) < 0 ? 0 : (totalCost - paidAmount));
  DateTime get warrantyExpiredAt => (completedAt ?? createdAt).add(Duration(days: warrantyDays));
  int get remainingWarrantyDays {
    final diff = warrantyExpiredAt.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }
}

class StoreProduct {
  final String id, name, category, photoUrl;
  final int price, discountPercent, stock;
  StoreProduct({required this.id, required this.name, required this.category, required this.price, this.discountPercent = 0, this.stock = 10, this.photoUrl = ''});
  int get finalPrice => (price * (100 - discountPercent) / 100).round();
}

class VoucherItem {
  final String id, code;
  final int discountAmount, minSpend;
  final bool isActive;
  VoucherItem({required this.id, required this.code, required this.discountAmount, required this.minSpend, this.isActive = true});
}

class StoreOrder {
  final String id, orderNo, customerPhone, customerName, productName, voucherCode, deliveryType;
  String status;
  final int finalTotal, pointsUsed;
  final DateTime createdAt;
  StoreOrder({required this.id, required this.orderNo, required this.customerPhone, required this.customerName, required this.productName, required this.finalTotal, this.pointsUsed = 0, this.voucherCode = '', required this.deliveryType, required this.status, required this.createdAt});
}

class CashLedgerItem {
  final String id, title, type;
  final int amount;
  final String category, note;
  final DateTime createdAt;
  CashLedgerItem({required this.id, required this.title, required this.type, required this.amount, required this.category, this.note = '', required this.createdAt});
}

class PointHistory {
  final String title, source;
  final int amount;
  final int? balanceAfter;
  final DateTime date;
  PointHistory(this.title, this.amount, this.date, {this.source = 'other', this.balanceAfter});
}

class OtpStartResult {
  final String? code, expectedPhone, error;
  OtpStartResult({this.code, this.expectedPhone, this.error});
}

class GoogleAuthResult {
  final bool loggedIn, needsWaRegistration;
  final String? email, name, error;
  GoogleAuthResult({this.loggedIn = false, this.needsWaRegistration = false, this.email, this.name, this.error});
}
