# Continuation Handoff

Dokumen ini digunakan untuk melanjutkan pekerjaan aplikasi 2S Member pada sesi AI berikutnya.

## Status terakhir

- Branch aktif: `main`
- Sinkron dengan remote: `origin/main`
- Commit terbaru: `8351787 Add FCM notification support and documentation`
- Repository: `rudiakito-tech/2s-member-app`
- README sudah diperbarui dan tersedia di `README.md`

Perubahan yang sudah dipush:

- Backend FCM: `api/notifications.js`
- Service Firebase Messaging: `lib/fcm_notification_service.dart`
- Halaman inbox dan admin broadcast: `lib/notification_page.dart`
- Registrasi token, inbox, logout, dan pemicu notifikasi: `lib/data_store.dart`
- Inisialisasi Firebase Messaging dan penanganan pembukaan notifikasi: `lib/main.dart`
- Dependency: `firebase_messaging` di `pubspec.yaml`

## Ringkasan implementasi FCM

Alur utama:

1. Setelah login, aplikasi mengambil FCM registration token.
2. Token disimpan ke Firestore:
   `users/{nomor-telepon}/deviceTokens/{hash-token}`
3. Admin dapat mengirim ke satu pelanggan atau seluruh member melalui backend:
   `POST /api/notifications`
4. Backend mengirim pesan melalui Firebase Admin SDK.
5. Token yang sudah tidak terdaftar atau tidak valid dihapus otomatis.
6. Pesan juga disimpan ke Firestore inbox:
   `users/{nomor-telepon}/notifications`
7. Klik foreground atau pembukaan aplikasi dapat mengarah ke halaman berdasarkan data `type`.

Jenis `type` yang sudah memiliki navigasi:

- `service_status`
- `store_order`
- `affiliate_withdrawal`
- `voucher`
- `loyalty`
- `promo`

## Konfigurasi yang harus dipastikan

Environment variable Vercel untuk backend:

- `FIREBASE_SERVICE_ACCOUNT`
- `LOYALTY_SESSION_SECRET`
- `ADMIN_WA_NUMBERS`

GitHub Actions secret untuk build Android:

- `GOOGLE_SERVICES_JSON_B64`
- `DEBUG_KEYSTORE_BASE64`

Konfigurasi aplikasi juga ada di:

- `lib/app_config.dart`
- Firebase project: `fir-member-78791`
- Backend: `https://2s-member-app.vercel.app`

Pastikan `google-services.json` berasal dari project Firebase yang sama dengan `firebaseAndroidOptions` di `lib/app_config.dart`.

## Pekerjaan yang masih perlu dilakukan

1. Jalankan validasi Flutter saat Flutter SDK tersedia.
2. Pastikan environment variable Vercel sudah terisi.
3. Pastikan secret `GOOGLE_SERVICES_JSON_B64` sudah terisi di GitHub Actions.
4. Uji pendaftaran token setelah login di perangkat Android.
5. Uji pengiriman notifikasi ke satu pelanggan.
6. Uji broadcast ke seluruh pelanggan.
7. Uji foreground notification, notification open app, dan terminated state.
8. Pastikan status unread/read, hapus semua, dan navigasi inbox bekerja.
9. Perbaiki atau commit perubahan lokal lain yang masih belum berkaitan dengan FCM.
10. Verifikasi build setelah upgrade `firebase_messaging` menjadi `^17.2.0`.

## Perubahan lokal yang belum dipush

Saat handoff dibuat, masih ada perubahan yang belum dicommit:

- `.github/workflows/build-apk.yml`
- `lib/admin_dashboard_shell.dart`
- `lib/dashboard_template.dart`
- `lib/models.dart`
- `node_modules/`
- `package-lock.json`

Jangan commit atau hapus `node_modules/` kecuali sudah diputuskan bahwa folder tersebut memang perlu dibersihkan.

## Perintah validasi

```bash
git pull --ff-only origin main
flutter pub get
flutter analyze
flutter test test/loyalty_engine_test.dart
flutter build apk --release
node --check api/notifications.js
git diff --check
```

## Prioritas sesi berikutnya

Verifikasi FCM secara end-to-end di Android dan pastikan token, permission, inbox, serta navigasi notifikasi benar-benar bekerja pada build release.
