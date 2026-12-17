# Week 13 — CI/CD dan Otomatisasi (GitHub Actions)

Panduan: [Codelab #13 | CI/CD dan Otomatisasi](https://jti-polinema.github.io/flutter-codelab/13-minggu-13-ci-cd-automation/index.html)

## Tujuan

Melanjutkan aplikasi **Campus Notification App** dari [`12-week-12-testing-quality-assurance`](../12-week-12-testing-quality-assurance/) dengan menyiapkan pipeline **CI/CD menggunakan GitHub Actions** untuk menjalankan formatting check, analisis statis (`--fatal-infos`), unit/widget/integration test dengan cakupan kode (`--coverage`), versioning semantik, serta konfigurasi build artefak APK/AAB — tetap tanpa menambahkan folder `android/` maupun file Gradle.

---

## Alur Pipeline CI/CD & Konfigurasi Workflow

Pipeline didefinisikan pada tiga lokasi agar konsisten baik di root repository GitHub maupun di folder modul Minggu 13:
- Root repository (dijalankan langsung oleh GitHub Actions): [`.github/workflows/flutter-ci.yml`](../.github/workflows/flutter-ci.yml)
- Salinan modul Minggu 13: [`.github/workflows/flutter-ci.yml`](.github/workflows/flutter-ci.yml) dan [`workflows/flutter-ci.yml`](workflows/flutter-ci.yml)

### 1. Trigger, Permission Minimum, & Concurrency

- **Event:** `push` dan `pull_request` ke branch `main`/`develop` serta `workflow_dispatch` (eksekusi manual dari tab Actions).
- **Permission:** `contents: read` (prinsip *least privilege* — tidak memberi izin tulis bila job hanya membaca kode dan mengunggah artefak).
- **Concurrency:** `group: ${{ github.workflow }}-${{ github.ref }}` dengan `cancel-in-progress: true` untuk menghemat kuota runner saat commit beruntun.

### 2. Job 1 — `verify-and-test` (CI Pemeriksaan & Pengujian)

```text
push / pull_request -> checkout@v4 -> flutter-action@v2 (stable, cache: true)
  -> flutter pub get
  -> dart format --output=none --set-exit-if-changed .
  -> flutter analyze --fatal-infos
  -> flutter test --coverage
  -> flutter test -d flutter-tester integration_test/app_test.dart
  -> upload-artifact@v4 (coverage/lcov.info, retention: 7 hari)
```

### 3. Job 2 — `build-android-release` (CD Build APK & AAB)

Job kedua (`needs: verify-and-test`) mengonfigurasi langkah build rilis sesuai Codelab #13 (`flutter build apk --release`, `flutter build appbundle --release`, dan `actions/upload-artifact@v4` bernama `android-builds` dengan `retention-days: 7`). Job ini diberi guard kondisi `if: hashFiles('android/app/build.gradle*') != ''` sehingga:
- **Pada proyek dengan folder `android/` (Gradle):** otomatis membangun `app-release.apk` & `app-release.aab` dan menyimpannya sebagai artefak Actions.
- **Pada modul ini (tanpa Gradle sesuai aturan tugas):** job otomatis di-*skip* dengan aman tanpa menggagalkan pipeline `verify-and-test`.

---

## Versioning, Secrets, & Risiko Keamanan

### 1. Semantic Versioning (`pubspec.yaml`)

- Versi modul dinaikkan dari `1.0.0+1` (Minggu 12) menjadi **`1.1.0+2`** di [`pubspec.yaml`](pubspec.yaml) (`1.1.0` = penambahan alur CI/CD kompatibel ke belakang, `+2` = build number ke-2).
- Tag rilis yang direkomendasikan setelah seluruh pemeriksaan lulus di GitHub: `v1.1.0`.

### 2. Risiko Keamanan & Mitigasi yang Masih Perlu Ditangani Sebelum Rilis

| Aspek / Risiko | Status Saat Ini | Tindakan yang Diperlukan Sebelum Rilis Produksi |
|---|---|---|
| **API Key & Token Privat** | API key AI disimpan di `flutter_secure_storage`; tidak ada secret di source code maupun workflow YAML. | Gunakan GitHub Actions **Secrets** (`ANDROID_KEYSTORE_BASE64`, `KEY_PROPERTIES`, `FIREBASE_TOKEN`) hanya pada workflow rilis yang dilindungi, bukan pada workflow PR dari fork. |
| **Nilai `--dart-define`** | Tidak menaruh secret di `--dart-define`. | Pastikan `--dart-define` hanya dipakai untuk URL API atau nama environment publik karena nilainya dapat diekstrak dari biner aplikasi. |
| **Android Release Signing** | Belum ada `keystore` / konfigurasi `signingConfigs` rilis karena folder `android/` tidak disertakan. | Siapkan upload keystore terenkripsi di GitHub Secrets sebelum mempublikasikan `.aab` ke Google Play Console. |
| **Firebase Config (`google-services.json`)** | Belum diinjeksikan pada pipeline CI. | Simpan sebagai secret base64 di GitHub Secrets dan decode saat langkah pra-build pada runner CD. |

---

## Cara Menjalankan Pemeriksaan Lokal (Identik dengan CI)

```powershell
$tmp = "D:\244107020186-mobile-course\.flutter_tmp"
New-Item -ItemType Directory -Force $tmp | Out-Null
$env:TEMP = $tmp
$env:TMP = $tmp

cd 13-week-13-ci-cd-automation
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --coverage
flutter test -d flutter-tester integration_test\app_test.dart

cd ..
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
```

---

## Hasil yang Dicapai

### 1. Bukti Pemeriksaan Pipeline Lokal (`screenshots/`)

![Hasil pemeriksaan CI lokal](screenshots/ci_local_pipeline_passed.png)

*(Catatan: setelah commit dan `git push` ke GitHub, tangkapan layar tab **Actions** dan unduhan artefak dari cloud runner dapat ditambahkan ke folder `screenshots/`.)*

### 2. Output Eksekusi CI Lokal (Semua Hijau)

```text
> dart format --output=none --set-exit-if-changed .
Formatted 32 files (0 changed) in 0.59 seconds.

> flutter analyze --fatal-infos
Analyzing 13-week-13-ci-cd-automation...
No issues found! (ran in 7.2s)

> flutter test --coverage
00:37 +42: All tests passed!

> flutter test -d flutter-tester integration_test\app_test.dart
00:05 +1: All tests passed!
```

---

## Refleksi

**1. Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?**
Pipeline CI mendeteksi otomatis file yang belum sesuai `dart format`, info/warning tersembunyi melalui `flutter analyze --fatal-infos` (misalnya `deprecated_member_use` atau parameter tak terpakai), serta regresi logika dan UI melalui 42 unit/widget test + 1 integration test E2E sebelum kode sempat di-merge ke `main`.

**2. Informasi apa yang Anda butuhkan untuk menyelidiki build yang gagal?**
Informasi utama yang dibutuhkan adalah: (a) nama step yang gagal di log GitHub Actions beserta exit code, (b) hash commit dan diff perubahan pada PR terkait, (c) versi Flutter/Dart SDK serta `pubspec.lock` yang dipakai runner, dan (d) stack trace test atau error Gradle/signing (bila gagal di tahap build APK/AAB).

**3. Bagian mana yang masih perlu persetujuan atau pemeriksaan manual sebelum rilis?**
Persetujuan code review manusia untuk logika bisnis dan UX, verifikasi *signing keystore* rilis & izin aplikasi (`AndroidManifest.xml`), pengecekan secret `google-services.json`/API key agar tidak bocor ke artefak atau log, serta uji eksplorasi pada perangkat fisik (khususnya fitur Firebase Messaging/notifikasi latar belakang) sebelum rilis ke pengguna.
