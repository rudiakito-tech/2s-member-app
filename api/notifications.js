const admin = require('firebase-admin');
const crypto = require('crypto');

if (!admin.apps.length) {
  const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}

const db = admin.firestore();
const ADMIN_PHONES = (process.env.ADMIN_WA_NUMBERS || '6287878078074')
  .split(',')
  .map((s) => normalizePhone(s))
  .filter(Boolean);
const SESSION_SECRET = crypto
  .createHash('sha256')
  .update(process.env.LOYALTY_SESSION_SECRET || process.env.FIREBASE_SERVICE_ACCOUNT || '2s-secret')
  .digest('hex');

function normalizePhone(raw) {
  let digits = String(raw || '').replace(/\D/g, '');
  if (digits.startsWith('0')) digits = '62' + digits.substring(1);
  return digits;
}

function verifySessionToken(token) {
  if (!token || typeof token !== 'string' || !token.includes('.')) return null;
  const [payload, signature] = token.split('.');
  const expected = crypto.createHmac('sha256', SESSION_SECRET).update(payload).digest('base64url');
  if (signature.length !== expected.length) return null;
  if (!crypto.timingSafeEqual(Buffer.from(signature), Buffer.from(expected))) return null;
  const data = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8'));
  if (!data.phone || !data.exp || Date.now() > data.exp) return null;
  return normalizePhone(data.phone);
}

async function resolveCaller(req, body) {
  const authHeader = req.headers.authorization || '';
  const bearer = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : (body.sessionToken || '');
  const sessionPhone = verifySessionToken(bearer);
  if (sessionPhone) return sessionPhone;

  if (body.firebaseIdToken) {
    const decoded = await admin.auth().verifyIdToken(body.firebaseIdToken);
    const email = String(decoded.email || '').toLowerCase();
    if (email) {
      const query = await db.collection('users').where('email', '==', email).limit(1).get();
      if (!query.empty) return normalizePhone(query.docs[0].id);
    }
  }
  return null;
}

async function sendToPhone(phone, payload) {
  const snap = await db.collection('users').doc(normalizePhone(phone)).collection('deviceTokens').get();
  if (snap.empty) return { ok: true, sent: 0 };

  const tokens = [];
  for (const doc of snap.docs) {
    const token = String(doc.data().token || '').trim();
    if (token) tokens.push(token);
  }
  if (!tokens.length) return { ok: true, sent: 0 };

  const response = await admin.messaging().sendEachForMulticast({
    tokens,
    notification: {
      title: String(payload.title || '2S Member'),
      body: String(payload.body || ''),
    },
    data: Object.fromEntries(
      Object.entries(payload.data || {}).map(([key, value]) => [key, String(value ?? '')]),
    ),
    android: { priority: 'high', notification: { defaultSound: true } },
  });

  await Promise.all(response.responses.map(async (item, index) => {
    if (item.success) return;
    const code = item.error && item.error.code;
    if (code === 'messaging/registration-token-not-registered' || code === 'messaging/invalid-registration-token') {
      await snap.docs[index].ref.delete();
    }
  }));

  return { ok: true, sent: response.successCount, failed: response.failureCount };
}

async function saveInboxNotification(phone, payload) {
  await db.collection('users').doc(normalizePhone(phone)).collection('notifications').add({
    title: String(payload.title || '2S Member'),
    body: String(payload.body || ''),
    type: String(payload.data && payload.data.type ? payload.data.type : 'promo'),
    data: payload.data || {},
    isRead: false,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  if (req.method === 'OPTIONS') return res.status(204).end();
  if (req.method === 'GET') return res.status(200).json({ ok: true, service: '2S FCM Notifications API' });
  if (req.method !== 'POST') return res.status(405).json({ ok: false, error: 'Method not allowed' });

  try {
    const body = typeof req.body === 'string' ? JSON.parse(req.body) : (req.body || {});
    const callerPhone = await resolveCaller(req, body);
    if (!callerPhone) return res.status(401).json({ ok: false, error: 'Sesi login tidak valid.' });

    if (body.action === 'register_device_token') {
      const token = String(body.token || '').trim();
      if (!token) return res.status(400).json({ ok: false, error: 'FCM token kosong.' });
      const tokenId = crypto.createHash('sha256').update(token).digest('hex');
      await db.collection('users').doc(callerPhone).collection('deviceTokens').doc(tokenId).set({
        token,
        platform: String(body.platform || 'android'),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
      return res.status(200).json({ ok: true });
    }

    if (body.action === 'remove_device_token') {
      const token = String(body.token || '').trim();
      if (token) {
        const tokenId = crypto.createHash('sha256').update(token).digest('hex');
        await db.collection('users').doc(callerPhone).collection('deviceTokens').doc(tokenId).delete();
      }
      return res.status(200).json({ ok: true });
    }

    if (body.action === 'send_notification') {
      const targetPhone = normalizePhone(body.targetPhone);
      if (!targetPhone) return res.status(400).json({ ok: false, error: 'Nomor penerima wajib diisi.' });
      if (!ADMIN_PHONES.includes(callerPhone) && callerPhone !== targetPhone) {
        return res.status(403).json({ ok: false, error: 'Hanya admin yang dapat mengirim notifikasi.' });
      }
      const payload = {
        title: String(body.title || 'Update 2S Member'),
        body: String(body.body || ''),
        data: body.data || {},
      };
      const result = await sendToPhone(targetPhone, payload);
      await saveInboxNotification(targetPhone, payload);
      return res.status(200).json(result);
    }

    if (body.action === 'broadcast_notification') {
      if (!ADMIN_PHONES.includes(callerPhone)) {
        return res.status(403).json({ ok: false, error: 'Hanya admin yang dapat mengirim broadcast.' });
      }
      const title = String(body.title || 'Promo 2S Member').trim();
      const notificationBody = String(body.body || '').trim();
      if (!title || !notificationBody) return res.status(400).json({ ok: false, error: 'Judul dan isi promo wajib diisi.' });

      const payload = {
        title,
        body: notificationBody,
        data: {
          type: 'promo',
          ...(body.data || {}),
        },
      };
      const users = await db.collection('users').get();
      let sent = 0;
      let saved = 0;
      for (const doc of users.docs) {
        const result = await sendToPhone(doc.id, payload);
        sent += Number(result.sent || 0);
        await saveInboxNotification(doc.id, payload);
        saved++;
      }
      return res.status(200).json({ ok: true, sent, saved });
    }

    return res.status(400).json({ ok: false, error: 'Action tidak dikenali.' });
  } catch (error) {
    console.error('FCM Notification API Error:', error);
    return res.status(500).json({ ok: false, error: 'Gagal memproses notifikasi.' });
  }
};
