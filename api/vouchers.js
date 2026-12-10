const admin = require('firebase-admin');
const crypto = require('crypto');

if (!admin.apps.length) {
  const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
}

const db = admin.firestore();
const ADMIN_PHONES = (process.env.ADMIN_WA_NUMBERS || '6287878078074')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);

const SESSION_SECRET = crypto
  .createHash('sha256')
  .update(process.env.LOYALTY_SESSION_SECRET || process.env.FIREBASE_SERVICE_ACCOUNT || '2s-secret')
  .digest('hex');

function normalizePhone(raw) {
  let d = String(raw || '').replace(/\D/g, '');
  if (d.startsWith('0')) d = '62' + d.substring(1);
  return d;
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

function fail(status, message) {
  const err = new Error(message);
  err.httpStatus = status;
  return err;
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  if (req.method === 'OPTIONS') return res.status(204).end();
  if (req.method === 'GET') return res.status(200).json({ ok: true, service: '2S Vouchers API' });
  if (req.method !== 'POST') return res.status(405).json({ ok: false, error: 'Method not allowed' });

  try {
    const body = typeof req.body === 'string' ? JSON.parse(req.body) : (req.body || {});
    const action = String(body.action || '');
    const callerPhone = await resolveCaller(req, body);
    if (!callerPhone) {
      return res.status(401).json({ ok: false, error: 'Sesi login tidak valid. Silakan login ulang.' });
    }

    const now = new Date();

    // 1. TUKAR POIN DENGAN VOUCHER DI STORE -> MASUK KE "VOUCHER SAYA"
    if (action === 'redeem_store_voucher') {
      const voucherId = String(body.voucherId || '').trim();
      if (!voucherId) return res.status(400).json({ ok: false, error: 'voucherId wajib diisi.' });

      const result = await db.runTransaction(async (tx) => {
        const userRef = db.collection('users').doc(callerPhone);
        const voucherRef = db.collection('vouchers').doc(voucherId);
        const ownedQuery = userRef.collection('myVouchers').where('voucherId', '==', voucherId);

        const [userSnap, voucherSnap, ownedSnap] = await Promise.all([
          tx.get(userRef),
          tx.get(voucherRef),
          tx.get(ownedQuery),
        ]);

        if (!userSnap.exists) throw fail(404, 'Akun member tidak ditemukan.');
        if (!voucherSnap.exists) throw fail(404, 'Voucher tidak ditemukan di Store.');

        const v = voucherSnap.data() || {};
        if (v.isActive === false) throw fail(400, 'Voucher ini sedang nonaktif.');

        const quota = Number(v.quota ?? -1);
        const redeemedCount = Number(v.redeemedCount ?? 0);
        if (quota >= 0 && redeemedCount >= quota) {
          throw fail(400, 'Maaf, kuota voucher ini sudah habis.');
        }

        const maxPerUser = Number(v.maxPerUser ?? 1);
        if (maxPerUser > 0 && ownedSnap.size >= maxPerUser) {
          throw fail(400, `Batas penukaran maksimal ${maxPerUser}x per member untuk voucher ini.`);
        }

        const pointCost = Math.max(0, Math.floor(Number(v.pointCost ?? 0)));
        const curPts = Number(userSnap.data().points || 0);
        if (curPts < pointCost) {
          throw fail(400, `Member Point tidak cukup (butuh ${pointCost} poin).`);
        }

        const randSuffix = crypto.randomBytes(2).toString('hex').toUpperCase();
        const uvId = `UV_${Date.now()}_${randSuffix}`;
        const baseCode = String(v.code || '2SV').trim().toUpperCase();
        const userCode = `${baseCode}-${randSuffix}`;
        const validDays = Math.max(1, Math.floor(Number(v.validDays ?? 30)));
        const expiresAt = new Date(now.getTime() + validDays * 24 * 60 * 60 * 1000);
        const title = String(v.title || `Voucher Diskon ${baseCode}`);

        let newBalance = curPts;
        if (pointCost > 0) {
          newBalance = curPts - pointCost;
          const idempKey = `redeem_vouch_${uvId}`;
          tx.set(userRef.collection('pointTransactions').doc(idempKey), {
            transactionId: idempKey,
            userId: callerPhone,
            type: 'debit',
            source: 'voucher_redemption',
            referenceId: uvId,
            description: `Tukar Poin: ${title}`,
            points: -pointCost,
            balanceAfter: newBalance,
            status: 'completed',
            idempotencyKey: idempKey,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          tx.set(userRef.collection('point_histories').doc(idempKey), {
            title: `Tukar Poin: ${title}`,
            amount: -pointCost,
            source: 'voucher_redemption',
            date: admin.firestore.FieldValue.serverTimestamp(),
          });
          tx.update(userRef, { points: newBalance });
        }

        tx.set(userRef.collection('myVouchers').doc(uvId), {
          id: uvId,
          voucherId,
          code: userCode,
          title,
          description: String(v.description || ''),
          terms: String(v.terms || ''),
          applicableTo: String(v.applicableTo || 'Semua'),
          discountAmount: Number(v.discountAmount || 0),
          minSpend: Number(v.minSpend || 0),
          pointsSpent: pointCost,
          status: 'available',
          usedRef: '',
          redeemedAt: admin.firestore.FieldValue.serverTimestamp(),
          expiresAt: admin.firestore.Timestamp.fromDate(expiresAt),
          usedAt: null,
        });

        tx.update(voucherRef, {
          redeemedCount: admin.firestore.FieldValue.increment(1),
        });

        return { userVoucherId: uvId, code: userCode, pointsSpent: pointCost, newBalance };
      });

      return res.status(200).json({ ok: true, ...result });
    }

    // 2. GUNAKAN VOUCHER MILIK MEMBER (MENANDAI STATUS MENJADI "SUDAH DIGUNAKAN")
    if (action === 'use_user_voucher') {
      const userVoucherId = String(body.userVoucherId || '').trim();
      const usedRef = String(body.usedRef || '').trim();
      const targetType = String(body.targetType || '').trim();
      const targetPhone = body.targetPhone && ADMIN_PHONES.includes(callerPhone)
        ? normalizePhone(body.targetPhone)
        : callerPhone;

      if (!userVoucherId) return res.status(400).json({ ok: false, error: 'userVoucherId wajib diisi.' });

      const result = await db.runTransaction(async (tx) => {
        const uvRef = db.collection('users').doc(targetPhone).collection('myVouchers').doc(userVoucherId);
        const uvSnap = await tx.get(uvRef);
        if (!uvSnap.exists) throw fail(404, 'Voucher tidak ditemukan di Voucher Saya.');

        const uv = uvSnap.data() || {};
        if (uv.status === 'used') throw fail(409, 'Voucher ini sudah pernah digunakan.');
        if (uv.expiresAt && uv.expiresAt.toDate && now > uv.expiresAt.toDate()) {
          throw fail(400, 'Voucher ini sudah melewati masa berlaku (kadaluarsa).');
        }

        const appTo = String(uv.applicableTo || 'Semua');
        if (targetType && appTo !== 'Semua' && appTo.toLowerCase() !== targetType.toLowerCase()) {
          throw fail(400, `Voucher ini hanya berlaku untuk transaksi ${appTo}.`);
        }

        tx.update(uvRef, {
          status: 'used',
          usedRef,
          usedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        return {
          userVoucherId,
          discountAmount: Number(uv.discountAmount || 0),
          minSpend: Number(uv.minSpend || 0),
          code: String(uv.code || ''),
        };
      });

      return res.status(200).json({ ok: true, ...result });
    }

    return res.status(400).json({ ok: false, error: `Action tidak dikenal: ${action}` });
  } catch (err) {
    const code = err.httpStatus || 500;
    return res.status(code).json({ ok: false, error: err.message || 'Server error' });
  }
};
