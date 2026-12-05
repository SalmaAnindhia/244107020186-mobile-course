# Week 8 — Mid Project Review & Code Review

Panduan: [Codelab #08 | Mid Project Review & Code Review](https://jti-polinema.github.io/flutter-codelab/08-minggu-8-mid-project-review-code-review/index.html)

## Status Paruh Semester

Project yang direview adalah **Campus Notify** pada folder [`07-week-7-clean-architecture`](../07-week-7-clean-architecture/) (lanjutan project autentikasi, FCM, dan feature-first Clean Architecture dari Minggu 6–7).

Ringkasan kesiapan tengah semester:

| Aspek | Kondisi Sebelum Review | Kondisi Setelah Tindak Lanjut |
|---|---|---|
| Arsitektur & sterilitas layer | `HomePage` (`presentation`) masih memanggil `PushService` langsung | Bersih — `rg` pada `presentation`, `domain`, dan `core` menghasilkan **0 pelanggaran** |
| Kebenaran alur login & deep link | `LoginPage` memakai `try/catch` mati di atas `AsyncValue.guard`; `PushService` mengabaikan `routeFromMessage` | Diperbaiki — error login dibaca dari `authState.hasError`, `logout` memakai `AsyncValue.guard`, dan `PushService` memakai `routeFromMessage` |
| Formatter (`dart format`) | 9 dari 23 file tidak sesuai standar | **0 perubahan** (`Formatted 27 files (0 changed)`) |
| Static analysis (`flutter analyze`) | 4 info `deprecated_member_use` pada `material.dart` (Flutter 3.50.1) | **No issues found!** |
| Automated test (`flutter test`) | 4 unit test use case | **12 unit test lulus** (tambah test `AuthNotifier`, `routeFromMessage`, dan `maskToken`) |
| Otomatisasi CI | Belum ada | Tersedia di [`.github/workflows/ci.yml`](../.github/workflows/ci.yml) |
| Git Flow & PR GitHub | Baru ada branch `main` dengan commit langsung | Siap untuk dibuat branch `develop` + `fix/mid-review-campus-notify` dan PR ke `develop` |

---

## Fitur Utama

1. **Autentikasi Token & Guard Rute:** login mock dengan penyimpanan `access` & `refresh` token di `flutter_secure_storage`, serta redirect otomatis oleh `GoRouter` + `AuthNotifier`.
2. **Error Handling Login Reaktif:** kegagalan autentikasi dari layer domain/data ditampilkan melalui `AsyncError` pada `LoginPage`.
3. **Push Messaging & Deep Linking (FCM):** notifikasi lokal foreground, background, dan terminated dengan normalisasi rute melalui `routeFromMessage` ke `/pengumuman/:id`.
4. **Detail Pengumuman:** pemuatan pengumuman berbasis `FutureProvider.family` dan `AnnouncementRepository`.
5. **Feature-First Clean Architecture:** pemisahan fitur `auth`, `announcements`, dan `home` dengan layer `domain`, `data`, `presentation`, serta infrastruktur lintas fitur `messaging/`.

---

## Stack Teknologi

| Kebutuhan | Paket / Alat |
|---|---|
| Framework & Bahasa | Flutter 3.50.1 / Dart 3.14.0 |
| State management & DI | `flutter_riverpod` (`^3.4.3`) |
| Navigasi & deep link | `go_router` (`^18.0.2`) |
| HTTP & Penyimpanan aman | `dio` (`^5.11.1`), `flutter_secure_storage` (`^11.2.0`) |
| Push messaging | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` |
| Kualitas kode & CI | `flutter_lints`, `dart format`, `flutter analyze`, `flutter test`, GitHub Actions |

---

## Cara Menjalankan

1. Masuk ke folder project yang direview (`07-week-7-clean-architecture`) dan pastikan `google-services.json` tersedia di `android/app/` bila menjalankan FCM di perangkat Android:

```powershell
cd 07-week-7-clean-architecture
flutter pub get
```

2. Jalankan tiga pemeriksaan mesin (harus hijau sebelum PR):

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

3. Jalankan aplikasi di perangkat atau emulator:

```powershell
flutter run -d <id-perangkat>
```

4. Login dengan email yang mengandung `@` dan kata sandi minimal 6 karakter, lalu uji tombol **Buka Pengumuman #3** dan tombol **Logout**.

---

## Peta Issue & Pull Request (Git Flow)

Berdasarkan hasil audit Git di [`docs/review-checklist.md`](docs/review-checklist.md), sebelumnya seluruh pekerjaan minggu 1–7 di-commit langsung ke `main`. Rencana alur Git Flow untuk tindak lanjut review ini:

| Item | Branch / Target | Tujuan | Status |
|---|---|---|---|
| Branch integrasi | `develop` (dari `main`) | Target default seluruh PR mingguan | Siap dibuat & di-push |
| Issue Review | `#<nomor-issue>` | Mencatat temuan kebenaran, isolasi `PushService`, formatter, dan cakupan test | Template tersedia di [`docs/peer-review-notes.md`](docs/peer-review-notes.md) |
| PR Perbaikan Kecil | `fix/mid-review-campus-notify` -> `develop` | Memperbaiki bug `LoginPage`/`AuthNotifier`, `PushService`, dekoupel `HomePage`, tambah 8 test, dan tambah CI (< 300 baris perubahan kode) | Kode & dokumentasi siap; buka PR & lakukan peer review di GitHub |

---

## Hasil yang Dicapai

### 1. Hygiene Branch, Commit & Checklist Tengah Semester

Audit riwayat Git, simulasi penulisan ulang 3 pesan commit lama ke format Conventional Commits, serta hasil tiga pemeriksaan sterilitas layer terdokumentasi lengkap di [`docs/review-checklist.md`](docs/review-checklist.md).

### 2. Perbaikan Hasil Code Review

Catatan PR dan seluruh temuan review dengan pola **observasi -> dampak -> usulan konkret** terdokumentasi di [`docs/peer-review-notes.md`](docs/peer-review-notes.md):

- **Kebenaran:**
  - Menghapus `try/catch` mati di `LoginPage._handleLogin` dan menampilkan error langsung dari `authState.hasError`.
  - Memperbarui `AuthNotifier.logout()` menggunakan `AsyncLoading` + `AsyncValue.guard`.
  - Mengarahkan `PushService.listenForeground` dan `PushService.handleTerminated` melalui `routeFromMessage(message.data)`.
- **Arsitektur:**
  - Memisahkan `HomePage` dari import langsung `PushService` melalui `fcmTokenInitializerProvider` (`lib/messaging/push_providers.dart`) dan memindahkan fungsi `_mask` menjadi `maskToken` (`lib/core/token_mask.dart`).
- **Testing:**
  - Menambah [`test/auth_notifier_test.dart`](../07-week-7-clean-architecture/test/auth_notifier_test.dart) (3 kasus) dan [`test/route_from_message_test.dart`](../07-week-7-clean-architecture/test/route_from_message_test.dart) (5 kasus).

### 3. Bukti Mesin Hijau (`flutter analyze`, `dart format`, `flutter test`, dan Sterilitas Layer)

Output terminal sesudah seluruh perbaikan diterapkan pada `07-week-7-clean-architecture/`:

```text
> dart format --output=none --set-exit-if-changed lib test
Formatted 27 files (0 changed) in 0.27 seconds.

> flutter analyze
Analyzing 07-week-7-clean-architecture...
No issues found! (ran in 9.6s)

> flutter test
00:02 +12: All tests passed!
```

Pemeriksaan sterilitas layer (`rg`):

```powershell
rg "Dio\(|openDatabase|getDatabasesPath|FlutterSecureStorage|SharedPreferences\.getInstance|jsonDecode" lib -g "**/presentation/**"
# 0 hasil

rg "import 'package:(flutter|dio|sqflite|firebase)" lib -g "**/domain/**" -g "lib/core/**"
# 0 hasil

rg "PushService" lib -g "**/presentation/**"
# 0 hasil
```

Workflow otomatis untuk menolak PR kotor tersedia di [`.github/workflows/ci.yml`](../.github/workflows/ci.yml).

### 4. AI Challenge (`docs/ai-review-vs-keputusan.md`)

Prompt review AI, 5 temuan awal AI, verifikasi dengan bukti `rg`/test, dan tabel usulan AI vs keputusan final (3 diterima dengan bukti, 2 ditolak/disederhanakan karena melanggar *dependency rule* dan risiko kompatibilitas SDK) terdokumentasi di [`docs/ai-review-vs-keputusan.md`](docs/ai-review-vs-keputusan.md).

### 5. Screenshots

Folder [`screenshots/`](screenshots/) disiapkan untuk menyimpan tangkapan layar bukti eksekusi di GitHub dan terminal:
- Tangkap layar status PR (`Request changes` -> `Approve` -> `Merged`) di GitHub setelah review dengan pasangan.
- Tangkap layar hasil GitHub Actions CI hijau pada `.github/workflows/ci.yml`.
- Tangkap layar terminal `flutter analyze` & `flutter test` (`+12: All tests passed!`).

---

## Refleksi

**1. Apa beda LGTM buta dengan approve yang bertanggung jawab? Apa risikonya bagi tim?**
LGTM buta menyetujui PR hanya dengan membaca sekilas tanpa menjalankan kode, memeriksa edge case, atau mengecek batas arsitektur. Sebaliknya, approve yang bertanggung jawab berarti reviewer sudah men-checkout branch (atau memeriksa diff dengan teliti), memastikan `flutter analyze` dan `flutter test` hijau, memverifikasi skenario gagal, serta memastikan perubahan tidak merusak arsitektur. Risiko LGTM buta bagi tim adalah bug (seperti *dead catch* pada login atau deep link tanpa slash) ikut masuk ke `develop`, utang teknis menumpuk, dan kepercayaan tim terhadap proses review hilang.

**2. Kapan komentar wajib berstatus *request changes*, dan kapan cukup saran?**
Komentar wajib berstatus *request changes* bila menyangkut kebenaran logika (*bug*, *null safety*, *error path* tertelan), pelanggaran batas arsitektur (misalnya `presentation` memanggil `PushService` langsung atau `domain` mengimpor Firebase/Dio), atau ketiadaan test pada perilaku baru/perbaikan bug. Komentar cukup berupa saran (*suggestion*) untuk peningkatan keterbacaan kecil, penamaan variabel, atau opsi refactor yang tidak menghambat kebenaran dan tidak melanggar kontrak arsitektur.

**3. Bagian mana dari review AI yang Anda tolak atau sederhanakan, dan mengapa?**
Saya menolak saran AI untuk membuat interface `PushRepository` di `domain/repositories/` yang mengekspos `Stream<RemoteMessage>` dari `firebase_messaging`, karena hal itu melanggar *dependency rule* Clean Architecture (`domain` harus murni Dart). Saya juga menolak saran mengganti seluruh import `flutter/material.dart` ke `package:material_ui/material_ui.dart` serta menambah `fpdart`, karena `material_ui` belum menjadi direct dependency dan tidak kompatibel dengan Flutter SDK `< 3.47` di CI, sedangkan `fpdart` menambah kompleksitas yang tidak diperlukan pada tahap mid-review.

**4. Satu hal konkret yang Anda perbaiki setelah review sejawat — apa dampaknya?**
Perbaikan yang paling berdampak adalah memutus ketergantungan langsung `HomePage` dari `PushService` menggunakan `fcmTokenInitializerProvider`, serta memperbaiki *error path* login di `LoginPage`/`AuthNotifier` dengan `test/auth_notifier_test.dart`. Dampaknya, seluruh pemeriksaan sterilitas layer `presentation` dan `domain` kini benar-benar **0 pelanggaran**, perilaku error autentikasi terverifikasi otomatis oleh unit test, dan komponen UI dapat diuji tanpa ketergantungan Firebase sungguhan.

