module.exports = async (req, res) => {
  const pkg = 'com.duas.service.member_2s';
  const intentUrl = `intent://open#Intent;scheme=member2s;package=${pkg};end`;
  const schemeUrl = 'member2s://open';

  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store, max-age=0');

  return res.status(200).send(`<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Kembali ke 2S Member</title>
  <style>
    * { box-sizing: border-box; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
    body {
      margin: 0;
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 20px;
      background: linear-gradient(160deg, #FFF8EC 0%, #FFEED6 100%);
      color: #162238;
    }
    .card {
      width: 100%;
      max-width: 390px;
      background: #ffffff;
      border: 1.5px solid #F0DFC2;
      border-radius: 22px;
      padding: 26px 22px;
      text-align: center;
      box-shadow: 0 12px 30px rgba(22, 34, 56, 0.10);
    }
    .badge {
      width: 64px;
      height: 64px;
      margin: 0 auto 14px;
      border-radius: 50%;
      background: #E8F7EE;
      color: #1E8E3E;
      display: flex;
      align-items: center;
      justify-content: center;
      font-size: 32px;
      font-weight: 900;
    }
    h1 {
      margin: 0 0 8px;
      font-size: 20px;
      font-weight: 900;
      color: #162238;
    }
    p {
      margin: 0 0 20px;
      font-size: 13.5px;
      line-height: 1.5;
      color: #55637A;
    }
    .btn {
      display: block;
      width: 100%;
      padding: 14px 18px;
      border-radius: 14px;
      background: #F57C00;
      color: #ffffff;
      text-decoration: none;
      font-weight: 800;
      font-size: 15px;
      box-shadow: 0 6px 14px rgba(245, 124, 0, 0.28);
    }
    .btn-alt {
      display: inline-block;
      margin-top: 12px;
      font-size: 12.5px;
      font-weight: 700;
      color: #162238;
      text-decoration: underline;
    }
    .note {
      margin-top: 16px;
      font-size: 11.5px;
      color: #8492A6;
    }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">✓</div>
    <h1>WhatsApp Terkonfirmasi!</h1>
    <p>
      Nomor WhatsApp Anda telah berhasil diverifikasi.
      Anda akan diarahkan kembali ke aplikasi <strong>2S Member</strong> secara otomatis.
    </p>
    <a class="btn" href="${intentUrl}">Klik di Sini Kembali ke Aplikasi</a>
    <a class="btn-alt" href="${schemeUrl}">Buka Alternatif (Direct Link)</a>
    <div class="note">Jika tidak berpindah otomatis, silakan tekan tombol oranye di atas.</div>
  </div>
  <script>
    setTimeout(function () {
      window.location.href = "${intentUrl}";
    }, 150);
  </script>
</body>
</html>`);
};
