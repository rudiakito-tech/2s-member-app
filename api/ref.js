const admin = require('firebase-admin');

if (!admin.apps.length) {
  const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
}

const db = admin.firestore();
const GITHUB_REPO = 'rudiakito-tech/2s-member-app';
const GITHUB_RELEASES_URL = `https://github.com/${GITHUB_REPO}/releases`;

function escapeHtml(str) {
  return String(str || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

async function resolveGithubApkUrl() {
  if (process.env.APK_DOWNLOAD_URL) {
    return process.env.APK_DOWNLOAD_URL;
  }
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 2000);
  try {
    const resp = await fetch(`https://api.github.com/repos/${GITHUB_REPO}/releases/latest`, {
      headers: {
        'User-Agent': '2S-Member-Vercel',
        Accept: 'application/vnd.github+json',
      },
      signal: controller.signal,
    });
    if (resp.ok) {
      const data = await resp.json();
      const assets = Array.isArray(data.assets) ? data.assets : [];
      const apkAsset = assets.find((a) => String(a.name || '').toLowerCase().endsWith('.apk'));
      if (apkAsset && apkAsset.browser_download_url) {
        return String(apkAsset.browser_download_url);
      }
      if (data.html_url) {
        return String(data.html_url);
      }
    }
  } catch (_) {
    // Abaikan jika timeout/private, pakai fallback halaman releases
  } finally {
    clearTimeout(timer);
  }
  return GITHUB_RELEASES_URL;
}

module.exports = async (req, res) => {
  const rawCode = String((req.query && req.query.code) || '').trim().toUpperCase();
  const code = rawCode.replace(/[^A-Z0-9_-]/g, '');

  let referrerName = '';
  const lookupPromise = (async () => {
    if (!code) return;
    try {
      const snap = await db
        .collection('users')
        .where('referralCode', '==', code)
        .limit(1)
        .get();
      if (!snap.empty) {
        referrerName = String(snap.docs[0].data().name || '').trim();
      }
    } catch (_) {}
  })();

  const [_, downloadUrl] = await Promise.all([lookupPromise, resolveGithubApkUrl()]);

  const pkg = 'com.duas.service.member_2s';
  const intentUrl = `intent://open#Intent;scheme=member2s;package=${pkg};end`;
  const schemeUrl = 'member2s://open';

  const safeCode = escapeHtml(code || '2S-MEMBER');
  const safeName = escapeHtml(referrerName);
  const inviteHeadline = safeName
    ? `Undangan dari <strong>${safeName}</strong>`
    : 'Undangan Member 2S Service HP';
  const isDirectApk = downloadUrl.toLowerCase().endsWith('.apk');
  const downloadLabel = isDirectApk
    ? '⬇️ Download APK 2S Member (Terbaru)'
    : '⬇️ Download APK di GitHub Releases';

  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store, max-age=0');

  return res.status(200).send(`<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Gabung 2S Member${code ? ` • Kode ${safeCode}` : ''}</title>
  <style>
    * { box-sizing: border-box; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
    body {
      margin: 0;
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 18px;
      background: linear-gradient(160deg, #FFF8EC 0%, #FFE8C8 100%);
      color: #162238;
    }
    .card {
      width: 100%;
      max-width: 400px;
      background: #ffffff;
      border: 1.5px solid #F0DFC2;
      border-radius: 22px;
      padding: 24px 20px;
      text-align: center;
      box-shadow: 0 12px 30px rgba(22, 34, 56, 0.12);
    }
    .pill {
      display: inline-block;
      padding: 5px 12px;
      border-radius: 20px;
      background: #F3E5F5;
      color: #6A1B9A;
      font-size: 11.5px;
      font-weight: 800;
      margin-bottom: 10px;
    }
    h1 {
      margin: 0 0 6px;
      font-size: 21px;
      font-weight: 900;
      color: #162238;
    }
    .sub {
      margin: 0 0 16px;
      font-size: 13.5px;
      line-height: 1.45;
      color: #55637A;
    }
    .bonus {
      background: #E8F7EE;
      border: 1px solid #A7DFBA;
      color: #1E8E3E;
      border-radius: 12px;
      padding: 9px 12px;
      font-size: 12.5px;
      font-weight: 800;
      margin-bottom: 16px;
    }
    .code-box {
      background: #FFFBF2;
      border: 1.5px dashed #D7B889;
      border-radius: 14px;
      padding: 12px;
      margin-bottom: 16px;
    }
    .code-label {
      font-size: 11px;
      font-weight: 700;
      color: #64748B;
      margin-bottom: 4px;
      text-transform: uppercase;
    }
    .code-val {
      font-size: 24px;
      font-weight: 900;
      letter-spacing: 1.5px;
      color: #6A1B9A;
      margin-bottom: 8px;
    }
    .copy-btn {
      border: none;
      background: linear-gradient(90deg, #FFC107, #FF8F00);
      color: #162238;
      font-weight: 900;
      font-size: 12.5px;
      padding: 8px 16px;
      border-radius: 10px;
      cursor: pointer;
    }
    .btn-primary {
      display: block;
      width: 100%;
      padding: 14px 16px;
      border-radius: 14px;
      background: #F57C00;
      color: #ffffff;
      text-decoration: none;
      font-weight: 800;
      font-size: 14.5px;
      box-shadow: 0 6px 14px rgba(245, 124, 0, 0.28);
      margin-bottom: 10px;
    }
    .btn-outline {
      display: block;
      width: 100%;
      padding: 12px 14px;
      border-radius: 14px;
      background: #ffffff;
      color: #162238;
      border: 1.5px solid #CBD5E1;
      text-decoration: none;
      font-weight: 700;
      font-size: 13px;
      margin-bottom: 10px;
    }
    .btn-alt {
      display: inline-block;
      font-size: 12px;
      font-weight: 700;
      color: #6A1B9A;
      text-decoration: underline;
    }
    .steps {
      margin-top: 16px;
      padding-top: 14px;
      border-top: 1px solid #F1F5F9;
      text-align: left;
      font-size: 12px;
      color: #475569;
      line-height: 1.55;
    }
  </style>
</head>
<body>
  <div class="card">
    <div class="pill">PROGRAM AFILIASI 2S MEMBER</div>
    <h1>2S Service Handphone</h1>
    <p class="sub">${inviteHeadline} — Yuk gabung jadi member untuk dapatkan poin servis, voucher diskon, & garansi digital!</p>

    <div class="bonus">🎁 Bonus +50 Member Poin Ekstra saat daftar pakai kode ini!</div>

    ${code ? `
    <div class="code-box">
      <div class="code-label">Kode Referral</div>
      <div class="code-val" id="refCode">${safeCode}</div>
      <button class="copy-btn" id="copyBtn" onclick="copyCode()">📋 Salin Kode Referral</button>
    </div>
    ` : ''}

    <a class="btn-primary" href="${intentUrl}" onclick="copyQuietly()">Salin Kode & Buka Aplikasi 2S Member</a>
    <a class="btn-outline" href="${escapeHtml(downloadUrl)}">${escapeHtml(downloadLabel)}</a>
    <a class="btn-alt" href="${schemeUrl}">Buka Alternatif (Direct Link)</a>

    <div class="steps">
      <strong>Cara Pakai:</strong><br/>
      1. Jika belum punya aplikasi, tekan tombol <strong>Download APK</strong> di atas dan install.<br/>
      2. Salin kode referral <strong>${safeCode}</strong>.<br/>
      3. Buka aplikasi <strong>2S Member</strong> → <strong>Daftar Sekarang</strong> → tempel ke kolom <strong>Kode Referral</strong> untuk klaim +50 poin!
    </div>
  </div>

  <script>
    function copyQuietly() {
      var el = document.getElementById('refCode');
      if (el && navigator.clipboard) {
        navigator.clipboard.writeText(el.innerText.trim()).catch(function(){});
      }
    }
    function copyCode() {
      var el = document.getElementById('refCode');
      var btn = document.getElementById('copyBtn');
      if (!el) return;
      var text = el.innerText.trim();
      if (navigator.clipboard) {
        navigator.clipboard.writeText(text).then(function() {
          btn.innerText = '✓ Kode Disalin!';
        }).catch(function() {
          fallbackCopy(text, btn);
        });
      } else {
        fallbackCopy(text, btn);
      }
    }
    function fallbackCopy(text, btn) {
      var ta = document.createElement('textarea');
      ta.value = text;
      document.body.appendChild(ta);
      ta.select();
      try { document.execCommand('copy'); btn.innerText = '✓ Kode Disalin!'; } catch(e) {}
      document.body.removeChild(ta);
    }
  </script>
</body>
</html>`);
};
