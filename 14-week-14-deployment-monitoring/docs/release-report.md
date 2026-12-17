# Laporan Rilis Beta & Monitoring — Minggu 14

Referensi: [Codelab #14 | Deployment dan Monitoring](https://jti-polinema.github.io/flutter-codelab/14-minggu-14-deployment-monitoring/index.html)

---

## 1. Identitas Kandidat Rilis

| Atribut | Nilai |
|---|---|
| Aplikasi | **Campus Notification App** (`week_14_deployment_monitoring`) |
| Versi Kandidat | `1.2.0+3` (`pubspec.yaml`, naik dari `1.1.0+2` di Minggu 13) |
| Jalur Pipeline | [`.github/workflows/flutter-ci.yml`](../../.github/workflows/flutter-ci.yml) |
| Track Target | Internal Testing (Google Play Console) / Privat (Firebase App Distribution) |

---

## 2. Hasil Pemeriksaan Kandidat Rilis

| Pemeriksaan | Hasil | Bukti |
|---|---|---|
| `dart format --output=none --set-exit-if-changed lib test integration_test` | **Lulus** (34 file, 0 perubahan) | Output terminal lokal |
| `flutter analyze --fatal-infos` | **Lulus** (`No issues found!`, 4.9s) | Output terminal lokal |
| `flutter test` | **Lulus** (`46/46` test hijau, termasuk 4 test baru di `test/telemetry_monitoring_test.dart`) | Output terminal lokal |
| `flutter test -d flutter-tester integration_test/app_test.dart` | **Lulus** (`1/1` E2E test hijau) | Output terminal lokal |
| Build AAB & Distribusi Play Console / Firebase Dashboard | **Tertahan (Keterbatasan lingkungan)** | Modul sengaja tidak menyertakan folder `android/` (Gradle) maupun akses akun Play Console / Firebase project live; seluruh integrasi `TelemetryService`, `configureCrashReporting()`, dan sanitasi diuji melalui fake client (`_FakeTelemetryClient`) & widget test. |

---

## 3. Konfigurasi Telemetry & Verifikasi Sanitasi

- **Crashlytics Global (`lib/monitoring/telemetry_service.dart` & `lib/main.dart`):**
  - `configureCrashReporting()` memasang `FlutterError.onError` dan `PlatformDispatcher.instance.onError` setelah `Firebase.initializeApp()` dengan fallback aman bila dijalankan tanpa perangkat/Firebase config.
  - Tombol uji non-fatal di `HomePage` (`non_fatal_test_button`) memanggil `TelemetryService.recordNonFatal(...)` dengan `fatal: false`.
- **Analytics Non-Sensitif:**
  - Event `beta_feedback_sent` (`logBetaFeedback`) mencatat `screen_name` dan `app_version` (`1.2.0+3`) saat tombol `beta_feedback_button` ditekan.
  - `TelemetryService.sanitizeParameters()` memblokir key sensitif (`email`, `password`, `token`, `access_token`, `refresh_token`, `api_key`, `phone`, `nik`).
  - `TelemetryService.sanitizeLogText()` menyensor Bearer token, mock token, `AIza...` key, email, nomor HP, dan NIK 16 digit sebelum data dikirim ke Crashlytics maupun dibagikan ke AI.

---

## 4. Penggunaan AI dalam Analisis Log & Verifikasi

### Contoh Log Tersamarkan yang Dianalisis

```text
[NON-FATAL] v1.2.0+3 | screen=home | error=Timeout user [EMAIL_DISENSOR] token [TOKEN_DISENSOR]
```

### Verifikasi Saran AI

- **Konteks yang disamarkan:** seluruh token, email, nomor HP, dan NIK dihapus/disensor lebih dulu oleh `TelemetryService.sanitizeLogText()` sebelum dikirim ke AI atau Crashlytics.
- **Saran AI yang diverifikasi:** AI menyarankan penambahan pengecekan `clearSnackBars()` sebelum `showSnackBar()` pada `HomePage` karena sebelumnya menekan `beta_feedback_button` lalu `non_fatal_test_button` berturut-turut membuat `non_fatal_snackbar` masih mengantre di `ScaffoldMessenger` dan gagal dideteksi langsung oleh widget test.
- **Bukti verifikasi:** setelah penambahan `..clearSnackBars()`, widget test `tombol Beta Feedback & Non-Fatal Test mencatat event ke TelemetryService` dan seluruh 46/46 test lulus penuh.

---

## 5. Temuan, Dampak, Keputusan Rilis & Langkah Berikutnya

| Aspek | Ringkasan |
|---|---|
| **Temuan** | 1) Antrean `SnackBar` sempat menunda kemunculan notifikasi telemetry kedua; sudah diperbaiki. 2) Build AAB dan pengiriman sinyal ke dashboard Firebase live belum dapat diverifikasi karena folder `android/` (Gradle) tidak disertakan dan akses Play Console/Firebase Console tidak tersedia di lingkungan lokal. |
| **Dampak** | Kualitas kode, alur UI, dan sanitasi data telemetry sudah aman (`46/46` unit/widget test + `1/1` E2E test), namun bukti instalasi perangkat fisik dan dashboard Firebase belum tersedia. |
| **Keputusan** | **HOLD perluasan rilis beta publik** sampai tahap verifikasi perangkat fisik dan AAB selesai. |
| **Langkah Berikutnya** | 1) Salin konfigurasi `android/` + `google-services.json` di branch rilis khusus beserta keystore signing di GitHub Secrets. 2) Jalankan `flutter build appbundle --release` dan unggah ke track **Internal testing** / **Firebase App Distribution**. 3) Picu `beta_feedback_sent` & non-fatal error dari perangkat uji fisik, lalu verifikasi kemunculannya di Firebase Console sebelum memperluas tester. |
