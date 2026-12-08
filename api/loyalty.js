const admin = require('firebase-admin');
const crypto = require('crypto');

if (!admin.apps.length) {
  const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
}

const db = admin.firestore();
const WITA_OFFSET_MS = 8 * 60 * 60 * 1000;
const ADMIN_PHONES = (process.env.ADMIN_WA_NUMBERS || '6287878078074')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);

const SESSION_SECRET = crypto
  .createHash('sha256')
  .update(process.env.LOYALTY_SESSION_SECRET || process.env.FIREBASE_SERVICE_ACCOUNT || '2s-secret')
  .digest('hex');

const DEFAULT_CHECKIN_CFG = {
  weeklyRewards: [10, 20, 30, 40, 50, 60, 100],
  brokenStreakReward: 10,
  shareDailyReward: 5,
  serviceDailyBonusReward: 10,
  rupiahPerPoint: 1000,
};

const DEFAULT_MISSIONS = [
  {
    missionId: 'perm_verify_email',
    title: 'Verifikasi Email',
    description: 'Verifikasi alamat email Gmail melalui Firebase Authentication untuk mengamankan akun 2S Member.',
    missionType: 'permanent',
    category: 'Permanen',
    rewardType: 'member_point',
    rewardAmount: 50,
    resetType: 'never',
    maxClaim: 1,
    isActive: true,
    requirements: { type: 'email_verified' },
    icon: 'mail',
    bannerImage: '',
    sortOrder: 1,
  },
  {
    missionId: 'perm_complete_profile',
    title: 'Lengkapi Profil',
    description: 'Lengkapi Nama Lengkap, No. WA terverifikasi, Tanggal Lahir, dan Kota/Alamat.',
    missionType: 'permanent',
    category: 'Permanen',
    rewardType: 'member_point',
    rewardAmount: 30,
    resetType: 'never',
    maxClaim: 1,
    isActive: true,
    requirements: { type: 'profile_complete' },
    icon: 'person',
    bannerImage: '',
    sortOrder: 2,
  },
  {
    missionId: 'perm_profile_photo',
    title: 'Pasang Foto Profil',
    description: 'Pasang foto profil pribadi agar akun lebih mudah dikenali.',
    missionType: 'permanent',
    category: 'Permanen',
    rewardType: 'member_point',
    rewardAmount: 20,
    resetType: 'never',
    maxClaim: 1,
    isActive: true,
    requirements: { type: 'profile_photo' },
    icon: 'camera',
    bannerImage: '',
    sortOrder: 3,
  },
  {
    missionId: 'perm_first_referral',
    title: 'Ajak Teman Pertama',
    description: 'Ajak minimal 1 teman bergabung menggunakan kode referral milikmu hingga terverifikasi.',
    missionType: 'permanent',
    category: 'Permanen',
    rewardType: 'member_point',
    rewardAmount: 100,
    resetType: 'never',
    maxClaim: 1,
    isActive: true,
    requirements: { type: 'first_referral' },
    icon: 'group_add',
    bannerImage: '',
    sortOrder: 4,
  },
  {
    missionId: 'perm_use_referral',
    title: 'Gunakan Kode Referral Teman',
    description: 'Masukkan kode referral milik teman yang valid (hanya 1x per akun).',
    missionType: 'permanent',
    category: 'Permanen',
    rewardType: 'member_point',
    rewardAmount: 50,
    resetType: 'never',
    maxClaim: 1,
    isActive: true,
    requirements: { type: 'use_referral' },
    icon: 'card_giftcard',
    bannerImage: '',
    sortOrder: 5,
  },
  {
    missionId: 'daily_share_app',
    title: 'Bagikan 2S Member',
    description: 'Bagikan aplikasi 2S Member kepada teman (maksimal 1x per hari).',
    missionType: 'daily',
    category: 'Harian',
    rewardType: 'member_point',
    rewardAmount: 5,
    resetType: 'daily',
    maxClaim: 1,
    isActive: true,
    requirements: { type: 'share_app' },
    icon: 'share',
    bannerImage: '',
    sortOrder: 1,
  },
  {
    missionId: 'daily_service_bonus',
    title: 'Gunakan Layanan Service',
    description: 'Selesaikan transaksi service terkonfirmasi di cabang 2S untuk bonus harian.',
    missionType: 'daily',
    category: 'Harian',
    rewardType: 'member_point',
    rewardAmount: 10,
    resetType: 'daily',
    maxClaim: 1,
    isActive: true,
    requirements: { type: 'service_daily' },
    icon: 'build',
    bannerImage: '',
    sortOrder: 2,
  },
];

function getWitaParts(date = new Date()) {
  const w = new Date(date.getTime() + WITA_OFFSET_MS);
  const year = w.getUTCFullYear();
  const month = w.getUTCMonth() + 1;
  const day = w.getUTCDate();
  const jsDay = w.getUTCDay();
  const dayOfWeek = jsDay === 0 ? 7 : jsDay; // 1=Senin..7=Minggu
  const dateKey = `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
  const monday = new Date(Date.UTC(year, month - 1, day - (dayOfWeek - 1)));
  const weekKey = `${monday.getUTCFullYear()}-${String(monday.getUTCMonth() + 1).padStart(2, '0')}-${String(monday.getUTCDate()).padStart(2, '0')}`;
  const monthKey = `${year}-${String(month).padStart(2, '0')}`;
  return { year, month, day, dayOfWeek, dateKey, weekKey, monthKey, witaIso: w.toISOString().replace('Z', '+08:00') };
}

function normalizePhone(raw) {
  let d = String(raw || '').replace(/\D/g, '');
  if (d.startsWith('0')) d = '62' + d.substring(1);
  return d;
}

function hashPassword(phone, password) {
  return crypto.createHash('sha256').update(`2S_HP_SALT_${phone}_${password}`).digest('hex');
}

function signSessionToken(phone) {
  const payload = Buffer.from(
    JSON.stringify({ phone, iat: Date.now(), exp: Date.now() + 30 * 24 * 60 * 60 * 1000 })
  ).toString('base64url');
  const sig = crypto.createHmac('sha256', SESSION_SECRET).update(payload).digest('base64url');
  return `${payload}.${sig}`;
}

function verifySessionToken(token) {
  if (!token || typeof token !== 'string' || !token.includes('.')) return null;
  const [payload, sig] = token.split('.');
  const expectedSig = crypto.createHmac('sha256', SESSION_SECRET).update(payload).digest('base64url');
  if (sig.length !== expectedSig.length) return null;
  if (!crypto.timingSafeEqual(Buffer.from(sig), Buffer.from(expectedSig))) return null;
  const data = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8'));
  if (!data.phone || !data.exp || Date.now() > data.exp) return null;
  return data;
}

function getMissionPeriodKey(mission, wita) {
  switch (mission.resetType) {
    case 'never':
      return 'permanent';
    case 'daily':
      return wita.dateKey;
    case 'weekly':
      return wita.weekKey;
    case 'monthly':
      return wita.monthKey;
    default:
      return `custom_${mission.missionId}`;
  }
}

async function getCheckInConfig(tx) {
  const ref = db.collection('checkInConfigs').doc('default');
  const snap = tx ? await tx.get(ref) : await ref.get();
  if (!snap.exists) return DEFAULT_CHECKIN_CFG;
  const d = snap.data() || {};
  return {
    weeklyRewards: Array.isArray(d.weeklyRewards) && d.weeklyRewards.length === 7 ? d.weeklyRewards.map(Number) : DEFAULT_CHECKIN_CFG.weeklyRewards,
    brokenStreakReward: Number(d.brokenStreakReward ?? DEFAULT_CHECKIN_CFG.brokenStreakReward),
    shareDailyReward: Number(d.shareDailyReward ?? DEFAULT_CHECKIN_CFG.shareDailyReward),
    serviceDailyBonusReward: Number(d.serviceDailyBonusReward ?? DEFAULT_CHECKIN_CFG.serviceDailyBonusReward),
    rupiahPerPoint: Number(d.rupiahPerPoint ?? DEFAULT_CHECKIN_CFG.rupiahPerPoint),
  };
}

function fail(status, message) {
  const err = new Error(message);
  err.httpStatus = status;
  return err;
}

function writeLedgerInTx(tx, userRef, currentBalance, { type, source, referenceId, description, points, idempotencyKey }) {
  const newBalance = Math.max(0, currentBalance + points);
  const txDocRef = userRef.collection('pointTransactions').doc(idempotencyKey);
  tx.set(txDocRef, {
    transactionId: idempotencyKey,
    userId: userRef.id,
    type,
    source,
    referenceId,
    description,
    points,
    balanceAfter: newBalance,
    status: 'completed',
    idempotencyKey,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  tx.set(userRef.collection('point_histories').doc(idempotencyKey), {
    title: description,
    amount: points,
    source,
    date: admin.firestore.FieldValue.serverTimestamp(),
  });
  return newBalance;
}

async function resolveCaller(req, body) {
  const authHeader = req.headers.authorization || '';
  const bearer = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : (body.sessionToken || '');
  const session = verifySessionToken(bearer);
  if (session) return session.phone;

  if (body.firebaseIdToken) {
    const decoded = await admin.auth().verifyIdToken(body.firebaseIdToken);
    const email = String(decoded.email || '').toLowerCase();
    if (email) {
      const q = await db.collection('users').where('email', '==', email).limit(1).get();
      if (!q.empty) return q.docs[0].id;
    }
  }
  return null;
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  if (req.method === 'OPTIONS') return res.status(204).end();

  const now = new Date();
  const wita = getWitaParts(now);

  if (req.method === 'GET') {
    try {
      const cfg = await getCheckInConfig();
      return res.status(200).json({
        ok: true,
        serverTimeUtc: now.toISOString(),
        witaIso: wita.witaIso,
        dateKey: wita.dateKey,
        weekKey: wita.weekKey,
        dayOfWeek: wita.dayOfWeek,
        checkInConfig: cfg,
      });
    } catch (e) {
      return res.status(500).json({ ok: false, error: e.message });
    }
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ ok: false, error: 'Method not allowed' });
  }

  try {
    const body = typeof req.body === 'string' ? JSON.parse(req.body) : (req.body || {});
    const action = String(body.action || '');

    // 1. ISSUE SESSION TOKEN
    if (action === 'issue_session_password') {
      const phone = normalizePhone(body.phone);
      const password = String(body.password || '');
      if (phone.length < 9 || password.length < 6) return res.status(400).json({ ok: false, error: 'Kredensial tidak valid.' });
      const uSnap = await db.collection('users').doc(phone).get();
      if (!uSnap.exists) return res.status(404).json({ ok: false, error: 'Akun tidak ditemukan.' });
      const stored = String(uSnap.data().passwordHash || '');
      if (!stored || stored !== hashPassword(phone, password)) {
        return res.status(401).json({ ok: false, error: 'Password salah.' });
      }
      return res.status(200).json({ ok: true, phone, sessionToken: signSessionToken(phone) });
    }

    if (action === 'issue_session_firebase') {
      const idToken = String(body.firebaseIdToken || '');
      if (!idToken) return res.status(400).json({ ok: false, error: 'Token Firebase kosong.' });
      const decoded = await admin.auth().verifyIdToken(idToken);
      const email = String(decoded.email || '').toLowerCase();
      if (!email) return res.status(400).json({ ok: false, error: 'Email tidak ditemukan di token.' });
      const q = await db.collection('users').where('email', '==', email).limit(1).get();
      if (q.empty) return res.status(404).json({ ok: false, error: 'Email belum tertaut ke akun 2S Member.' });
      const phone = q.docs[0].id;
      return res.status(200).json({ ok: true, phone, sessionToken: signSessionToken(phone) });
    }

    if (action === 'issue_session_otp') {
      const phone = normalizePhone(body.phone);
      const otpCode = String(body.otpCode || '').trim().toUpperCase();
      if (phone.length < 9 || otpCode.length < 4) return res.status(400).json({ ok: false, error: 'Data OTP tidak valid.' });
      const otpSnap = await db
        .collection('otp_sessions')
        .where('code', '==', otpCode)
        .where('expectedPhone', '==', phone)
        .where('status', '==', 'verified')
        .limit(1)
        .get();
      if (otpSnap.empty) return res.status(401).json({ ok: false, error: 'Sesi OTP belum terverifikasi.' });
      const otpDoc = otpSnap.docs[0];
      if (otpDoc.data().sessionIssued) return res.status(409).json({ ok: false, error: 'Token OTP sudah digunakan.' });
      await otpDoc.ref.update({ sessionIssued: true });
      return res.status(200).json({ ok: true, phone, sessionToken: signSessionToken(phone) });
    }

    const callerPhone = await resolveCaller(req, body);
    if (!callerPhone) {
      return res.status(401).json({ ok: false, error: 'Sesi login tidak valid atau kedaluwarsa. Silakan login ulang.' });
    }

    // UPDATE PROFIL MEMBER
    if (action === 'update_profile') {
      const name = String(body.name || '').trim();
      const birthDate = String(body.birthDate || '').trim();
      const city = String(body.city || '').trim();
      const gender = String(body.gender || '').trim();
      if (!name || name.toLowerCase() === 'member 2s') return res.status(400).json({ ok: false, error: 'Nama lengkap wajib diisi.' });
      if (!/^\d{4}-\d{2}-\d{2}$/.test(birthDate)) return res.status(400).json({ ok: false, error: 'Format tanggal lahir wajib YYYY-MM-DD.' });
      if (city.length < 3) return res.status(400).json({ ok: false, error: 'Kota / alamat wajib diisi.' });
      await db.collection('users').doc(callerPhone).update({
        name,
        birthDate,
        city,
        gender,
        profileUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return res.status(200).json({ ok: true });
    }

    // 2. CHECK-IN HARIAN (SENIN-MINGGU WITA)
    if (action === 'check_in') {
      const result = await db.runTransaction(async (tx) => {
        const userRef = db.collection('users').doc(callerPhone);
        const todayRef = userRef.collection('checkIns').doc(wita.dateKey);
        const weekRef = userRef.collection('checkInWeeks').doc(wita.weekKey);
        const idempKey = `checkin_${callerPhone}_${wita.dateKey}`;
        const txCheckRef = userRef.collection('pointTransactions').doc(idempKey);

        const [cfg, userSnap, todaySnap, weekSnap, txExistsSnap] = await Promise.all([
          getCheckInConfig(tx),
          tx.get(userRef),
          tx.get(todayRef),
          tx.get(userRef.collection('checkIns').where('weekKey', '==', wita.weekKey)),
          tx.get(txCheckRef),
        ]);

        if (!userSnap.exists) throw fail(404, 'Akun member tidak ditemukan.');
        if (todaySnap.exists || txExistsSnap.exists) throw fail(409, 'Anda sudah check-in hari ini.');

        const checkedDays = new Set();
        let weekTotalBefore = 0;
        const dayPointsMap = {};
        weekSnap.docs.forEach((d) => {
          const dt = d.data();
          checkedDays.add(Number(dt.dayOfWeek));
          dayPointsMap[String(dt.dayOfWeek)] = Number(dt.points || 0);
          weekTotalBefore += Number(dt.points || 0);
        });

        let missedPrev = false;
        for (let d = 1; d < wita.dayOfWeek; d++) {
          if (!checkedDays.has(d)) {
            missedPrev = true;
            break;
          }
        }

        const reward = missedPrev ? cfg.brokenStreakReward : cfg.weeklyRewards[wita.dayOfWeek - 1];
        const curPts = Number(userSnap.data().points || 0);
        const newPts = writeLedgerInTx(tx, userRef, curPts, {
          type: 'credit',
          source: 'check_in',
          referenceId: wita.dateKey,
          description: `Check-in Harian (${wita.dateKey})`,
          points: reward,
          idempotencyKey: idempKey,
        });

        tx.set(todayRef, {
          dateKey: wita.dateKey,
          weekKey: wita.weekKey,
          dayOfWeek: wita.dayOfWeek,
          points: reward,
          isPerfectWeekSoFar: !missedPrev,
          isStreakBroken: missedPrev,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        dayPointsMap[String(wita.dayOfWeek)] = reward;
        tx.set(weekRef, {
          weekKey: wita.weekKey,
          streakBroken: missedPrev,
          checkedDays: Array.from(new Set([...checkedDays, wita.dayOfWeek])).sort((a, b) => a - b),
          dayPoints: dayPointsMap,
          totalPoints: weekTotalBefore + reward,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });

        tx.update(userRef, {
          points: newPts,
          totalCheckIns: admin.firestore.FieldValue.increment(1),
          lastCheckInDate: admin.firestore.FieldValue.serverTimestamp(),
          lastCheckInDateKey: wita.dateKey,
          checkInStreak: checkedDays.size + 1,
        });

        return { reward, newBalance: newPts, dateKey: wita.dateKey, weekKey: wita.weekKey, isStreakBroken: missedPrev };
      });
      return res.status(200).json({ ok: true, ...result });
    }

    // 3. KLAIM MISI (PERMANEN / HARIAN / EVENT)
    if (action === 'claim_mission') {
      const missionId = String(body.missionId || '').trim();
      if (!missionId) return res.status(400).json({ ok: false, error: 'missionId wajib diisi.' });

      let verifiedFirebaseEmail = null;
      if (missionId === 'perm_verify_email') {
        const idToken = String(body.firebaseIdToken || '');
        if (!idToken) return res.status(400).json({ ok: false, error: 'Token Firebase Auth diperlukan untuk verifikasi email.' });
        const decoded = await admin.auth().verifyIdToken(idToken);
        if (!decoded.email_verified || !decoded.email) {
          return res.status(400).json({ ok: false, error: 'Email belum terverifikasi di Firebase Authentication.' });
        }
        verifiedFirebaseEmail = String(decoded.email).toLowerCase();
      }

      const result = await db.runTransaction(async (tx) => {
        const userRef = db.collection('users').doc(callerPhone);
        const cfgRef = db.collection('missionConfigs').doc(missionId);
        const [userSnap, cfgSnap] = await Promise.all([tx.get(userRef), tx.get(cfgRef)]);
        if (!userSnap.exists) throw fail(404, 'Akun member tidak ditemukan.');

        const mission = cfgSnap.exists
          ? { missionId, ...cfgSnap.data() }
          : DEFAULT_MISSIONS.find((m) => m.missionId === missionId);
        if (!mission) throw fail(404, 'Konfigurasi misi tidak ditemukan.');
        if (mission.isActive === false) throw fail(400, 'Misi sedang nonaktif.');
        if (mission.startAt && now < mission.startAt.toDate()) throw fail(400, 'Misi belum dimulai.');
        if (mission.endAt && now > mission.endAt.toDate()) throw fail(400, 'Periode misi telah berakhir.');

        const periodKey = getMissionPeriodKey(mission, wita);
        const claimId = `${missionId}_${periodKey}`;
        const claimRef = userRef.collection('missionClaims').doc(claimId);
        const idempKey = `mission_${callerPhone}_${claimId}`;
        const txExistsRef = userRef.collection('pointTransactions').doc(idempKey);

        const [claimSnap, txExistsSnap] = await Promise.all([tx.get(claimRef), tx.get(txExistsRef)]);
        if (claimSnap.exists || txExistsSnap.exists) {
          throw fail(409, mission.resetType === 'never' ? 'Misi permanen sudah pernah diklaim.' : 'Misi hari/periode ini sudah diklaim.');
        }

        const uData = userSnap.data() || {};
        const reqType = (mission.requirements && mission.requirements.type) || missionId;
        const userUpdates = {};

        if (reqType === 'email_verified') {
          const emailUsersSnap = await tx.get(db.collection('users').where('email', '==', verifiedFirebaseEmail).limit(2));
          if (emailUsersSnap.docs.some((d) => d.id !== callerPhone)) {
            throw fail(409, `Email ${verifiedFirebaseEmail} sudah dipakai member lain.`);
          }
          userUpdates.email = verifiedFirebaseEmail;
          userUpdates.isEmailVerified = true;
          userUpdates.emailMissionClaimed = true;
        } else if (reqType === 'profile_complete') {
          const uName = String(uData.name || '').trim();
          const hasBirth = Boolean(uData.birthDate);
          const uCity = String(uData.city || uData.address || '').trim();
          if (!uName || uName.toLowerCase() === 'member 2s' || !uData.isWaVerified || !hasBirth || uCity.length < 3) {
            throw fail(400, 'Lengkapi Nama, No. WA terverifikasi, Tanggal Lahir, & Kota/Alamat terlebih dahulu.');
          }
          userUpdates.profileCompleted = true;
        } else if (reqType === 'profile_photo') {
          if (!String(uData.photoUrl || '').trim().startsWith('http')) {
            throw fail(400, 'Upload dan simpan foto profil terlebih dahulu.');
          }
        } else if (reqType === 'first_referral') {
          const myCode = String(uData.referralCode || '');
          if (!myCode) throw fail(400, 'Kode referral tidak tersedia.');
          const refFriends = await tx.get(
            db.collection('users').where('referredBy', '==', myCode).where('isWaVerified', '==', true).limit(2)
          );
          if (!refFriends.docs.some((d) => d.id !== callerPhone)) {
            throw fail(400, 'Belum ada teman valid yang mendaftar menggunakan kode referral Anda.');
          }
          userUpdates.firstReferralRewarded = true;
        } else if (reqType === 'use_referral') {
          const existingRef = String(uData.referredBy || '').trim();
          const inputCode = String(body.referralCode || '').trim().toUpperCase();
          if (!existingRef) {
            if (!inputCode) throw fail(400, 'Masukkan kode referral teman.');
            if (inputCode === String(uData.referralCode || '').toUpperCase()) {
              throw fail(400, 'Tidak boleh menggunakan kode referral sendiri.');
            }
            const refOwnerSnap = await tx.get(db.collection('users').where('referralCode', '==', inputCode).limit(1));
            if (refOwnerSnap.empty) throw fail(404, 'Kode referral tidak ditemukan.');
            if (refOwnerSnap.docs[0].id === callerPhone) throw fail(400, 'Tidak boleh referral ke akun sendiri.');
            userUpdates.referredBy = inputCode;
            tx.set(db.collection('referralRecords').doc(callerPhone), {
              referredUserId: callerPhone,
              referrerUserId: refOwnerSnap.docs[0].id,
              referralCode: inputCode,
              createdAt: admin.firestore.FieldValue.serverTimestamp(),
            });
          }
        } else if (reqType === 'service_daily') {
          const srvSnap = await tx.get(
            db.collection('services').where('customerPhone', '==', callerPhone).where('paymentStatus', '==', 'Lunas').limit(15)
          );
          const hasPaidToday = srvSnap.docs.some((d) => {
            const sd = d.data();
            if (sd.status === 'Dibatalkan' || sd.isCostConfirmed === false) return false;
            const ts = sd.completedAt || sd.createdAt;
            return ts && ts.toDate && getWitaParts(ts.toDate()).dateKey === wita.dateKey;
          });
          if (!hasPaidToday) throw fail(400, 'Belum ada transaksi service lunas terkonfirmasi hari ini.');
        } else if (reqType === 'use_voucher') {
          const ordSnap = await tx.get(db.collection('store_orders').where('customerPhone', '==', callerPhone).limit(15));
          const minSpend = Number((mission.requirements && mission.requirements.minSpend) || 0);
          const matchedOrder = ordSnap.docs.some((d) => {
            const od = d.data();
            if (!od.createdAt || !od.createdAt.toDate) return false;
            if (periodKey !== 'permanent' && !periodKey.startsWith('custom_') && getWitaParts(od.createdAt.toDate()).dateKey !== wita.dateKey) {
              return false;
            }
            return Number(od.finalTotal || 0) >= minSpend;
          });
          if (!matchedOrder) throw fail(400, `Belum memenuhi syarat transaksi Store min. Rp ${minSpend}.`);
        }

        const reward = Number(mission.rewardAmount || 0);
        const curPts = Number(uData.points || 0);
        const src = mission.missionType === 'permanent' ? 'permanent_mission' : (mission.missionType === 'daily' ? 'daily_mission' : 'event');
        const newPts = writeLedgerInTx(tx, userRef, curPts, {
          type: 'credit',
          source: src,
          referenceId: claimId,
          description: `Misi: ${mission.title}`,
          points: reward,
          idempotencyKey: idempKey,
        });

        tx.set(claimRef, {
          claimId,
          missionId,
          periodKey,
          rewardAmount: reward,
          title: mission.title,
          claimedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        tx.set(userRef.collection('missions').doc(missionId), {
          missionId,
          status: 'rewardDiterima',
          lastPeriodKey: periodKey,
          claimedCount: admin.firestore.FieldValue.increment(1),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });

        tx.update(userRef, { ...userUpdates, points: newPts });
        return { missionId, claimId, reward, newBalance: newPts };
      });
      return res.status(200).json({ ok: true, ...result });
    }

    // 4. MINI GAME SPIN (TERPISAH KE gameCoins, BUKAN MEMBER POINT)
    if (action === 'spin_game') {
      const result = await db.runTransaction(async (tx) => {
        const userRef = db.collection('users').doc(callerPhone);
        const userSnap = await tx.get(userRef);
        if (!userSnap.exists) throw fail(404, 'Akun tidak ditemukan.');
        const u = userSnap.data() || {};
        let gameCoins = Number(u.gameCoins ?? 100);
        const isFreeToday = String(u.lastSpinDateKey || '') !== wita.dateKey;
        if (!isFreeToday) {
          if (gameCoins < 20) throw fail(400, 'Game Coin tidak cukup (butuh 20 Game Coin).');
          gameCoins -= 20;
        }
        const prizes = [10, 25, 50, 100, 0];
        const win = prizes[Math.floor(Math.random() * prizes.length)];
        let message = '';
        let discountVoucher = 0;
        if (win === 0) {
          discountVoucher = 15000;
          message = 'Menang Voucher Diskon Store Rp 15.000!';
        } else {
          gameCoins += win;
          message = `Selamat! Dapat +${win} Game Coin (khusus Mini Game).`;
        }
        tx.update(userRef, {
          gameCoins,
          lastSpinDateKey: wita.dateKey,
          lastSpinDate: admin.firestore.FieldValue.serverTimestamp(),
          ...(discountVoucher > 0 ? { extraGameStoreDiscount: discountVoucher } : {}),
        });
        return { gameCoins, win, discountVoucher, message, isFreeUsed: isFreeToday };
      });
      return res.status(200).json({ ok: true, ...result });
    }

    // 5. TUKAR MEMBER POINT DI STORE
    if (action === 'spend_points') {
      const pointsToSpend = Math.floor(Number(body.pointsToSpend || 0));
      const referenceId = String(body.referenceId || '').trim();
      const description = String(body.description || 'Penukaran Poin Store');
      if (pointsToSpend <= 0 || !referenceId) return res.status(400).json({ ok: false, error: 'Parameter tukar poin tidak valid.' });

      const result = await db.runTransaction(async (tx) => {
        const userRef = db.collection('users').doc(callerPhone);
        const idempKey = `redeem_${callerPhone}_${referenceId}`;
        const [userSnap, txSnap] = await Promise.all([tx.get(userRef), tx.get(userRef.collection('pointTransactions').doc(idempKey))]);
        if (!userSnap.exists) throw fail(404, 'Akun tidak ditemukan.');
        if (txSnap.exists) throw fail(409, 'Penukaran untuk order ini sudah diproses.');
        const curPts = Number(userSnap.data().points || 0);
        if (curPts < pointsToSpend) throw fail(400, 'Saldo Member Point tidak mencukupi.');
        const newPts = writeLedgerInTx(tx, userRef, curPts, {
          type: 'debit',
          source: 'voucher_redemption',
          referenceId,
          description,
          points: -pointsToSpend,
          idempotencyKey: idempKey,
        });
        tx.update(userRef, { points: newPts });
        return { spent: pointsToSpend, newBalance: newPts };
      });
      return res.status(200).json({ ok: true, ...result });
    }

    // =========================================================================
    // ADMIN-ONLY ACTIONS
    // =========================================================================
    if (!ADMIN_PHONES.includes(callerPhone)) {
      return res.status(403).json({ ok: false, error: 'Akses ditolak: Khusus Admin 2S.' });
    }

    if (action === 'award_service_points') {
      const serviceId = String(body.serviceId || '').trim();
      if (!serviceId) return res.status(400).json({ ok: false, error: 'serviceId wajib diisi.' });

      const result = await db.runTransaction(async (tx) => {
        const srvRef = db.collection('services').doc(serviceId);
        const [cfg, srvSnap] = await Promise.all([getCheckInConfig(tx), tx.get(srvRef)]);
        if (!srvSnap.exists) throw fail(404, 'Data service tidak ditemukan.');

        const s = srvSnap.data() || {};
        if (s.pointsAwarded === true) {
          return { awarded: false, reason: 'already_awarded', transactionPoints: Number(s.awardedPointsAmount || 0), dailyBonus: 0 };
        }
        if (String(s.status || '').toLowerCase() === 'dibatalkan' || String(s.status || '').toLowerCase() === 'batal') {
          return { awarded: false, reason: 'cancelled', transactionPoints: 0, dailyBonus: 0 };
        }
        if (s.isCostConfirmed === false || s.paymentStatus !== 'Lunas') {
          return { awarded: false, reason: 'payment_not_confirmed_lunas', transactionPoints: 0, dailyBonus: 0 };
        }

        const custPhone = String(s.customerPhone || '').trim();
        if (!custPhone) return { awarded: false, reason: 'no_customer', transactionPoints: 0, dailyBonus: 0 };

        const effectivePaid = Number(s.paidAmount || 0) > 0 ? Number(s.paidAmount) : Number(s.totalCost || 0);
        const txPoints = Math.floor(effectivePaid / cfg.rupiahPerPoint);
        if (txPoints <= 0) return { awarded: false, reason: 'amount_below_minimum', transactionPoints: 0, dailyBonus: 0 };

        const custRef = db.collection('users').doc(custPhone);
        const bonusClaimId = `daily_service_bonus_${wita.dateKey}`;
        const bonusClaimRef = custRef.collection('missionClaims').doc(bonusClaimId);
        const srvIdempKey = `service_award_${serviceId}`;
        const srvTxRef = custRef.collection('pointTransactions').doc(srvIdempKey);

        const [custSnap, bonusSnap, srvTxSnap] = await Promise.all([
          tx.get(custRef),
          tx.get(bonusClaimRef),
          tx.get(srvTxRef),
        ]);

        if (srvTxSnap.exists) {
          return { awarded: false, reason: 'already_awarded', transactionPoints: txPoints, dailyBonus: 0 };
        }

        let balance = custSnap.exists ? Number(custSnap.data().points || 0) : 0;
        balance = writeLedgerInTx(tx, custRef, balance, {
          type: 'credit',
          source: 'service',
          referenceId: serviceId,
          description: `Poin Servis ${s.invoiceNo || serviceId} (Rp ${effectivePaid})`,
          points: txPoints,
          idempotencyKey: srvIdempKey,
        });

        let dailyBonus = 0;
        if (!bonusSnap.exists) {
          dailyBonus = cfg.serviceDailyBonusReward;
          balance = writeLedgerInTx(tx, custRef, balance, {
            type: 'credit',
            source: 'daily_mission',
            referenceId: bonusClaimId,
            description: `Bonus Misi Service Harian (${wita.dateKey})`,
            points: dailyBonus,
            idempotencyKey: `mission_${custPhone}_${bonusClaimId}`,
          });
          tx.set(bonusClaimRef, {
            claimId: bonusClaimId,
            missionId: 'daily_service_bonus',
            periodKey: wita.dateKey,
            rewardAmount: dailyBonus,
            serviceId,
            claimedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
        }

        tx.set(custRef, { points: balance }, { merge: true });
        tx.update(srvRef, {
          pointsAwarded: true,
          awardedPointsAmount: txPoints,
          awardedBonusAmount: dailyBonus,
          awardedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        return { awarded: true, transactionPoints: txPoints, dailyBonus, totalAwarded: txPoints + dailyBonus, newBalance: balance };
      });
      return res.status(200).json({ ok: true, ...result });
    }

    if (action === 'reverse_service_points') {
      const serviceId = String(body.serviceId || '').trim();
      const reason = String(body.reason || 'Pembatalan / Refund transaksi service');
      if (!serviceId) return res.status(400).json({ ok: false, error: 'serviceId wajib diisi.' });

      const result = await db.runTransaction(async (tx) => {
        const srvRef = db.collection('services').doc(serviceId);
        const srvSnap = await tx.get(srvRef);
        if (!srvSnap.exists) throw fail(404, 'Data service tidak ditemukan.');
        const s = srvSnap.data() || {};
        if (!s.pointsAwarded || s.pointsReversed) return { reversed: false, amount: 0 };
        const custPhone = String(s.customerPhone || '');
        const awarded = Number(s.awardedPointsAmount || 0);
        if (!custPhone || awarded <= 0) return { reversed: false, amount: 0 };

        const custRef = db.collection('users').doc(custPhone);
        const idempKey = `service_reverse_${serviceId}`;
        const [custSnap, revSnap] = await Promise.all([tx.get(custRef), tx.get(custRef.collection('pointTransactions').doc(idempKey))]);
        if (revSnap.exists) return { reversed: false, amount: 0 };

        const curPts = custSnap.exists ? Number(custSnap.data().points || 0) : 0;
        const newPts = writeLedgerInTx(tx, custRef, curPts, {
          type: 'adjustment',
          source: 'admin_adjustment',
          referenceId: serviceId,
          description: `Koreksi Poin ${s.invoiceNo || serviceId}: ${reason}`,
          points: -awarded,
          idempotencyKey: idempKey,
        });

        tx.update(custRef, { points: newPts });
        tx.update(srvRef, { pointsReversed: true, reversedAt: admin.firestore.FieldValue.serverTimestamp() });
        return { reversed: true, amount: -awarded, newBalance: newPts };
      });
      return res.status(200).json({ ok: true, ...result });
    }

    if (action === 'admin_adjust_points') {
      const targetPhone = normalizePhone(body.targetPhone);
      const points = Math.trunc(Number(body.points || 0));
      const description = String(body.description || 'Penyesuaian Poin Admin');
      const refId = String(body.referenceId || `adj_${Date.now()}`);
      if (targetPhone.length < 9 || points === 0) return res.status(400).json({ ok: false, error: 'Target / nominal poin tidak valid.' });

      const result = await db.runTransaction(async (tx) => {
        const userRef = db.collection('users').doc(targetPhone);
        const idempKey = `admin_adj_${targetPhone}_${refId}`;
        const [userSnap, txSnap] = await Promise.all([tx.get(userRef), tx.get(userRef.collection('pointTransactions').doc(idempKey))]);
        if (!userSnap.exists) throw fail(404, 'Member tidak ditemukan.');
        if (txSnap.exists) throw fail(409, 'Penyesuaian sudah diproses.');
        const curPts = Number(userSnap.data().points || 0);
        const newPts = writeLedgerInTx(tx, userRef, curPts, {
          type: 'adjustment',
          source: 'admin_adjustment',
          referenceId: refId,
          description,
          points,
          idempotencyKey: idempKey,
        });
        tx.update(userRef, { points: newPts });
        return { newBalance: newPts };
      });
      return res.status(200).json({ ok: true, ...result });
    }

    if (action === 'seed_default_configs') {
      const cfgRef = db.collection('checkInConfigs').doc('default');
      if (!(await cfgRef.get()).exists) {
        await cfgRef.set({ ...DEFAULT_CHECKIN_CFG, updatedAt: admin.firestore.FieldValue.serverTimestamp() });
      }
      const batch = db.batch();
      for (const m of DEFAULT_MISSIONS) {
        const mRef = db.collection('missionConfigs').doc(m.missionId);
        if (!(await mRef.get()).exists) {
          batch.set(mRef, { ...m, createdAt: admin.firestore.FieldValue.serverTimestamp() });
        }
      }
      await batch.commit();
      return res.status(200).json({ ok: true, seeded: true });
    }

    if (action === 'admin_upsert_mission') {
      const m = body.mission || {};
      const missionId = String(m.missionId || `evt_${Date.now()}`).trim();
      await db.collection('missionConfigs').doc(missionId).set({
        missionId,
        title: String(m.title || 'Misi Event'),
        description: String(m.description || ''),
        missionType: String(m.missionType || 'event'),
        category: String(m.category || 'Event'),
        rewardType: 'member_point',
        rewardAmount: Math.max(0, Math.floor(Number(m.rewardAmount || 0))),
        startAt: m.startAt ? admin.firestore.Timestamp.fromDate(new Date(m.startAt)) : null,
        endAt: m.endAt ? admin.firestore.Timestamp.fromDate(new Date(m.endAt)) : null,
        resetType: String(m.resetType || 'daily'),
        maxClaim: Math.max(1, Math.floor(Number(m.maxClaim || 1))),
        isActive: m.isActive !== false,
        requirements: m.requirements || { type: 'event_visit' },
        icon: String(m.icon || 'celebration'),
        bannerImage: String(m.bannerImage || ''),
        sortOrder: Number(m.sortOrder || 10),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
      return res.status(200).json({ ok: true, missionId });
    }

    if (action === 'admin_update_checkin_config') {
      const c = body.config || {};
      const rewards = Array.isArray(c.weeklyRewards) && c.weeklyRewards.length === 7
        ? c.weeklyRewards.map((x) => Math.max(0, Math.floor(Number(x))))
        : DEFAULT_CHECKIN_CFG.weeklyRewards;
      await db.collection('checkInConfigs').doc('default').set({
        weeklyRewards: rewards,
        brokenStreakReward: Math.max(0, Math.floor(Number(c.brokenStreakReward ?? 10))),
        shareDailyReward: Math.max(0, Math.floor(Number(c.shareDailyReward ?? 5))),
        serviceDailyBonusReward: Math.max(0, Math.floor(Number(c.serviceDailyBonusReward ?? 10))),
        rupiahPerPoint: Math.max(100, Math.floor(Number(c.rupiahPerPoint ?? 1000))),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
      return res.status(200).json({ ok: true });
    }

    return res.status(400).json({ ok: false, error: `Action tidak dikenal: ${action}` });
  } catch (err) {
    const code = err.httpStatus || 500;
    return res.status(code).json({ ok: false, error: err.message || 'Server error' });
  }
};
