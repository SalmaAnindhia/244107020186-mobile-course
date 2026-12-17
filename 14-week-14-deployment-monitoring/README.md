# Week 14 — Deployment dan Monitoring (Beta Release & Telemetry)

Panduan: [Codelab #14 | Deployment dan Monitoring](https://jti-polinema.github.io/flutter-codelab/14-minggu-14-deployment-monitoring/index.html)

## Tujuan

Melanjutkan aplikasi **Campus Notification App** dari [`13-week-13-ci-cd-automation`](../13-week-13-ci-cd-automation/) untuk menyiapkan kandidat rilis beta (`1.2.0+3`), mengintegrasikan **Firebase Crashlytics** (`FlutterError.onError` & `PlatformDispatcher.instance.onError`) dan **Firebase Analytics** (`beta_feedback_sent`), menerapkan sanitasi PII/kredensial pada log dan parameter event, serta mendokumentasikan evaluasi rilis pada [`docs/release-report.md`](docs/release-report.md) — tetap tanpa menambahkan folder `android/`/Gradle.

---

## Implementasi Deployment & Monitoring

1. **Kandidat Rilis & Versioning:**
   - Versi pada [`pubspec.yaml`](pubspec.yaml) dinaikkan dari `1.1.0+2` menjadi **`1.2.0+3`** dengan dependensi `firebase_crashlytics: ^5.0.0` dan `firebase_analytics: ^12.0.0`.
2. **Telemetry Service & Sanitasi Data ([`lib/monitoring/telemetry_service.dart`](lib/monitoring/telemetry_service.dart)):**
   - Abstraksi `TelemetryClient` (`FirebaseTelemetryClient` untuk runtime, `_FakeTelemetryClient` untuk pengujian otomatis terisolasi).
   - `configureCrashReporting()` di [`lib/main.dart`](lib/main.dart) memasang handler error global `FlutterError.onError` dan `PlatformDispatcher.instance.onError` setelah `Firebase.initializeApp()`.
   - `TelemetryService.sanitizeLogText()` & `TelemetryService.sanitizeParameters()` menyensor token (`Bearer`, `mock-access`, `AIza...`), email, nomor HP, dan NIK 16 digit serta membuang key sensitif (`email`, `password`, `token`, `api_key`, `phone`, `nik`) sebelum pengiriman ke Crashlytics, Analytics, atau AI.
3. **Pemicu Uji Event Beta di UI ([`lib/pages/home_page.dart`](lib/pages/home_page.dart)):**
   - Tombol **Kirim Beta Feedback** (`beta_feedback_button`) mencatat event non-sensitif `beta_feedback_sent` dengan parameter `screen_name: 'home'` dan `app_version: '1.2.0+3'`.
   - Tombol **Uji Non-Fatal Telemetry** (`non_fatal_test_button`) mengirim error non-fatal uji melalui `recordNonFatal(...)`.
4. **Pengujian Otomatis ([`test/telemetry_monitoring_test.dart`](test/telemetry_monitoring_test.dart)):**
   - 4 test baru memverifikasi sensor PII/token pada log, pemblokiran key sensitif pada parameter Analytics, pencatatan `beta_feedback_sent` & `recordNonFatal`, serta interaksi dua tombol telemetry di `HomePage`.

---

## Dokumentasi Event & Parameter Analytics

| Nama Event | Parameter Aman | Tujuan Evaluasi | Data yang Diblokir |
|---|---|---|---|
| `beta_feedback_sent` | `screen_name`, `app_version` | Memantau keterlibatan tester beta mengirim sinyal umpan balik per versi build | `email`, `password`, `token`, `access_token`, `refresh_token`, `api_key`, `phone`, `nik` |

---

## Cara Menjalankan

```powershell
$tmp = "D:\244107020186-mobile-course\.flutter_tmp"
New-Item -ItemType Directory -Force $tmp | Out-Null
$env:TEMP = $tmp
$env:TMP = $tmp

cd 14-week-14-deployment-monitoring
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test
flutter test -d flutter-tester integration_test\app_test.dart

cd ..
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
```

> **Keterbatasan Distribusi Nyata:** Karena modul ini tidak menyertakan folder `android/` (Gradle) maupun akses akun Google Play Console / Firebase Console live, langkah `flutter build appbundle --release`, instalasi ke perangkat Android fisik, dan verifikasi dashboard Firebase didokumentasikan secara jujur pada [`docs/release-report.md`](docs/release-report.md) tanpa membuat bukti dashboard palsu.

---

## Hasil yang Dicapai

### 1. Bukti Screenshot UI Telemetry & Ringkasan Rilis (`screenshots/`)

| Event Analytics `beta_feedback_sent` | Uji Non-Fatal Crashlytics (`v1.2.0+3`) | Ringkasan Verifikasi Rilis & Telemetry |
|---|---|---|
| ![Beta feedback UI](screenshots/beta_feedback_ui.png) | ![Non-fatal telemetry UI](screenshots/non_fatal_telemetry_ui.png) | ![Ringkasan verifikasi rilis](screenshots/release_telemetry_summary.png) |

### 2. Bukti Eksekusi Mesin (Semua Lulus)

```text
> dart format --output=none --set-exit-if-changed lib test integration_test
Formatted 34 files (0 changed) in 0.32 seconds.

> flutter analyze --fatal-infos
Analyzing 14-week-14-deployment-monitoring...
No issues found! (ran in 4.9s)

> flutter test
00:23 +46: All tests passed!

> flutter test -d flutter-tester integration_test\app_test.dart
00:05 +1: All tests passed!
```

Laporan rilis lengkap (bukti pemeriksaan, temuan, log AI tersamarkan, keputusan **HOLD** perluasan rilis sebelum uji AAB/perangkat, dan langkah lanjut) tersedia di [`docs/release-report.md`](docs/release-report.md).

---

## Refleksi

**1. Bukti apa yang diperlukan sebelum memperluas distribusi beta?**
Sebelum memperluas distribusi beta ke kelompok pengguna lebih besar, tim memerlukan: (a) hasil pemeriksaan statis & automated test yang seluruhnya hijau (`flutter analyze --fatal-infos`, unit/widget/integration test), (b) build AAB bertanda tangan yang terverifikasi di perangkat uji fisik melalui track Internal testing / Firebase App Distribution, (c) sinyal awal crash-free sessions dan event Analytics (`beta_feedback_sent`) yang bersih di dashboard, serta (d) catatan reproduksi dari tester tanpa masalah blocker di alur utama.

**2. Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?**
Keputusan diambil berdasarkan bukti risiko terhadap alur inti: bila muncul crash atau regresi pada alur login, deep link pengumuman, atau fitur AI — atau bila bukti build/perangkat fisik belum lengkap seperti kondisi modul saat ini — maka perluasan distribusi **ditahan (HOLD)** hingga bug direproduksi, diperbaiki pada build number baru, dan diverifikasi ulang. Rilis hanya dilanjutkan bila seluruh blocker teratasi dan crash-free rate memenuhi ambang tim.

**3. Data apa yang tidak perlu dikirim ke layanan monitoring?**
Data yang tidak boleh dikirim ke Crashlytics, Analytics, maupun AI adalah password, access/refresh token, API key, email pribadi, nomor telepon, NIK, alamat, serta isi mentah input/pesan pengguna yang berpotensi memuat PII. Layanan monitoring cukup menerima nama event yang terstruktur, `screen_name`, `app_version`, kode error, dan stack trace yang sudah disensor melalui `TelemetryService.sanitizeLogText()`.
