import 'loyalty_models.dart';

class LoyaltyEngine {
  static const Duration witaOffset = Duration(hours: 8);

  /// Mengonversi waktu UTC/perangkat menjadi representasi kalender WITA (Asia/Makassar, UTC+8).
  static DateTime toWitaClock(DateTime dt) => dt.toUtc().add(witaOffset);

  static String formatDateKey(DateTime witaDate) {
    final y = witaDate.year.toString().padLeft(4, '0');
    final m = witaDate.month.toString().padLeft(2, '0');
    final d = witaDate.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime parseDateKey(String dateKey) {
    final parts = dateKey.split('-');
    return DateTime.utc(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
  }

  /// Awal hari kalender WITA (00:00 WITA) dalam bentuk tanggal murni.
  static DateTime witaDayOnly(DateTime dt) {
    final w = toWitaClock(dt);
    return DateTime.utc(w.year, w.month, w.day);
  }

  /// Tanggal Senin pada minggu yang sama (Senin = 1 .. Minggu = 7).
  static DateTime mondayOfWitaWeek(DateTime witaDay) {
    final clean = DateTime.utc(witaDay.year, witaDay.month, witaDay.day);
    return clean.subtract(Duration(days: clean.weekday - 1));
  }

  /// Key minggu berbasis tanggal Senin WITA agar konsisten lintas pergantian tahun.
  static String weekKeyForServerTime(DateTime serverUtc) {
    final day = witaDayOnly(serverUtc);
    return formatDateKey(mondayOfWitaWeek(day));
  }

  static String dateKeyForServerTime(DateTime serverUtc) => formatDateKey(witaDayOnly(serverUtc));

  /// Menghitung status streak dan reward check-in untuk hari target berdasarkan WITA.
  static CheckInDayEvaluation evaluateCheckIn({
    required DateTime serverTimeUtc,
    required Map<String, CheckInRecord> recordsByDateKey,
    CheckInConfig config = const CheckInConfig(),
  }) {
    final todayWita = witaDayOnly(serverTimeUtc);
    final todayKey = formatDateKey(todayWita);
    final monday = mondayOfWitaWeek(todayWita);
    final weekKey = formatDateKey(monday);
    final dayOfWeek = todayWita.weekday; // 1=Senin .. 7=Minggu

    final checkedDays = <int>{};
    final earnedByDay = <int, int>{};
    int totalWeek = 0;

    for (int d = 1; d <= 7; d++) {
      final key = formatDateKey(monday.add(Duration(days: d - 1)));
      final rec = recordsByDateKey[key];
      if (rec != null) {
        checkedDays.add(d);
        earnedByDay[d] = rec.points;
        totalWeek += rec.points;
      }
    }

    final alreadyCheckedToday = checkedDays.contains(dayOfWeek);

    // Cek apakah ada hari sebelumnya (Senin s/d kemarin) yang bolong di minggu berjalan
    bool missedAnyPreviousDay = false;
    for (int d = 1; d < dayOfWeek; d++) {
      if (!checkedDays.contains(d)) {
        missedAnyPreviousDay = true;
        break;
      }
    }

    final int rewardNow;
    if (alreadyCheckedToday) {
      rewardNow = 0;
    } else if (missedAnyPreviousDay) {
      rewardNow = config.brokenStreakReward; // Tetap 10 sampai Minggu
    } else {
      rewardNow = config.weeklyRewards[dayOfWeek - 1]; // 10,20,30,40,50,60,100
    }

    return CheckInDayEvaluation(
      dateKey: todayKey,
      weekKey: weekKey,
      dayOfWeek: dayOfWeek,
      alreadyCheckedInToday: alreadyCheckedToday,
      isStreakBroken: missedAnyPreviousDay,
      rewardIfCheckInNow: rewardNow,
      earnedByDay: earnedByDay,
      checkedDays: checkedDays,
      totalEarnedThisWeek: totalWeek,
    );
  }

  /// Periode reset misi berdasarkan waktu server WITA.
  static String missionPeriodKey(MissionConfig cfg, DateTime serverTimeUtc) {
    final w = witaDayOnly(serverTimeUtc);
    switch (cfg.resetType) {
      case 'never':
        return 'permanent';
      case 'daily':
        return formatDateKey(w); // Reset tepat 00:00 WITA
      case 'weekly':
        return formatDateKey(mondayOfWitaWeek(w)); // Reset Senin 00:00 WITA
      case 'monthly':
        return '${w.year.toString().padLeft(4, '0')}-${w.month.toString().padLeft(2, '0')}';
      default:
        return 'custom_${cfg.missionId}';
    }
  }

  static String missionClaimDocId(MissionConfig cfg, DateTime serverTimeUtc) =>
      '${cfg.missionId}_${missionPeriodKey(cfg, serverTimeUtc)}';

  /// Validasi klaim misi (anti double claim permanen & harian).
  static ValidationResult validateMissionClaim({
    required MissionConfig mission,
    required DateTime serverTimeUtc,
    required bool requirementMet,
    required Set<String> existingClaimIds,
  }) {
    if (!mission.isWithinSchedule(serverTimeUtc)) {
      return const ValidationResult(ok: false, error: 'Misi tidak aktif atau di luar periode.');
    }
    if (!requirementMet) {
      return const ValidationResult(ok: false, error: 'Syarat misi belum terpenuhi.');
    }
    final claimId = missionClaimDocId(mission, serverTimeUtc);
    if (existingClaimIds.contains(claimId)) {
      return ValidationResult(
        ok: false,
        error: mission.resetType == 'never'
            ? 'Misi permanen sudah pernah diklaim.'
            : 'Misi periode ini sudah diklaim.',
      );
    }
    return const ValidationResult(ok: true);
  }

  /// Validasi kelengkapan profil untuk misi permanen Lengkapi Profil (+30 poin).
  static ValidationResult validateProfileCompleteness({
    required String name,
    required String phone,
    required bool isWaVerified,
    required DateTime? birthDate,
    required String cityOrAddress,
  }) {
    final cleanName = name.trim();
    if (cleanName.isEmpty || cleanName.toLowerCase() == 'member 2s' || cleanName.toLowerCase().startsWith('tamu')) {
      return const ValidationResult(ok: false, error: 'Nama lengkap belum diisi.');
    }
    if (!isWaVerified || phone.startsWith('TEMP-') || phone.replaceAll(RegExp(r'\D'), '').length < 9) {
      return const ValidationResult(ok: false, error: 'Nomor WhatsApp harus valid & terverifikasi.');
    }
    if (birthDate == null) {
      return const ValidationResult(ok: false, error: 'Tanggal lahir wajib diisi.');
    }
    if (cityOrAddress.trim().length < 3) {
      return const ValidationResult(ok: false, error: 'Kota / alamat wajib diisi.');
    }
    return const ValidationResult(ok: true);
  }

  /// Validasi verifikasi email untuk misi permanen (+50 poin).
  static ValidationResult validateEmailVerification({
    required String email,
    required bool firebaseEmailVerified,
  }) {
    if (!email.trim().contains('@') || !firebaseEmailVerified) {
      return const ValidationResult(ok: false, error: 'Email belum terverifikasi di Firebase Auth.');
    }
    return const ValidationResult(ok: true);
  }

  /// Validasi referral (anti self-referral, anti double referral, anti kode tidak valid).
  static ValidationResult validateReferralUse({
    required String currentUserId,
    required String currentUserReferralCode,
    required String? currentUserReferredBy,
    required String inputCode,
    required String? matchedReferrerUserId,
  }) {
    final code = inputCode.trim().toUpperCase();
    if (code.isEmpty) {
      return const ValidationResult(ok: false, error: 'Kode referral tidak boleh kosong.');
    }
    if (currentUserReferredBy != null && currentUserReferredBy.trim().isNotEmpty) {
      return const ValidationResult(ok: false, error: 'Akun sudah pernah terhubung dengan kode referral.');
    }
    if (code == currentUserReferralCode.trim().toUpperCase()) {
      return const ValidationResult(ok: false, error: 'Tidak boleh menggunakan kode referral sendiri.');
    }
    if (matchedReferrerUserId == null || matchedReferrerUserId.isEmpty) {
      return const ValidationResult(ok: false, error: 'Kode referral tidak ditemukan.');
    }
    if (matchedReferrerUserId == currentUserId) {
      return const ValidationResult(ok: false, error: 'Tidak boleh melakukan referral ke akun sendiri.');
    }
    return const ValidationResult(ok: true);
  }

  /// Perhitungan poin transaksi service (Rp1.000 = 1 poin, floor) + bonus harian (+10, maks 1x/hari).
  static ServicePointCalculation calculateServicePoints({
    required String status,
    required String paymentStatus,
    required bool isCostConfirmed,
    required int totalCost,
    required int paidAmount,
    required bool alreadyAwardedForThisService,
    required bool alreadyClaimedDailyServiceBonusToday,
    CheckInConfig config = const CheckInConfig(),
  }) {
    if (alreadyAwardedForThisService) {
      return const ServicePointCalculation(
        eligiblePaidAmount: 0,
        transactionPoints: 0,
        dailyMissionBonus: 0,
        totalPointsAwarded: 0,
        rejectReason: 'Transaksi service ini sudah pernah memperoleh poin.',
      );
    }

    final s = status.trim().toLowerCase();
    if (s == 'dibatalkan' || s == 'batal') {
      return const ServicePointCalculation(
        eligiblePaidAmount: 0,
        transactionPoints: 0,
        dailyMissionBonus: 0,
        totalPointsAwarded: 0,
        rejectReason: 'Transaksi dibatalkan tidak menghasilkan poin.',
      );
    }

    if (!isCostConfirmed) {
      return const ServicePointCalculation(
        eligiblePaidAmount: 0,
        transactionPoints: 0,
        dailyMissionBonus: 0,
        totalPointsAwarded: 0,
        rejectReason: 'Biaya masih estimasi dan belum dikonfirmasi.',
      );
    }

    if (paymentStatus != 'Lunas') {
      return const ServicePointCalculation(
        eligiblePaidAmount: 0,
        transactionPoints: 0,
        dailyMissionBonus: 0,
        totalPointsAwarded: 0,
        rejectReason: 'Pembayaran belum lunas / belum final.',
      );
    }

    final effectivePaid = paidAmount > 0 ? paidAmount : totalCost;
    if (effectivePaid <= 0) {
      return const ServicePointCalculation(
        eligiblePaidAmount: 0,
        transactionPoints: 0,
        dailyMissionBonus: 0,
        totalPointsAwarded: 0,
        rejectReason: 'Nominal pembayaran tidak valid.',
      );
    }

    final txPoints = effectivePaid ~/ config.rupiahPerPoint;
    final bonus = (txPoints > 0 && !alreadyClaimedDailyServiceBonusToday) ? config.serviceDailyBonusReward : 0;

    return ServicePointCalculation(
      eligiblePaidAmount: effectivePaid,
      transactionPoints: txPoints,
      dailyMissionBonus: bonus,
      totalPointsAwarded: txPoints + bonus,
    );
  }

  /// Koreksi poin jika transaksi dibatalkan/refund setelah poin sempat diberikan.
  static int calculateServiceRefundCorrection({required int previouslyAwardedPoints}) {
    if (previouslyAwardedPoints <= 0) return 0;
    return -previouslyAwardedPoints;
  }

  /// Daftar konfigurasi awal misi permanen & harian sesuai aturan sistem.
  static List<MissionConfig> defaultMissionConfigs() => const [
        MissionConfig(
          missionId: 'perm_verify_email',
          title: 'Verifikasi Email',
          description: 'Verifikasi alamat email Gmail melalui Firebase Authentication untuk mengamankan akun 2S Member.',
          missionType: 'permanent',
          category: 'Permanen',
          rewardAmount: 50,
          resetType: 'never',
          sortOrder: 1,
          icon: 'mail',
        ),
        MissionConfig(
          missionId: 'perm_complete_profile',
          title: 'Lengkapi Profil',
          description: 'Lengkapi Nama Lengkap, No. WA terverifikasi, Tanggal Lahir, dan Kota/Alamat.',
          missionType: 'permanent',
          category: 'Permanen',
          rewardAmount: 30,
          resetType: 'never',
          sortOrder: 2,
          icon: 'person',
        ),
        MissionConfig(
          missionId: 'perm_profile_photo',
          title: 'Pasang Foto Profil',
          description: 'Pasang foto profil pribadi agar akun lebih mudah dikenali.',
          missionType: 'permanent',
          category: 'Permanen',
          rewardAmount: 20,
          resetType: 'never',
          sortOrder: 3,
          icon: 'camera',
        ),
        MissionConfig(
          missionId: 'perm_first_referral',
          title: 'Ajak Teman Pertama',
          description: 'Ajak minimal 1 teman bergabung menggunakan kode referral milikmu hingga terverifikasi.',
          missionType: 'permanent',
          category: 'Permanen',
          rewardAmount: 100,
          resetType: 'never',
          sortOrder: 4,
          icon: 'group_add',
        ),
        MissionConfig(
          missionId: 'perm_use_referral',
          title: 'Gunakan Kode Referral Teman',
          description: 'Masukkan kode referral milik teman yang valid (hanya 1x per akun).',
          missionType: 'permanent',
          category: 'Permanen',
          rewardAmount: 50,
          resetType: 'never',
          sortOrder: 5,
          icon: 'card_giftcard',
        ),
        MissionConfig(
          missionId: 'daily_share_app',
          title: 'Bagikan 2S Member',
          description: 'Bagikan aplikasi 2S Member kepada teman (maksimal 1x per hari).',
          missionType: 'daily',
          category: 'Harian',
          rewardAmount: 5,
          resetType: 'daily',
          sortOrder: 1,
          icon: 'share',
        ),
        MissionConfig(
          missionId: 'daily_service_bonus',
          title: 'Gunakan Layanan Service',
          description: 'Selesaikan transaksi service terkonfirmasi di cabang 2S untuk bonus harian.',
          missionType: 'daily',
          category: 'Harian',
          rewardAmount: 10,
          resetType: 'daily',
          sortOrder: 2,
          icon: 'build',
        ),
      ];
}
