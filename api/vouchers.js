const admin = require('firebase-admin');
const crypto = require('crypto');

if (!admin.apps.length) {
  const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
}

const db = admin.firestore();

function normalizePhone(raw) {
  let d = String(raw || '').replace(/\D/g, '');
  if (d.startsWith('0')) d = '62' + d.substring(1);
  return d;
}

const ADMIN_PHONES = (process.env.ADMIN_WA_NUMBERS || '6287878078074')
  .split(',')
  .map((s) => normalizePhone(s.trim()))
  .filter(Boolean);

const SESSION_SECRET = crypto
  .createHash('sha256')
  .update(process.env.LOYALTY_SESSION_SECRET || process.env.FIREBASE_SERVICE_ACCOUNT || '2s-secret')
  .digest('hex');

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
  if (session) return normalizePhone(session.phone);

  if (body.firebaseIdToken) {
    const decoded = await admin.auth().verifyIdToken(body.firebaseIdToken);
    const email = String(decoded.email || '').toLowerCase();
    if (email) {
      const q = await db.collection('users').where('email', '==', email).limit(1).get();
      if (!q.empty) return normalizePhone(q.docs[0].id);
    }
  }
  return null;
}

function fail(status, message) {
  const err = new Error(message);
  err.httpStatus = status;
  return err;
}

function isTempTarget(raw) {
  return String(raw || '').trim().toUpperCase().startsWith('TEMP-');
}

function resolveTargetPhone(rawTarget, callerPhone) {
  const raw = String(rawTarget || '').trim();
  if (!raw) return callerPhone;
  if (isTempTarget(raw)) {
    if (!ADMIN_PHONES.includes(callerPhone)) {
      throw fail(403, 'Hanya Admin yang dapat memproses transaksi TEMP.');
    }
    return raw.toUpperCase();
  }
  const normalized = normalizePhone(raw);
  if (normalized !== callerPhone && !ADMIN_PHONES.includes(callerPhone)) {
    throw fail(403, 'Akses ditolak: Anda tidak dapat menggunakan voucher untuk akun lain.');
  }
  return normalized;
}

function validateUserVoucherDoc(uv, { targetType = '', subtotal = null, now = new Date() }) {
  if (uv.status === 'used') throw fail(409, 'Voucher ini sudah pernah digunakan.');
  if (uv.expiresAt && uv.expiresAt.toDate && now > uv.expiresAt.toDate()) {
    throw fail(400, 'Voucher ini sudah melewati masa berlaku (kadaluarsa).');
  }
  const appTo = String(uv.applicableTo || 'Semua');
  if (targetType && appTo !== 'Semua' && appTo.toLowerCase() !== targetType.toLowerCase()) {
    throw fail(400, `Voucher ini hanya berlaku untuk transaksi ${appTo}.`);
  }
  const minSpend = Number(uv.minSpend || 0);
  if (subtotal !== null && Number.isFinite(subtotal) && subtotal < minSpend) {
    throw fail(400, `Minimal transaksi Rp ${minSpend.toLocaleString('id-ID')} untuk memakai voucher ini.`);
  }
}

function validateEventVoucherDoc(ev, { targetType = '', subtotal = null, now = new Date(), userClaimCount = 0, isTemp = false }) {
  if (ev.isActive === false) throw fail(400, 'Kode voucher event ini sedang nonaktif.');
  if (ev.startAt && ev.startAt.toDate && now < ev.startAt.toDate()) {
    throw fail(400, 'Periode promo voucher event ini belum dimulai.');
  }
  if (ev.expiresAt && ev.expiresAt.toDate && now > ev.expiresAt.toDate()) {
    throw fail(400, 'Kode voucher event ini sudah berakhir (kadaluarsa).');
  }
  const quota = Number(ev.quota ?? -1);
  const usedCount = Number(ev.usedCount ?? 0);
  if (quota >= 0 && usedCount >= quota) {
    throw fail(400, 'Maaf, kuota voucher event ini sudah habis.');
  }
  const appTo = String(ev.applicableTo || 'Semua');
  if (targetType && appTo !== 'Semua' && appTo.toLowerCase() !== targetType.toLowerCase()) {
    throw fail(400, `Kode voucher event ini hanya berlaku untuk transaksi ${appTo}.`);
  }
  const minSpend = Number(ev.minSpend || 0);
  if (subtotal !== null && Number.isFinite(subtotal) && subtotal < minSpend) {
    throw fail(400, `Minimal transaksi Rp ${minSpend.toLocaleString('id-ID')} untuk kode voucher ini.`);
  }
  if (ev.memberOnly === true && isTemp) {
    throw fail(400, 'Kode voucher event ini khusus pelanggan terdaftar (bukan Tanpa No. HP).');
  }
  const maxPerUser = Number(ev.maxPerUser ?? 1);
  if (!isTemp && maxPerUser > 0 && userClaimCount >= maxPerUser) {
    throw fail(400, `Pelanggan ini sudah mencapai batas pemakaian (${maxPerUser}x) untuk kode voucher event ini.`);
  }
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

    // 2. VALIDASI KODE / QR VOUCHER (VOUCHER MILIK PELANGGAN MAUPUN VOUCHER DISKON EVENT)
    if (action === 'validate_voucher') {
      const rawInput = String(body.rawInput || body.code || '').trim();
      const targetType = String(body.targetType || '').trim();
      const subtotal = body.subtotal !== undefined && body.subtotal !== null ? Number(body.subtotal) : null;
      const targetPhone = resolveTargetPhone(body.targetPhone, callerPhone);
      const tempTarget = isTempTarget(targetPhone);

      if (!rawInput) return res.status(400).json({ ok: false, error: 'Kode atau QR voucher wajib diisi.' });

      // A. Cek format QR Voucher Pribadi: 2SVOUCHER|ownerPhone|userVoucherId|code
      if (rawInput.toUpperCase().startsWith('2SVOUCHER|')) {
        const parts = rawInput.split('|');
        if (parts.length < 3) {
          return res.status(400).json({ ok: false, error: 'Format QR Voucher tidak valid.' });
        }
        const ownerPhone = normalizePhone(parts[1]);
        const uvId = String(parts[2] || '').trim();

        if (tempTarget) {
          return res.status(403).json({ ok: false, error: `Voucher pribadi milik akun ${ownerPhone} tidak bisa dipakai untuk transaksi Tanpa No. HP.` });
        }
        if (targetPhone && ownerPhone !== targetPhone) {
          return res.status(403).json({ ok: false, error: `Ditolak: Voucher ini milik akun lain (${ownerPhone}), tidak bisa dipakai untuk pelanggan ini!` });
        }

        const uvSnap = await db.collection('users').doc(ownerPhone).collection('myVouchers').doc(uvId).get();
        if (!uvSnap.exists) {
          return res.status(404).json({ ok: false, error: 'Voucher tidak ditemukan di akun pelanggan ini.' });
        }
        const uv = uvSnap.data() || {};
        validateUserVoucherDoc(uv, { targetType, subtotal, now });

        return res.status(200).json({
          ok: true,
          voucherKind: 'user',
          ownerPhone,
          voucher: {
            id: String(uv.id || uvSnap.id),
            voucherId: String(uv.voucherId || ''),
            code: String(uv.code || ''),
            title: String(uv.title || 'Voucher Diskon'),
            description: String(uv.description || ''),
            terms: String(uv.terms || ''),
            applicableTo: String(uv.applicableTo || 'Semua'),
            discountAmount: Number(uv.discountAmount || 0),
            minSpend: Number(uv.minSpend || 0),
          },
        });
      }

      // B. Cek format QR Voucher Event: 2SEVENT|CODE atau input teks manual CODE
      const upperCode = rawInput.toUpperCase().startsWith('2SEVENT|')
        ? rawInput.split('|').slice(1).join('|').trim().toUpperCase()
        : rawInput.toUpperCase();

      // B1. Jika bukan akun TEMP & bukan prefiks 2SEVENT|, cek dulu di myVouchers milik pelanggan target
      if (!tempTarget && !rawInput.toUpperCase().startsWith('2SEVENT|')) {
        const uvQ = await db.collection('users').doc(targetPhone).collection('myVouchers')
          .where('code', '==', upperCode)
          .get();

        if (!uvQ.empty) {
          let validDoc = null;
          let lastErr = null;
          for (const d of uvQ.docs) {
            try {
              validateUserVoucherDoc(d.data() || {}, { targetType, subtotal, now });
              validDoc = d;
              break;
            } catch (e) {
              lastErr = e;
            }
          }
          if (!validDoc && lastErr) throw lastErr;
          if (validDoc) {
            const uv = validDoc.data() || {};
            return res.status(200).json({
              ok: true,
              voucherKind: 'user',
              ownerPhone: targetPhone,
              voucher: {
                id: String(uv.id || validDoc.id),
                voucherId: String(uv.voucherId || ''),
                code: String(uv.code || upperCode),
                title: String(uv.title || 'Voucher Diskon'),
                description: String(uv.description || ''),
                terms: String(uv.terms || ''),
                applicableTo: String(uv.applicableTo || 'Semua'),
                discountAmount: Number(uv.discountAmount || 0),
                minSpend: Number(uv.minSpend || 0),
              },
            });
          }
        }
      }

      // B2. Cek di koleksi event_vouchers (Voucher Diskon Event / Promo Umum)
      const evQ = await db.collection('event_vouchers').where('code', '==', upperCode).limit(1).get();
      if (evQ.empty) {
        return res.status(404).json({
          ok: false,
          error: `Kode "${upperCode}" tidak ditemukan di voucher pelanggan ini maupun voucher promo event aktif.`,
        });
      }

      const evDoc = evQ.docs[0];
      const ev = evDoc.data() || {};
      let claimCount = 0;
      if (!tempTarget) {
        const claimSnap = await evDoc.ref.collection('claims').doc(targetPhone).get();
        if (claimSnap.exists) claimCount = Number(claimSnap.data().count || 0);
      }

      validateEventVoucherDoc(ev, { targetType, subtotal, now, userClaimCount: claimCount, isTemp: tempTarget });

      return res.status(200).json({
        ok: true,
        voucherKind: 'event',
        voucher: {
          id: evDoc.id,
          code: String(ev.code || upperCode),
          title: String(ev.title || `Promo ${upperCode}`),
          description: String(ev.description || ''),
          terms: String(ev.terms || ''),
          applicableTo: String(ev.applicableTo || 'Semua'),
          discountAmount: Number(ev.discountAmount || 0),
          minSpend: Number(ev.minSpend || 0),
          quota: Number(ev.quota ?? -1),
          usedCount: Number(ev.usedCount ?? 0),
          maxPerUser: Number(ev.maxPerUser ?? 1),
          memberOnly: ev.memberOnly === true,
        },
      });
    }

    // 3. GUNAKAN VOUCHER MILIK MEMBER (MENANDAI STATUS MENJADI "SUDAH DIGUNAKAN")
    if (action === 'use_user_voucher') {
      const userVoucherId = String(body.userVoucherId || '').trim();
      const usedRef = String(body.usedRef || '').trim();
      const targetType = String(body.targetType || '').trim();
      const subtotal = body.subtotal !== undefined && body.subtotal !== null ? Number(body.subtotal) : null;
      const targetPhone = resolveTargetPhone(body.targetPhone, callerPhone);

      if (!userVoucherId) return res.status(400).json({ ok: false, error: 'userVoucherId wajib diisi.' });
      if (isTempTarget(targetPhone)) {
        return res.status(400).json({ ok: false, error: 'Akun TEMP tidak memiliki voucher pribadi.' });
      }

      const result = await db.runTransaction(async (tx) => {
        const uvRef = db.collection('users').doc(targetPhone).collection('myVouchers').doc(userVoucherId);
        const uvSnap = await tx.get(uvRef);
        if (!uvSnap.exists) throw fail(404, `Voucher tidak ditemukan di Voucher Saya (${targetPhone}).`);

        const uv = uvSnap.data() || {};
        validateUserVoucherDoc(uv, { targetType, subtotal, now });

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
          title: String(uv.title || ''),
        };
      });

      return res.status(200).json({ ok: true, ...result });
    }

    // 4. GUNAKAN KODE VOUCHER DISKON EVENT (ATOMIC + IDEMPOTEN PER NOTA)
    if (action === 'use_event_voucher') {
      const eventVoucherId = String(body.eventVoucherId || '').trim();
      const codeInput = String(body.code || '').trim().toUpperCase();
      const usedRef = String(body.usedRef || '').trim();
      const targetType = String(body.targetType || '').trim();
      const subtotal = body.subtotal !== undefined && body.subtotal !== null ? Number(body.subtotal) : null;
      const targetPhone = resolveTargetPhone(body.targetPhone, callerPhone);
      const tempTarget = isTempTarget(targetPhone);

      let evId = eventVoucherId;
      if (!evId && codeInput) {
        const q = await db.collection('event_vouchers').where('code', '==', codeInput).limit(1).get();
        if (q.empty) return res.status(404).json({ ok: false, error: `Kode voucher event "${codeInput}" tidak ditemukan.` });
        evId = q.docs[0].id;
      }
      if (!evId) return res.status(400).json({ ok: false, error: 'eventVoucherId atau code wajib diisi.' });

      const result = await db.runTransaction(async (tx) => {
        const evRef = db.collection('event_vouchers').doc(evId);
        const safeRefId = usedRef ? usedRef.replace(/[^A-Za-z0-9_-]/g, '_') : '';
        const usageRef = safeRefId ? evRef.collection('usages').doc(safeRefId) : null;
        const claimRef = !tempTarget ? evRef.collection('claims').doc(targetPhone) : null;

        const [evSnap, usageSnap, claimSnap] = await Promise.all([
          tx.get(evRef),
          usageRef ? tx.get(usageRef) : Promise.resolve(null),
          claimRef ? tx.get(claimRef) : Promise.resolve(null),
        ]);

        if (!evSnap.exists) throw fail(404, 'Voucher event tidak ditemukan.');
        const ev = evSnap.data() || {};

        if (usageSnap && usageSnap.exists) {
          return {
            eventVoucherId: evId,
            code: String(ev.code || ''),
            title: String(ev.title || ''),
            discountAmount: Number(ev.discountAmount || 0),
            alreadyApplied: true,
          };
        }

        const claimCount = claimSnap && claimSnap.exists ? Number(claimSnap.data().count || 0) : 0;
        validateEventVoucherDoc(ev, { targetType, subtotal, now, userClaimCount: claimCount, isTemp: tempTarget });

        tx.update(evRef, {
          usedCount: admin.firestore.FieldValue.increment(1),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        if (claimRef) {
          tx.set(claimRef, {
            phone: targetPhone,
            count: claimCount + 1,
            lastUsedRef: usedRef,
            lastUsedAt: admin.firestore.FieldValue.serverTimestamp(),
          }, { merge: true });
        }

        if (usageRef) {
          tx.set(usageRef, {
            usedRef,
            targetPhone,
            appliedBy: callerPhone,
            discountAmount: Number(ev.discountAmount || 0),
            usedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
        }

        return {
          eventVoucherId: evId,
          code: String(ev.code || ''),
          title: String(ev.title || ''),
          discountAmount: Number(ev.discountAmount || 0),
        };
      });

      return res.status(200).json({ ok: true, ...result });
    }

    // 5. ADMIN: BUAT / EDIT VOUCHER DISKON EVENT
    if (action === 'admin_upsert_event_voucher') {
      if (!ADMIN_PHONES.includes(callerPhone)) {
        return res.status(403).json({ ok: false, error: 'Hanya Admin yang dapat mengelola voucher event.' });
      }
      const ev = body.eventVoucher || {};
      const id = String(ev.id || '').trim();
      const code = String(ev.code || '').trim().toUpperCase().replace(/\s+/g, '');
      if (!code) return res.status(400).json({ ok: false, error: 'Kode voucher event wajib diisi.' });

      const existingSameCode = await db.collection('event_vouchers').where('code', '==', code).limit(1).get();
      if (!existingSameCode.empty && existingSameCode.docs[0].id !== id) {
        return res.status(409).json({ ok: false, error: `Kode "${code}" sudah dipakai voucher event lain.` });
      }

      const validDays = Number(ev.validDays ?? 0);
      let expiresAtTs = null;
      if (ev.expiresAtMs) {
        expiresAtTs = admin.firestore.Timestamp.fromMillis(Number(ev.expiresAtMs));
      } else if (validDays > 0) {
        expiresAtTs = admin.firestore.Timestamp.fromDate(new Date(now.getTime() + validDays * 24 * 60 * 60 * 1000));
      }

      const payload = {
        code,
        title: String(ev.title || `Promo Event ${code}`).trim(),
        description: String(ev.description || '').trim(),
        terms: String(ev.terms || '').trim(),
        applicableTo: String(ev.applicableTo || 'Servis'),
        discountAmount: Math.max(0, Math.floor(Number(ev.discountAmount || 0))),
        minSpend: Math.max(0, Math.floor(Number(ev.minSpend || 0))),
        quota: Math.floor(Number(ev.quota ?? -1)),
        maxPerUser: Math.floor(Number(ev.maxPerUser ?? 1)),
        memberOnly: ev.memberOnly === true,
        isActive: ev.isActive !== false,
        expiresAt: expiresAtTs,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      };

      if (id) {
        await db.collection('event_vouchers').doc(id).set(payload, { merge: true });
        return res.status(200).json({ ok: true, id, code });
      } else {
        const docRef = await db.collection('event_vouchers').add({
          ...payload,
          usedCount: 0,
          createdBy: callerPhone,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        return res.status(200).json({ ok: true, id: docRef.id, code });
      }
    }

    // 6. ADMIN: AKTIF / NONAKTIFKAN VOUCHER EVENT
    if (action === 'admin_toggle_event_voucher') {
      if (!ADMIN_PHONES.includes(callerPhone)) {
        return res.status(403).json({ ok: false, error: 'Hanya Admin yang dapat mengubah status voucher event.' });
      }
      const id = String(body.id || '').trim();
      const isActive = body.isActive === true;
      if (!id) return res.status(400).json({ ok: false, error: 'id wajib diisi.' });
      await db.collection('event_vouchers').doc(id).update({
        isActive,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return res.status(200).json({ ok: true, id, isActive });
    }

    return res.status(400).json({ ok: false, error: `Action tidak dikenal: ${action}` });
  } catch (err) {
    const code = err.httpStatus || 500;
    return res.status(code).json({ ok: false, error: err.message || 'Server error' });
  }
};
