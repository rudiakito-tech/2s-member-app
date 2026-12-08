import 'package:flutter_test/flutter_test.dart';
import 'package:member_2s/loyalty_engine.dart';
import 'package:member_2s/loyalty_models.dart';

void main() {
  // Senin 7 Des 2026 pukul 09:00 WITA = 01:00 UTC
  DateTime witaAt(int year, int month, int day, [int hour = 9, int minute = 0]) {
    return DateTime.utc(year, month, day, hour, minute).subtract(LoyaltyEngine.witaOffset);
  }

  CheckInRecord makeRec(DateTime serverUtc, int points, {bool broken = false}) {
    final w = LoyaltyEngine.witaDayOnly(serverUtc);
    return CheckInRecord(
      dateKey: LoyaltyEngine.formatDateKey(w),
      weekKey: LoyaltyEngine.weekKeyForServerTime(serverUtc),
      dayOfWeek: w.weekday,
      points: points,
      isPerfectWeekSoFar: !broken,
      isStreakBroken: broken,
      createdAt: serverUtc,
    );
  }

  group('Check-in Harian Senin-Minggu & Validasi Streak (WITA)', () {
    test('Skenario A: Streak sempurna Senin s/d Minggu menghasilkan 10,20,30,40,50,60,100 (Total 310)', () {
      final records = <String, CheckInRecord>{};
      final rewards = <int>[];

      for (int i = 0; i < 7; i++) {
        final t = witaAt(2026, 12, 7 + i); // 7 Des 2026 = Senin
        final eval = LoyaltyEngine.evaluateCheckIn(serverTimeUtc: t, recordsByDateKey: records);
        expect(eval.canCheckInToday, isTrue);
        rewards.add(eval.rewardIfCheckInNow);
        records[eval.dateKey] = makeRec(t, eval.rewardIfCheckInNow, broken: eval.isStreakBroken);
      }

      expect(rewards, [10, 20, 30, 40, 50, 60, 100]);
      final sunEval = LoyaltyEngine.evaluateCheckIn(serverTimeUtc: witaAt(2026, 12, 13), recordsByDateKey: records);
      expect(sunEval.totalEarnedThisWeek, 310);
    });

    test('Skenario B: Bolong hari Rabu -> Senin 10, Selasa 20, Kamis-Minggu tetap 10', () {
      final records = <String, CheckInRecord>{};
      final results = <int?>[];

      for (int i = 0; i < 7; i++) {
        if (i == 2) {
          results.add(null); // Rabu bolong
          continue;
        }
        final t = witaAt(2026, 12, 7 + i);
        final eval = LoyaltyEngine.evaluateCheckIn(serverTimeUtc: t, recordsByDateKey: records);
        results.add(eval.rewardIfCheckInNow);
        records[eval.dateKey] = makeRec(t, eval.rewardIfCheckInNow, broken: eval.isStreakBroken);
      }

      expect(results, [10, 20, null, 10, 10, 10, 10]);
    });

    test('Contoh 3: Bolong hari Senin -> Selasa s/d Minggu tetap 10', () {
      final records = <String, CheckInRecord>{};
      final results = <int>[];

      for (int i = 1; i < 7; i++) {
        final t = witaAt(2026, 12, 7 + i);
        final eval = LoyaltyEngine.evaluateCheckIn(serverTimeUtc: t, recordsByDateKey: records);
        results.add(eval.rewardIfCheckInNow);
        records[eval.dateKey] = makeRec(t, eval.rewardIfCheckInNow, broken: eval.isStreakBroken);
      }

      expect(results, [10, 10, 10, 10, 10, 10]);
    });

    test('Skenario C: Bolong hari Jumat -> Senin..Kamis 10..40, Sabtu & Minggu 10', () {
      final records = <String, CheckInRecord>{};
      final results = <int?>[];

      for (int i = 0; i < 7; i++) {
        if (i == 4) {
          results.add(null); // Jumat bolong
          continue;
        }
        final t = witaAt(2026, 12, 7 + i);
        final eval = LoyaltyEngine.evaluateCheckIn(serverTimeUtc: t, recordsByDateKey: records);
        results.add(eval.rewardIfCheckInNow);
        records[eval.dateKey] = makeRec(t, eval.rewardIfCheckInNow, broken: eval.isStreakBroken);
      }

      expect(results, [10, 20, 30, 40, null, 10, 10]);
    });

    test('Skenario D: Siklus minggu baru Senin berikutnya kembali ke 10 dan bisa naik lagi ke 20', () {
      final records = <String, CheckInRecord>{};
      // Minggu 1 bolong Senin, Selasa cuma dapat 10
      final selW1 = witaAt(2026, 12, 8);
      records['2026-12-08'] = makeRec(selW1, 10, broken: true);

      // Minggu 2 mulai Senin 14 Des 2026
      final senW2 = witaAt(2026, 12, 14);
      final evalSenW2 = LoyaltyEngine.evaluateCheckIn(serverTimeUtc: senW2, recordsByDateKey: records);
      expect(evalSenW2.isStreakBroken, isFalse);
      expect(evalSenW2.rewardIfCheckInNow, 10);
      records[evalSenW2.dateKey] = makeRec(senW2, 10);

      final selW2 = witaAt(2026, 12, 15);
      final evalSelW2 = LoyaltyEngine.evaluateCheckIn(serverTimeUtc: selW2, recordsByDateKey: records);
      expect(evalSelW2.isStreakBroken, isFalse);
      expect(evalSelW2.rewardIfCheckInNow, 20);
      // Record minggu sebelumnya tidak berubah
      expect(records['2026-12-08']!.points, 10);
    });

    test('Skenario E: Double claim check-in pada hari yang sama ditolak', () {
      final t1 = witaAt(2026, 12, 7, 8, 0);
      final records = {'2026-12-07': makeRec(t1, 10)};
      final eval2 = LoyaltyEngine.evaluateCheckIn(serverTimeUtc: witaAt(2026, 12, 7, 22, 0), recordsByDateKey: records);
      expect(eval2.alreadyCheckedInToday, isTrue);
      expect(eval2.canCheckInToday, isFalse);
      expect(eval2.rewardIfCheckInNow, 0);
    });
  });

  group('Zona Waktu WITA & Reset Misi (F, G, H, L, M)', () {
    test('Skenario F & M: Reset tepat pukul 00:00 WITA (23:50 Senin vs 00:00 Selasa)', () {
      final shareMission = LoyaltyEngine.defaultMissionConfigs().firstWhere((m) => m.missionId == 'daily_share_app');
      final monday2350 = witaAt(2026, 12, 7, 23, 50); // 15:50 UTC
      final tuesday0000 = witaAt(2026, 12, 8, 0, 0); // 16:00 UTC

      final claimSenin = LoyaltyEngine.missionClaimDocId(shareMission, monday2350);
      expect(claimSenin, 'daily_share_app_2026-12-07');

      final existingClaims = {claimSenin};
      expect(
        LoyaltyEngine.validateMissionClaim(
          mission: shareMission,
          serverTimeUtc: witaAt(2026, 12, 7, 23, 59),
          requirementMet: true,
          existingClaimIds: existingClaims,
        ).ok,
        isFalse,
      );

      final selasaCheck = LoyaltyEngine.validateMissionClaim(
        mission: shareMission,
        serverTimeUtc: tuesday0000,
        requirementMet: true,
        existingClaimIds: existingClaims,
      );
      expect(selasaCheck.ok, isTrue);
      expect(LoyaltyEngine.missionClaimDocId(shareMission, tuesday0000), 'daily_share_app_2026-12-08');
    });

    test('Skenario G: Misi permanen klaim kedua ditolak', () {
      final emailMission = LoyaltyEngine.defaultMissionConfigs().firstWhere((m) => m.missionId == 'perm_verify_email');
      final now = witaAt(2026, 12, 8, 12, 0);
      final claimId = LoyaltyEngine.missionClaimDocId(emailMission, now);

      expect(
        LoyaltyEngine.validateMissionClaim(
          mission: emailMission,
          serverTimeUtc: now,
          requirementMet: true,
          existingClaimIds: {claimId},
        ).ok,
        isFalse,
      );
    });

    test('Skenario H: Verifikasi email ditolak jika emailVerified false', () {
      expect(LoyaltyEngine.validateEmailVerification(email: 'user@gmail.com', firebaseEmailVerified: false).ok, isFalse);
      expect(LoyaltyEngine.validateEmailVerification(email: 'user@gmail.com', firebaseEmailVerified: true).ok, isTrue);
    });

    test('Skenario L: Referral sendiri, kode tidak valid, dan referral ganda ditolak', () {
      expect(
        LoyaltyEngine.validateReferralUse(
          currentUserId: '628111',
          currentUserReferralCode: '2S-1111',
          currentUserReferredBy: null,
          inputCode: '2S-1111',
          matchedReferrerUserId: '628111',
        ).ok,
        isFalse,
      );
      expect(
        LoyaltyEngine.validateReferralUse(
          currentUserId: '628111',
          currentUserReferralCode: '2S-1111',
          currentUserReferredBy: '2S-9999',
          inputCode: '2S-2222',
          matchedReferrerUserId: '628222',
        ).ok,
        isFalse,
      );
      expect(
        LoyaltyEngine.validateReferralUse(
          currentUserId: '628111',
          currentUserReferralCode: '2S-1111',
          currentUserReferredBy: null,
          inputCode: '2S-SALAH',
          matchedReferrerUserId: null,
        ).ok,
        isFalse,
      );
      expect(
        LoyaltyEngine.validateReferralUse(
          currentUserId: '628111',
          currentUserReferralCode: '2S-1111',
          currentUserReferredBy: null,
          inputCode: '2S-2222',
          matchedReferrerUserId: '628222',
        ).ok,
        isTrue,
      );
    });
  });

  group('Integrasi Poin Service & Simulasi Total (I, J, K, Section 22)', () {
    test('Skenario I & K: Pembayaran Rp200.000 = 200 poin + 10 bonus harian, proses ulang = 0', () {
      final res1 = LoyaltyEngine.calculateServicePoints(
        status: 'Selesai',
        paymentStatus: 'Lunas',
        isCostConfirmed: true,
        totalCost: 200000,
        paidAmount: 200000,
        alreadyAwardedForThisService: false,
        alreadyClaimedDailyServiceBonusToday: false,
      );
      expect(res1.transactionPoints, 200);
      expect(res1.dailyMissionBonus, 10);
      expect(res1.totalPointsAwarded, 210);

      final resFloor = LoyaltyEngine.calculateServicePoints(
        status: 'Diambil',
        paymentStatus: 'Lunas',
        isCostConfirmed: true,
        totalCost: 205500,
        paidAmount: 205500,
        alreadyAwardedForThisService: false,
        alreadyClaimedDailyServiceBonusToday: true,
      );
      expect(resFloor.transactionPoints, 205);
      expect(resFloor.dailyMissionBonus, 0);

      final resDouble = LoyaltyEngine.calculateServicePoints(
        status: 'Diambil',
        paymentStatus: 'Lunas',
        isCostConfirmed: true,
        totalCost: 200000,
        paidAmount: 200000,
        alreadyAwardedForThisService: true,
        alreadyClaimedDailyServiceBonusToday: true,
      );
      expect(resDouble.totalPointsAwarded, 0);
    });

    test('Skenario J: Service batal / belum lunas / estimasi = 0 poin + koreksi refund negatif', () {
      final batal = LoyaltyEngine.calculateServicePoints(
        status: 'Dibatalkan',
        paymentStatus: 'Lunas',
        isCostConfirmed: true,
        totalCost: 200000,
        paidAmount: 200000,
        alreadyAwardedForThisService: false,
        alreadyClaimedDailyServiceBonusToday: false,
      );
      expect(batal.totalPointsAwarded, 0);

      final dpOnly = LoyaltyEngine.calculateServicePoints(
        status: 'Diperbaiki',
        paymentStatus: 'DP',
        isCostConfirmed: true,
        totalCost: 200000,
        paidAmount: 100000,
        alreadyAwardedForThisService: false,
        alreadyClaimedDailyServiceBonusToday: false,
      );
      expect(dpOnly.totalPointsAwarded, 0);

      expect(LoyaltyEngine.calculateServiceRefundCorrection(previouslyAwardedPoints: 200), -200);
    });

    test('Simulasi Member A (Section 22): 310 check-in + 200 service + 5 share = 515 poin', () {
      final totalCheckIn = [10, 20, 30, 40, 50, 60, 100].reduce((a, b) => a + b);
      final srv = LoyaltyEngine.calculateServicePoints(
        status: 'Selesai',
        paymentStatus: 'Lunas',
        isCostConfirmed: true,
        totalCost: 200000,
        paidAmount: 200000,
        alreadyAwardedForThisService: false,
        alreadyClaimedDailyServiceBonusToday: true,
      ).transactionPoints;
      const share = 5;
      expect(totalCheckIn + srv + share, 515);
    });
  });
}
