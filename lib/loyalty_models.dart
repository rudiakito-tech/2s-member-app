enum MissionStatus {
  belumDimulai,
  sedangDiproses,
  selesai,
  rewardDiterima,
}

class CheckInConfig {
  final List<int> weeklyRewards; // Senin..Minggu [10,20,30,40,50,60,100]
  final int brokenStreakReward; // 10
  final int shareDailyReward; // 5
  final int serviceDailyBonusReward; // 10
  final int rupiahPerPoint; // 1000

  const CheckInConfig({
    this.weeklyRewards = const [10, 20, 30, 40, 50, 60, 100],
    this.brokenStreakReward = 10,
    this.shareDailyReward = 5,
    this.serviceDailyBonusReward = 10,
    this.rupiahPerPoint = 1000,
  });

  int get maxWeeklyTotal => weeklyRewards.fold(0, (a, b) => a + b);

  Map<String, dynamic> toMap() => {
        'weeklyRewards': weeklyRewards,
        'brokenStreakReward': brokenStreakReward,
        'shareDailyReward': shareDailyReward,
        'serviceDailyBonusReward': serviceDailyBonusReward,
        'rupiahPerPoint': rupiahPerPoint,
      };

  factory CheckInConfig.fromMap(Map<String, dynamic> d) {
    final rawList = (d['weeklyRewards'] as List?)?.map((e) => (e as num).toInt()).toList();
    return CheckInConfig(
      weeklyRewards: (rawList != null && rawList.length == 7) ? rawList : const [10, 20, 30, 40, 50, 60, 100],
      brokenStreakReward: ((d['brokenStreakReward'] ?? 10) as num).toInt(),
      shareDailyReward: ((d['shareDailyReward'] ?? 5) as num).toInt(),
      serviceDailyBonusReward: ((d['serviceDailyBonusReward'] ?? 10) as num).toInt(),
      rupiahPerPoint: ((d['rupiahPerPoint'] ?? 1000) as num).toInt(),
    );
  }
}

class CheckInRecord {
  final String dateKey; // YYYY-MM-DD (WITA)
  final String weekKey; // YYYY-MM-DD tanggal Senin (WITA)
  final int dayOfWeek; // 1 (Senin) .. 7 (Minggu)
  final int points;
  final bool isPerfectWeekSoFar;
  final bool isStreakBroken;
  final DateTime createdAt;

  const CheckInRecord({
    required this.dateKey,
    required this.weekKey,
    required this.dayOfWeek,
    required this.points,
    required this.isPerfectWeekSoFar,
    required this.isStreakBroken,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'dateKey': dateKey,
        'weekKey': weekKey,
        'dayOfWeek': dayOfWeek,
        'points': points,
        'isPerfectWeekSoFar': isPerfectWeekSoFar,
        'isStreakBroken': isStreakBroken,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

class CheckInDayEvaluation {
  final String dateKey;
  final String weekKey;
  final int dayOfWeek; // 1..7
  final bool alreadyCheckedInToday;
  final bool isStreakBroken;
  final int rewardIfCheckInNow;
  final Map<int, int> earnedByDay; // 1..7 -> points earned
  final Set<int> checkedDays; // 1..7
  final int totalEarnedThisWeek;

  const CheckInDayEvaluation({
    required this.dateKey,
    required this.weekKey,
    required this.dayOfWeek,
    required this.alreadyCheckedInToday,
    required this.isStreakBroken,
    required this.rewardIfCheckInNow,
    required this.earnedByDay,
    required this.checkedDays,
    required this.totalEarnedThisWeek,
  });

  bool get canCheckInToday => !alreadyCheckedInToday;
}

class MissionConfig {
  final String missionId;
  final String title;
  final String description;
  final String missionType; // 'permanent', 'daily', 'weekly', 'event', 'special'
  final String category; // 'Permanen', 'Harian', 'Mingguan', 'Event', 'Spesial'
  final String rewardType; // 'member_point'
  final int rewardAmount;
  final DateTime? startAt;
  final DateTime? endAt;
  final String resetType; // 'never', 'daily', 'weekly', 'monthly', 'custom'
  final int maxClaim;
  final bool isActive;
  final Map<String, dynamic> requirements;
  final String icon;
  final String bannerImage;
  final int sortOrder;

  const MissionConfig({
    required this.missionId,
    required this.title,
    required this.description,
    required this.missionType,
    required this.category,
    this.rewardType = 'member_point',
    required this.rewardAmount,
    this.startAt,
    this.endAt,
    required this.resetType,
    this.maxClaim = 1,
    this.isActive = true,
    this.requirements = const {},
    this.icon = 'flag',
    this.bannerImage = '',
    this.sortOrder = 0,
  });

  bool isWithinSchedule(DateTime serverNowUtc) {
    if (!isActive) return false;
    if (startAt != null && serverNowUtc.isBefore(startAt!.toUtc())) return false;
    if (endAt != null && serverNowUtc.isAfter(endAt!.toUtc())) return false;
    return true;
  }
}

class MissionViewItem {
  final MissionConfig config;
  final MissionStatus status;
  final int progressCurrent;
  final int progressTarget;
  final String periodKey;
  final DateTime? claimedAt;
  final String instruction;

  const MissionViewItem({
    required this.config,
    required this.status,
    required this.progressCurrent,
    required this.progressTarget,
    required this.periodKey,
    this.claimedAt,
    this.instruction = '',
  });

  bool get isClaimable => status == MissionStatus.selesai;
  bool get isClaimed => status == MissionStatus.rewardDiterima;
}

class PointTransaction {
  final String transactionId;
  final String userId;
  final String type; // 'credit', 'debit', 'adjustment'
  final String source; // 'check_in', 'permanent_mission', 'daily_mission', 'referral', 'service', 'event', 'admin_adjustment', 'voucher_redemption'
  final String referenceId;
  final String description;
  final int points;
  final int? balanceAfter;
  final DateTime createdAt;
  final String status; // 'completed', 'reversed'
  final String idempotencyKey;

  const PointTransaction({
    required this.transactionId,
    required this.userId,
    required this.type,
    required this.source,
    required this.referenceId,
    required this.description,
    required this.points,
    this.balanceAfter,
    required this.createdAt,
    this.status = 'completed',
    required this.idempotencyKey,
  });
}

class ServicePointCalculation {
  final int eligiblePaidAmount;
  final int transactionPoints;
  final int dailyMissionBonus;
  final int totalPointsAwarded;
  final String? rejectReason;

  const ServicePointCalculation({
    required this.eligiblePaidAmount,
    required this.transactionPoints,
    required this.dailyMissionBonus,
    required this.totalPointsAwarded,
    this.rejectReason,
  });
}

class ValidationResult {
  final bool ok;
  final String? error;
  const ValidationResult({required this.ok, this.error});
}
