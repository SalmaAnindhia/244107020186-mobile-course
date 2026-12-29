# Week 15 – Secure Mobile Development (Laporan Audit & Status Project)

Laporan ini merangkum hasil pembelajaran materi **Flutter Codelab JTI Polinema – #15 | Secure Mobile Development** (bagian 1–10) serta hasil audit awal project **Campus Notification App** (`week_15_secure_mobile_development`, versi `1.3.0+4`) **sebelum dilakukan perubahan kode**.

> **Acuan utama:** [Flutter Codelab JTI Polinema – Minggu 15: Secure Mobile Development](https://jti-polinema.github.io/flutter-codelab/15-minggu-15-secure-mobile-development/index.html)
>
> **Batas etika & keamanan:** Laporan ini tidak memuat kredensial produksi, token aktif, maupun data pribadi asli. Pengujian dan analisis dilakukan sepenuhnya pada repositori project sendiri.

---

## 1. Tujuan & Ruang Lingkup

### Tujuan
- Memetakan risiko aplikasi Flutter terhadap **OWASP Mobile Top 10 (2024)**.
- Mengevaluasi implementasi penyimpanan aman (`flutter_secure_storage`), manajemen *secrets*/konfigurasi, keamanan komunikasi API dan *certificate pinning*, *hardening* build/rantai pasok, serta privasi dan *data minimization*.
- Mencocokkan kondisi kode, konfigurasi, pengujian, dan dokumentasi saat ini terhadap target materi Codelab bagian 1–10.
- Menyusun daftar temuan awal beserta prioritas perbaikan yang diperlukan.

### Ruang Lingkup Audit
- Seluruh file sumber di `lib/`, file pengujian di `test/` dan `integration_test/`, serta konfigurasi root (`pubspec.yaml`, `analysis_options.yaml`, `.gitignore`).
- Artefak dokumentasi (`README.md`, `docs/`) dan bukti visual (`screenshots/`).
- Pemeriksaan statis (`flutter analyze --fatal-infos --no-pub`), eksekusi test (`flutter test --no-pub`), dan pemindaian pola kata kunci sensitif pada `lib/`.

### Keterbatasan Lingkungan Saat Audit
- Folder platform **`android/`** dan **`ios/`** tidak tersedia di dalam `15-week-15-secure-mobile-development/`, sehingga konfigurasi `AndroidManifest.xml`, `network_security_config.xml`, `FLAG_SECURE`, R8/ProGuard, *signing*, build release ter-*obfuscate*, dan demo `adb shell run-as` belum dapat dikonfigurasi maupun diuji langsung pada folder ini.
- Repository autentikasi dan pengumuman masih berupa implementasi *mock*/in-memory, tanpa backend produksi.

---

## 2. Ringkasan Hasil Pemeriksaan Awal

| Pemeriksaan | Perintah / Cakupan | Hasil |
|---|---|---|
| Struktur project | Root `15-week-15-secure-mobile-development/` | Hanya memiliki `lib/`, `test/`, `integration_test/`, `screenshots/`, `docs/` (kosong), `README.md` (sebelumnya kosong), `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `.gitignore`. **Tidak ada `android/` dan `ios/`.** |
| Analisis statis | `flutter analyze --fatal-infos --no-pub` | **Lulus** (`No issues found!`) |
| Pengujian otomatis | `flutter test --no-pub` | **52 lulus, 1 gagal** — gagal pada `test/security_hardening_test.dart:184` (`buildPinnedDio(const [])` melempar `ArgumentError`). |
| Pemindaian kata sensitif | `api[_-]?key\|secret\|password\|token\|http://` di `lib/` | Tidak ditemukan API key, password, secret hardcoded, maupun URL `http://` di kode produksi. Token *mock* di `auth_repository.dart` masih menyematkan email. |
| Bukti visual | `screenshots/` | Tersedia 3 screenshot (`login_hardened_empty_creds.png`, `login_negative_empty_rejected.png`, `home_hardened_masked_fcm.png`). |

---

## 3. Pencocokan Materi Codelab (Bagian 1–10) vs Implementasi Project

| # | Bagian Codelab | Target / Deliverable Utama | Status | Kondisi Project Saat Ini |
|---|---|---|---|---|
| **1** | **OWASP Mobile Top 10 & threat modeling** | Pemetaan risiko M1–M10, 4 pertanyaan threat model, tabel ≥ 5 aset di `docs/threat-model.md`. | Belum Ada | Folder `docs/` masih kosong; `docs/threat-model.md` belum dibuat. |
| **2** | **Secure storage & manajemen kredensial** | Abstraksi `TokenStore` berbasis `flutter_secure_storage`, tanpa `SharedPreferences` untuk token, siklus hidup token (401 → refresh → revoke & clear), demo `adb shell run-as`. | Sebagian | `TokenStore` & `SecureTokenStore` sudah benar dan sesuai API `flutter_secure_storage: ^11.2.0` (`migrateWithBackup: false`; catatan: opsi `encryptedSharedPreferences` sudah tidak ada di v11.2.0). `AiKeyStore` juga memakai `FlutterSecureStorage`. Gap: belum ada revoke sesi ke backend saat logout, belum ada rotasi refresh token, token *mock* mengandung email, API key Gemini dikirim lewat query string URL, dan belum ada bukti/alternatif demo `run-as`. |
| **3** | **Manajemen secrets & konfigurasi** | Tanpa secret hardcoded, konfigurasi via `--dart-define`, higiene `.gitignore` (env lokal, keystore). | Sebagian | `AppConfig.apiBaseUrl` memakai `String.fromEnvironment` dengan default HTTPS placeholder dan tidak ada API key hardcoded. Gap: `.gitignore` belum mengabaikan `.env*`, `*.jks`, `*.keystore`, `key.properties`, `google-services.json`, `GoogleService-Info.plist`, dan `build/symbols`. |
| **4** | **Keamanan API & certificate pinning** | Wajib HTTPS/TLS, `network_security_config.xml` (`allowBackup="false"`, `usesCleartextTraffic="false"`), `buildPinnedDio` (`withTrustedRoots: false`, `badCertificateCallback = false`), aset CA + backup pin & rencana rotasi, otorisasi server. | Sebagian / Bug Test | `buildPinnedDio` dan penolakan HTTP cleartext di `lib/data/api_client.dart` sudah ada. Gap: tidak ada folder `android/`, tidak ada `assets/certs/`, `buildApiClient` belum dipakai provider/repository mana pun, `pinnedCaBytes` opsional (fallback tanpa pinning bila `null`), retry `401` tanpa guard anti-loop, dan **1 test gagal**. |
| **5** | **Hardening build & rantai pasok** | Build release `--obfuscate --split-debug-info=build/symbols`, tinjau `debuggable`, `allowBackup`, permission, `exported`, R8/ProGuard, audit dependensi (`flutter pub outdated`, `flutter pub deps`). | Belum Ada | Tidak ada `android/` / `ios/` untuk hardening manifest/R8/signing, belum ada bukti build release ter-*obfuscate* atau folder simbol, dan belum ada catatan audit dependensi. |
| **6** | **Privacy, data minimization & kepatuhan** | Klasifikasi data, keselarasan UU No. 27/2022, logging hanya `kDebugMode` & tersanitasi, `FLAG_SECURE`, kontrol clipboard, penyamaran screenshot/log. | Sebagian | `logSecureEvent` (`kDebugMode` + sanitasi) dan `TelemetryService.sanitizeLogText`/`sanitizeParameters` sudah baik. `AiService.sanitizeUserPrompt` menyensor email, nomor HP, dan NIK. Gap: `configureCrashReporting()` masih memakai `debugPrint` langsung tanpa `kDebugMode`/sanitasi, tidak ada `FLAG_SECURE` (tidak ada `android/`), `appVersion` masih `1.2.0+3`, dan belum ada dokumen klasifikasi/retensi data. |
| **7** | **Praktikum: security review & hardening** | Alur 7 langkah, pemeriksaan awal (`analyze`, `test`, `grep`), format temuan `SEC-xxx`, ≥ 3 perbaikan nyata dengan bukti sebelum/sesudah, `docs/threat-model.md`, `docs/security-review.md`, `docs/risk-register.md`. | Belum Selesai | Beberapa perbaikan kode memang sudah terlihat (`LoginPage` kosong, `SecureTokenStore`, `AppConfig`, `buildPinnedDio`, `logSecureEvent`, masking FCM), tetapi seluruh dokumen `docs/` belum ada, bukti sebelum/sesudah belum lengkap, dan 1 test masih gagal. |
| **8** | **AI Challenge: review keamanan dengan verifikasi** | Prompt yang sudah disamarkan, AI Verification Checklist, refactoring 1 temuan prioritas tinggi + test/bukti, dokumentasi prompt/temuan/koreksi/keputusan akhir. | Belum Ada | Belum ada dokumentasi AI Challenge. |
| **9** | **Testing & verifikasi keamanan** | Abstraksi `TokenStore` + `FakeTokenStore`, unit/widget/integration test, uji negatif (401/403, input invalid, refresh gagal, pinning gagal, HTTP ditolak), regresi. | Hampir Lengkap | Tersedia 9 file test + 1 `integration_test/app_test.dart` termasuk `FakeTokenStore` dan uji negatif. Gap: 1 test gagal (`buildPinnedDio(const [])`), belum ada test untuk `403`, validasi allowlist `routeFromMessage`, header `x-goog-api-key`, maupun guard retry `401`. |
| **10** | **Tugas, refleksi & referensi** | `README.md`, `docs/threat-model.md`, `docs/security-review.md`, `docs/risk-register.md`, hardening kode, test, `screenshots/`, Mini Project/Industry Challenge, dan Refleksi. | Belum Selesai | `README.md` ini menjadi langkah awal laporan; 3 dokumen di `docs/`, Mini Project, dan Refleksi belum disusun. |

---

## 4. Bagian yang Sudah Benar

- **Tidak ada kredensial/secret hardcoded** pada `lib/` maupun form login (`LoginPage`).
- **Abstraksi penyimpanan aman:** `TokenStore` (`abstract interface class`) di `lib/data/token_store.dart` diimplementasikan oleh `SecureTokenStore` berbasis `FlutterSecureStorage` dengan `AndroidOptions(migrateWithBackup: false)` yang sesuai dengan `flutter_secure_storage: ^11.2.0` (mematuhi catatan codelab untuk memeriksa API versi paket yang dipakai).
- **Konfigurasi eksplisit:** `lib/core/app_config.dart` memakai `String.fromEnvironment('API_BASE_URL', ...)` dengan default HTTPS.
- **Pinning & penolakan cleartext:** `lib/data/api_client.dart` menerapkan `SecurityContext(withTrustedRoots: false)`, `badCertificateCallback = (_, _, _) => false`, serta menolak request `http://`.
- **Redaksi log & telemetry:** `lib/core/secure_logger.dart` membatasi log hanya saat `kDebugMode` dan selalu menyensor PII/token melalui `TelemetryService.sanitizeLogText`.
- **Masking debug token UI:** `_DebugFcmCard` pada `lib/pages/home_page.dart` hanya aktif di `kDebugMode` dan menyamarkan token FCM dengan `_mask(...)`.
- **Kualitas statis & cakupan test awal:** `flutter analyze --fatal-infos --no-pub` bersih tanpa issue dan 52 dari 53 test lulus.

---

## 5. Daftar Temuan Audit Awal

| ID | Temuan | Lokasi | Dampak | Severity | Status |
|---|---|---|---|---|---|
| **AUD-001** | Test `buildPinnedDio(const [])` gagal karena `ArgumentError` saat byte CA kosong (implementasi *fail-closed*, tetapi ekspektasi test bertentangan). | `test/security_hardening_test.dart:182-186`, `lib/data/api_client.dart:23-29` | Suite pengujian gagal (52/53 lulus). | Tinggi | Terbuka |
| **AUD-002** | API key Gemini dikirim lewat URL query string (`?key=...`), bertentangan dengan Codelab #2.4. Selain itu `AiService` belum memakai `AndroidOptions(migrateWithBackup: false)` eksplisit dan `sanitizeUserPrompt` belum menyensor pola token/API key. | `lib/ai/ai_service.dart:16-17, 75-82, 132-135` | Risiko kebocoran API key pada log jaringan/proxy/cache serta kebocoran token yang ditempel pengguna ke prompt AI. | Tinggi | Terbuka |
| **AUD-003** | Interceptor `401` di `buildApiClient` belum memiliki guard anti-loop dan belum mendukung rotasi refresh token; pengecualian cache GET memakai *denylist* (`/auth`, `/me`) alih-alih *allowlist*; `buildApiClient` belum terintegrasi ke provider/repository aplikasi. | `lib/data/api_client.dart:50-156` | Potensi *infinite retry* saat `401` persisten, risiko data sensitif lain ikut ter-cache, dan pinning belum aktif di alur utama. | Sedang | Terbuka |
| **AUD-004** | Token *mock* menyematkan email (`mock-access-for-$email`, `mock-refresh-for-$email`), dan `AuthNotifier.logout()` belum memanggil revoke sesi backend / `PushService.unsubscribeTopic()` / penghapusan token FCM. | `lib/data/auth_repository.dart:16-19`, `lib/providers/auth_provider.dart:35-41` | Token membawa PII dan logout hanya menghapus token lokal. | Sedang | Terbuka |
| **AUD-005** | `routeFromMessage` tidak memvalidasi rute terhadap *allowlist* (`Routes.home`, `Routes.announcement`, `Routes.aiChat`), dan `PushService` tidak memanggil `routeFromMessage(message.data)`. | `lib/messaging/route_from_message.dart:5-9`, `lib/messaging/push_service.dart:72-99` | Payload notifikasi dapat mengarahkan router ke rute sembarang/tidak valid. | Sedang | Terbuka |
| **AUD-006** | `configureCrashReporting()` masih memakai `debugPrint(...)` langsung tanpa `kDebugMode`/sanitasi; handler Crashlytics global belum menyensor error; `_blockedKeys` hanya exact-match; error mentah ditampilkan langsung di UI tanpa `friendlyMessage(...)`. | `lib/monitoring/telemetry_service.dart:61-70, 132-152`, `lib/pages/login_page.dart:40-42`, `lib/pages/home_page.dart:216, 427`, `lib/features/announcements/presentation/pages/announcement_page.dart:34`, `lib/features/ai_chat/presentation/providers/ai_chat_providers.dart:158` | Potensi kebocoran detail internal/PII melalui log debug, laporan crash, atau pesan UI. | Sedang | Terbuka |
| **AUD-007** | Higiene `.gitignore` belum lengkap (belum mengabaikan `.env*`, `*.jks`, `*.keystore`, `key.properties`, `google-services.json`, `GoogleService-Info.plist`, `build/symbols`). | `.gitignore` | Risiko file rahasia atau simbol debug ikut ter-commit. | Sedang | Terbuka |
| **AUD-008** | Folder platform `android/` dan `ios/` tidak tersedia (`network_security_config.xml`, `allowBackup="false"`, `usesCleartextTraffic="false"`, `FLAG_SECURE`, R8/ProGuard, build obfuscation, demo `adb shell run-as`). | Root project | Kontrol keamanan level platform & bukti build release belum dapat diverifikasi langsung di folder ini. | Tinggi (Kelengkapan) | Terbuka |
| **AUD-009** | Versi aplikasi tidak sinkron: `pubspec.yaml` memakai `1.3.0+4`, sedangkan `TelemetryService.appVersion` dan teks snackbar/simulasi `HomePage` masih `1.2.0+3`. | `pubspec.yaml:4`, `lib/monitoring/telemetry_service.dart:50`, `lib/pages/home_page.dart:72-91` | Telemetri mencatat versi yang tidak sesuai dengan rilis. | Rendah | Terbuka |
| **AUD-010** | `AppConfig.isHttpsUrl` belum memeriksa `uri.host.isNotEmpty`, dan judul AppBar pada `HomePage` terpotong (`Campus Notificat...`) di layar sempit karena 4 ikon aksi. | `lib/core/app_config.dart:10`, `lib/pages/home_page.dart:101-130` | Validasi URL kurang ketat; isu UX minor di layar sempit. | Rendah | Terbuka |
| **AUD-011** | Deliverable dokumentasi wajib belum dibuat: `docs/threat-model.md`, `docs/security-review.md`, `docs/risk-register.md`, dokumentasi AI Challenge, Mini Project/Industry Challenge, dan Refleksi. | `docs/` (kosong) | Belum memenuhi rubrik analisis risiko, temuan, dokumentasi, dan refleksi. | Tinggi (Kelengkapan) | Terbuka |

---

## 6. Bukti Screenshot Saat Ini

| Login (Form Kosong / Tanpa Kredensial Hardcoded) | Login (Uji Negatif Submit Kosong) | Home (Debug FCM Termasking) |
|---|---|---|
| ![Login tanpa kredensial hardcoded](screenshots/login_hardened_empty_creds.png) | ![Validasi negatif form login kosong](screenshots/login_negative_empty_rejected.png) | ![Home dengan token FCM disamarkan](screenshots/home_hardened_masked_fcm.png) |

---

## 7. Rencana Perbaikan & Langkah Berikutnya

1. **Perbaiki bug test & temuan kode prioritas tinggi:**
   - Sesuaikan test `buildPinnedDio` di `test/security_hardening_test.dart` (uji `const []` → `throwsArgumentError`, uji PEM valid → `IOHttpClientAdapter`).
   - Pindahkan API key Gemini dari query string `?key=` ke header `x-goog-api-key` di `lib/ai/ai_service.dart`, tambahkan sanitasi token di `sanitizeUserPrompt`, dan samakan `AndroidOptions(migrateWithBackup: false)`.
   - Tambahkan guard anti-loop `401`, rotasi refresh token, serta *allowlist* cache GET di `lib/data/api_client.dart`.
   - Perketat `AppConfig.isHttpsUrl` (`uri.host.isNotEmpty`), hilangkan email dari token *mock* di `auth_repository.dart`, dan sinkronkan versi aplikasi ke `1.3.0+4`.
   - Terapkan *allowlist* rute di `route_from_message.dart` dan panggil dari `push_service.dart`.
   - Ganti `debugPrint` di `configureCrashReporting()` dengan `logSecureEvent`, perbaiki penanganan error UI dengan `friendlyMessage(...)` / sanitasi, dan lengkapi `.gitignore`.
   - Tambahkan uji negatif tambahan (`403`, rute deep link invalid, header `x-goog-api-key`, guard retry `401`).
2. **Lengkapi konfigurasi & dokumentasi wajib:**
   - Putuskan apakah akan menyertakan konfigurasi `android/` (manifest, `network_security_config.xml`, `FLAG_SECURE`) atau mendokumentasikannya sebagai keterbatasan ruang lingkup.
   - Buat `docs/threat-model.md`, `docs/security-review.md` (termasuk AI Challenge & verification checklist), `docs/risk-register.md`, Mini Project/Industry Challenge, serta Refleksi.
3. **Verifikasi ulang setelah perbaikan:**
   - Jalankan `flutter analyze --fatal-infos`, `flutter test`, `flutter pub deps --style=compact`, dan `flutter pub outdated`.
   - Perbarui `screenshots/` dengan bukti sebelum/sesudah yang telah disamarkan.

---

> **Catatan:** Pada tahap ini **belum ada perubahan pada kode sumber maupun test**. Hanya file `README.md` ini yang diperbarui untuk menyimpan laporan audit awal.
