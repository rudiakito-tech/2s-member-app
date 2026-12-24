# 2S Member App

Aplikasi Flutter untuk digitalisasi layanan 2S Service Handphone, member loyalty, store, voucher, referral, dan servis pelanggan.

## Fitur utama

- Otentikasi member dan admin
- Riwayat servis, garansi, status order, dan nota
- Loyalty poin, check-in, misi, spin, dan penyesuaian poin
- Voucher member dan penukaran voucher store
- Program affiliate dan pencairan komisi
- Promo, katalog produk, cabang, dan notifikasi inbox
- Firebase Cloud Messaging (FCM) untuk push notifikasi Android

## Notifikasi FCM

Alur notifikasi aplikasi:

1. Setelah login member, aplikasi mengambil FCM registration token Android.
2. Token didaftarkan ke:
   `users/{nomor-telepon}/deviceTokens/{hash-token}`
3. API backend `POST /api/notifications` memverifikasi sesi atau Firebase ID token.
4. Admin dapat mengirim promo ke satu nomor atau broadcast ke seluruh member.
5. Firebase Admin mengirim push notification dan menghapus token yang sudah tidak terdaftar.
6. Notifikasi juga disimpan ke:
   `users/{nomor-telepon}/notifications`
   sehingga tetap tampil sebagai inbox meski push tidak diterima.

Jenis notifikasi yang sudah memiliki navigasi khusus:

- `service_status` membuka detail servis atau riwayat servis
- `store_order` membuka pesanan store
- `affiliate_withdrawal` membuka halaman affiliate
- `voucher` membuka voucher saya
- `loyalty` membuka check-in/misi atau riwayat poin
- `promo` membuka daftar promo

Saat aplikasi dibuka dari notifikasi, foreground, atau kondisi terminated, data `type` dan `action` digunakan untuk membuka halaman tujuan.

## Konfigurasi backend

Endpoint backend didefinisikan di `lib/app_config.dart` dan saat ini mengarah ke:

```text
https://2s-member-app.vercel.app
```

Environment variable yang digunakan oleh `api/notifications.js`:

| Variable | Kegunaan |
|---|---|
| `FIREBASE_SERVICE_ACCOUNT` | JSON service account Firebase Admin |
| `LOYALTY_SESSION_SECRET` | Secret untuk memverifikasi session token loyalty |
| `ADMIN_WA_NUMBERS` | Daftar nomor admin dipisahkan koma (default: `6287878078074`) |

Environment variable GitHub Actions untuk build Android:

| Secret | Kegunaan |
|---|---|
| `GOOGLE_SERVICES_JSON_B64` | File `android/app/google-services.json` yang dikodekan Base64 |
| `DEBUG_KEYSTORE_BASE64` | Keystore Android opsional untuk build stabil |

## Menjalankan aplikasi

```bash
flutter pub get
flutter analyze
flutter test test/loyalty_engine_test.dart
flutter run
```

Untuk menghasilkan APK release:

```bash
flutter build apk --release
```

GitHub Actions akan membuat Android project apabila folder `android/` belum ada, menerapkan konfigurasi permission FCM, dan menambahkan Google Services plugin saat secret tersedia.

## Checklist operasional FCM

- Aktifkan Cloud Messaging pada Firebase project.
- Isi `GOOGLE_SERVICES_JSON_B64` dengan file `google-services.json` milik project Firebase yang sama dengan `firebaseAndroidOptions`.
- Konfigurasikan `FIREBASE_SERVICE_ACCOUNT` pada deployment Vercel.
- Pastikan aplikasi mengizinkan notifikasi dan nomor admin tercantum di `ADMIN_WA_NUMBERS`.
- Saat logout, token perangkat akan dihapus dari backend dan FCM.
- Token yang tidak valid atau sudah tidak terdaftar akan dibersihkan otomatis oleh API.
