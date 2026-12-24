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

class HomeHeaderConfig {
  final bool isActive;
  final String imageUrl;
  final String title;
  final String actionType; // 'none', 'internal', 'url'
  final String actionTarget;
  final int spacerHeight;

  const HomeHeaderConfig({
    this.isActive = false,
    this.imageUrl = '',
    this.title = '',
    this.actionType = 'none',
    this.actionTarget = '',
    this.spacerHeight = 140,
  });

  bool get hasActiveBanner => isActive && imageUrl.trim().isNotEmpty;

  Map<String, dynamic> toMap() => {
        'isActive': isActive,
        'imageUrl': imageUrl,
        'title': title,
        'actionType': actionType,
        'actionTarget': actionTarget,
        'spacerHeight': spacerHeight,
      };

  factory HomeHeaderConfig.fromMap(Map<String, dynamic> d) => HomeHeaderConfig(
        isActive: d['isActive'] ?? false,
        imageUrl: (d['imageUrl'] ?? '').toString(),
        title: (d['title'] ?? '').toString(),
        actionType: (d['actionType'] ?? 'none').toString(),
        actionTarget: (d['actionTarget'] ?? '').toString(),
        spacerHeight: ((d['spacerHeight'] ?? 140) as num).toInt().clamp(110, 190),
      );
}

class BranchItem {
  final String id, name, address, phone, hours;
  final double latitude, longitude;
  final bool isActive;
  final int sortOrder;
  final String photoUrl, city, storeArea, description, mapsUrl;
  final bool isMainBranch;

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
  final String id, withdrawalNo, userId, userName, userPhone;
  final int amount;
  final String paymentMethod, accountNumber, accountHolderName, status, adminNote, proofPhotoUrl;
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
  int affiliateBalance, totalAffiliateWithdrawn;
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
  final String voucherCode, voucherTitle, voucherKind;
  String status;
  final int totalCost, paidAmount, sparepartCost, warrantyDays, laborCost, customerPartsCost, discount, voucherDiscount, awardedPointsAmount;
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
    this.voucherCode = '',
    this.voucherTitle = '',
    this.voucherKind = '',
    this.voucherDiscount = 0,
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
  bool get hasVoucher => voucherCode.trim().isNotEmpty || voucherDiscount > 0;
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

/// Voucher yang tersedia di Store (dapat ditukar dengan Member Point sesuai ketentuan)
class VoucherItem {
  final String id, code, title, description, terms, applicableTo;
  final int discountAmount, minSpend, pointCost, validDays, maxPerUser, quota, redeemedCount;
  final bool isActive;

  VoucherItem({
    required this.id,
    required this.code,
    this.title = '',
    this.description = '',
    this.terms = '',
    this.applicableTo = 'Semua',
    required this.discountAmount,
    required this.minSpend,
    this.pointCost = 0,
    this.validDays = 30,
    this.maxPerUser = 1,
    this.quota = -1,
    this.redeemedCount = 0,
    this.isActive = true,
  });

  String get displayTitle => title.trim().isNotEmpty ? title.trim() : 'Voucher Diskon $code';
  bool get hasQuota => quota < 0 || redeemedCount < quota;
}

/// Voucher yang sudah dimiliki oleh Member (Tersedia / Sudah Digunakan / Kadaluarsa)
class UserVoucher {
  final String id, voucherId, code, title, description, terms, applicableTo, status, usedRef;
  final int discountAmount, minSpend, pointsSpent;
  final DateTime redeemedAt, expiresAt;
  final DateTime? usedAt;

  const UserVoucher({
    required this.id,
    required this.voucherId,
    required this.code,
    required this.title,
    this.description = '',
    this.terms = '',
    this.applicableTo = 'Semua',
    required this.discountAmount,
    required this.minSpend,
    this.pointsSpent = 0,
    required this.status,
    this.usedRef = '',
    required this.redeemedAt,
    required this.expiresAt,
    this.usedAt,
  });

  bool get isUsed => status == 'used';
  bool get isExpired => !isUsed && DateTime.now().isAfter(expiresAt);
  bool get isAvailable => status == 'available' && !isExpired;
  String get statusLabel => isUsed ? 'Sudah Digunakan' : (isExpired ? 'Kadaluarsa' : 'Tersedia');
}

/// Voucher Diskon Event / Promo Umum (tidak harus tersimpan di akun member)
class EventVoucher {
  final String id, code, title, description, terms, applicableTo;
  final int discountAmount, minSpend, quota, usedCount, maxPerUser;
  final bool memberOnly, isActive;
  final DateTime? startAt, expiresAt, createdAt;

  const EventVoucher({
    required this.id,
    required this.code,
    required this.title,
    this.description = '',
    this.terms = '',
    this.applicableTo = 'Servis',
    required this.discountAmount,
    this.minSpend = 0,
    this.quota = -1,
    this.usedCount = 0,
    this.maxPerUser = 1,
    this.memberOnly = false,
    this.isActive = true,
    this.startAt,
    this.expiresAt,
    this.createdAt,
  });

  bool get hasQuota => quota < 0 || usedCount < quota;
  bool get isExpired => expiresAt != null && DateTime.now().isAfter(expiresAt!);
  bool get isStarted => startAt == null || !DateTime.now().isBefore(startAt!);
  bool get isCurrentlyValid => isActive && isStarted && !isExpired && hasQuota;
}

/// Representasi voucher terpilih pada nota/detail service (baik voucher akun member maupun voucher event)
class AppliedServiceVoucher {
  final String id;
  final String kind; // 'user' | 'event'
  final String code;
  final String title;
  final String applicableTo;
  final int discountAmount;
  final int minSpend;
  final String ownerPhone;

  const AppliedServiceVoucher({
    required this.id,
    required this.kind,
    required this.code,
    required this.title,
    this.applicableTo = 'Semua',
    required this.discountAmount,
    this.minSpend = 0,
    this.ownerPhone = '',
  });

  bool get isEvent => kind == 'event';
  bool get isUserVoucher => kind == 'user';
}

class AppNotificationItem {
  final String id, title, body, type;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final bool isRead;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.data = const {},
    required this.createdAt,
    this.isRead = false,
  });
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
