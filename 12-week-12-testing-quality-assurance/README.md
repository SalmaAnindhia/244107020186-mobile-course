# Week 12 — Pengujian dan Jaminan Kualitas (Testing & Quality Assurance)

Panduan: [Codelab #12 | Pengujian dan Jaminan Kualitas](https://jti-polinema.github.io/flutter-codelab/12-minggu-12-testing-quality-assurance/index.html)

## Tujuan & Pencocokan Tugas Sebelumnya (Minggu 11)

Sebelum menyusun test suite Minggu 12, hasil [`11-week-11-performance-optimization`](../11-week-11-performance-optimization/) telah dicocokkan dengan panduan Codelab #11:
- Minimal 3 teknik optimasi performa terpenuhi (5 diterapkan: isolasi rebuild `select()` + ekstraksi widget + `RepaintBoundary`, `ListView.builder` + `scrollCacheExtent` + pagination, repository *Stale-While-Revalidate* cache, optimasi `Dio`, serta pembatasan memori cache).
- `docs/performance-findings.md`, `docs/performance-report.md`, `screenshots/`, `flutter analyze` (`No issues found!`), dan `flutter test` (`28/28` lulus) sudah lengkap tanpa menambahkan Gradle.

Pada **Minggu 12**, codebase tersebut dilanjutkan ke [`12-week-12-testing-quality-assurance`](.) untuk memperkuat **strategi pengujian berlapis (unit, async/fake repository, widget, dan integrasi)**, memperbaiki **bug regresi** yang terungkap saat pengujian, serta mengevaluasi **cakupan kode (`coverage/lcov.info`)** — tetap tanpa menambahkan folder `android/` maupun file Gradle.

---

## Temuan Regresi & Perbaikan Kualitas Kode

Pengujian menyeluruh mengungkap 3 celah kualitas pada kode warisan dari minggu sebelumnya:

| # | Temuan | Lokasi | Perbaikan & Uji Regresi |
|---|---|---|---|
| 1 | **Bug error login tertelan (*dead `try/catch`*)** | [`lib/pages/login_page.dart`](lib/pages/login_page.dart), [`lib/providers/auth_provider.dart`](lib/providers/auth_provider.dart) | `AuthNotifier.login` memakai `AsyncValue.guard` sehingga exception tidak pernah dilempar keluar; blok `catch` di `LoginPage._handleLogin` menjadi *dead code* dan error login tidak muncul di UI. Diperbaiki dengan membaca `authState.hasError` di `build()` (`login_error_banner`) dan memperbarui `logout()` memakai `AsyncValue.guard`, lalu dikunci dengan test regresi di [`test/login_and_announcement_widget_test.dart`](test/login_and_announcement_widget_test.dart). |
| 2 | **Validasi email/password menyatu di UI** | [`lib/core/auth_validators.dart`](lib/core/auth_validators.dart) | Diekstrak ke fungsi murni Dart (`isValidCampusEmail`, `isValidPassword`, `validateCampusEmail`, `validatePassword`) agar dapat diuji unit secara terpisah untuk kasus tepi (kosong, spasi, tanpa `@`/domain, batas 5 vs 6 karakter). |
| 3 | **Flaky test batas waktu `ttl: Duration.zero`** | [`lib/features/announcements/data/repositories/announcement_repository_impl.dart`](lib/features/announcements/data/repositories/announcement_repository_impl.dart) | `InMemoryAnnouncementCache` sebelumnya memakai `difference > ttl` dan `<= ttl`. Saat `ttl == Duration.zero` dan eksekusi terjadi dalam sub-milidetik yang sama, `0 <= 0` bernilai `true` (*fresh*) sehingga test *stale-while-revalidate* gagal sesekali. Diperbaiki menjadi `>= ttl` (stale) dan `< ttl` (fresh) agar deterministik. |

---

## Skenario & Piramida Pengujian yang Diterapkan

| Lapisan | File Test | Jumlah Test | Fokus Skenario (Sukses, Tepi, & Kegagalan) |
|---|---|---|---|
| **Unit Test & Kasus Tepi (AAA)** | [`test/auth_validators_test.dart`](test/auth_validators_test.dart) | 4 | Validasi email kampus (spasi tepi, kosong, spasi saja, tanpa `@`/domain, spasi di tengah) dan batas panjang password (`5` ditolak vs `6` diterima). |
| **Async & Fake Repository** | [`test/auth_and_async_dependencies_test.dart`](test/auth_and_async_dependencies_test.dart) | 5 | `AuthNotifier` dengan `FakeTokenStore` + `FakeAuthRepository` (login sukses, login gagal simpan `AsyncError`, logout bersih); `PaginatedAnnouncementsNotifier` dengan `FakeAnnouncementRepository` (data sukses & error **tidak** berubah diam-diam menjadi list kosong). |
| **Widget Test (UI & Interaksi)** | [`test/login_and_announcement_widget_test.dart`](test/login_and_announcement_widget_test.dart) | 5 | `LoginPage` (validasi form input salah, regresi `login_error_banner`, login sukses) & `AnnouncementPage` (loading `Completer`, detail pengumuman sukses, pesan error saat repository gagal). |
| **Widget & Unit Test Fitur Lanjutan** | [`test/ai_chat_test.dart`](test/ai_chat_test.dart), [`test/search_filter_test.dart`](test/search_filter_test.dart), [`test/performance_optimization_test.dart`](test/performance_optimization_test.dart), [`test/route_from_message_test.dart`](test/route_from_message_test.dart), [`test/auth_push_test.dart`](test/auth_push_test.dart) | 28 | Sensor PII & fallback AI offline, pencarian + empty state + reset, pagination lazy loading + SWR cache + Dio cache GET + `select()`, sanitasi deep link FCM, dan `friendlyMessage`. |
| **Integration Test (End-to-End)** | [`integration_test/app_test.dart`](integration_test/app_test.dart) | 1 | Alur penuh via `createAppRouter` + `CampusNotifyApp`: redirect belum login -> login -> cari `tidak-ada` (empty state) -> reset -> buka detail pengumuman `#1` -> kembali -> buka Asisten Kampus AI -> pilih **Mode Offline** -> kembali -> logout ke `LoginPage`. |

---

## Cara Menjalankan

> **Catatan lingkungan Windows (drive `C:` penuh):** arahkan `TEMP` dan `TMP` ke folder sementara di drive `D:` sebelum menjalankan perintah Flutter.

```powershell
$tmp = "D:\244107020186-mobile-course\.flutter_tmp"
New-Item -ItemType Directory -Force $tmp | Out-Null
$env:TEMP = $tmp
$env:TMP = $tmp

cd 12-week-12-testing-quality-assurance
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test --coverage
flutter test -d flutter-tester integration_test\app_test.dart

cd ..
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
```

### Catatan Eksekusi `integration_test` di Perangkat Fisik / Emulator

Saat dijalankan tanpa target device (`flutter test integration_test\app_test.dart`), Flutter melaporkan:
`No supported devices connected` (proyek ini sengaja tidak menyertakan folder `android/`/Gradle ataupun runner `windows/`/`web/` sesuai ketentuan tugas). Sebagai alternatif terverifikasi, seluruh skenario end-to-end dijalankan memakai driver `flutter-tester` (`flutter test -d flutter-tester integration_test\app_test.dart`) dan lulus penuh. Untuk perangkat Android fisik/emulator pada proyek yang memiliki runner platform, gunakan:

```powershell
flutter test integration_test/app_test.dart -d <device_id>
```

---

## Hasil yang Dicapai

### 1. Bukti Screenshot Skenario Pengujian (`screenshots/`)

| Banner Error Auth (`LoginPage` Regresi) | Validasi Input Form Tidak Valid | Detail Pengumuman (`AnnouncementPage`) | Empty State Pencarian & Reset (`HomePage`) |
|---|---|---|---|
| ![Banner error login](screenshots/login_error_banner.png) | ![Validasi form login](screenshots/login_form_validation.png) | ![Detail pengumuman](screenshots/announcement_detail.png) | ![Empty state pencarian](screenshots/home_search_empty.png) |

### 2. Hasil `dart format`, `flutter analyze`, `flutter test`, dan `integration_test`

```text
> dart format --output=none --set-exit-if-changed lib test integration_test
Formatted 32 files (0 changed) in 0.26 seconds.

> flutter analyze
Analyzing 12-week-12-testing-quality-assurance...
No issues found! (ran in 4.3s)

> flutter test -r expanded --coverage
00:26 +42: All tests passed!

> flutter test -d flutter-tester integration_test\app_test.dart
00:05 +1: All tests passed!
```

### 3. Ringkasan Cakupan Kode (`coverage/lcov.info`)

Laporan cakupan dihasilkan oleh `flutter test --coverage` ke [`coverage/lcov.info`](coverage/lcov.info): **710 / 883 baris (80.4%)**.

| Berkas Sumber | Baris Terjangkau | Persentase |
|---|---|---|
| `lib/core/auth_validators.dart` | 12 / 12 | **100.0%** |
| `lib/features/announcements/domain/entities/announcement.dart` | 1 / 1 | **100.0%** |
| `lib/features/announcements/domain/usecases/get_announcement_use_case.dart` | 2 / 2 | **100.0%** |
| `lib/features/announcements/domain/usecases/search_announcements_use_case.dart` | 9 / 9 | **100.0%** |
| `lib/messaging/route_from_message.dart` | 4 / 4 | **100.0%** |
| `lib/pages/login_page.dart` | 61 / 64 | **95.3%** |
| `lib/pages/home_page.dart` | 149 / 157 | **94.9%** |
| `lib/providers/auth_provider.dart` | 18 / 19 | **94.7%** |
| `lib/features/announcements/presentation/providers/announcement_providers.dart` | 53 / 56 | **94.6%** |
| `lib/features/announcements/presentation/pages/announcement_page.dart` | 35 / 39 | **89.7%** |
| `lib/features/announcements/data/repositories/announcement_repository_impl.dart` | 47 / 56 | **83.9%** |
| `lib/features/chat_screen.dart` | 145 / 174 | **83.3%** |
| `lib/features/ai_chat/presentation/providers/ai_chat_providers.dart` | 65 / 80 | **81.2%** |
| `lib/ai/ai_service.dart` | 74 / 94 | **78.7%** |
| `lib/data/api_errors.dart` | 10 / 14 | **71.4%** |
| `lib/data/api_client.dart` | 22 / 43 | **51.2%** |
| `lib/messaging/push_providers.dart` | 1 / 3 | **33.3%** |
| `lib/data/token_store.dart` | 1 / 7 | **14.3%** |
| `lib/data/auth_repository.dart` | 1 / 12 | **8.3%** |
| `lib/messaging/push_service.dart` | 0 / 35 | **0.0%** |
| `lib/routes.dart` | 0 / 2 | **0.0%** |

### 4. Temuan yang Belum Terselesaikan (Keterbatasan Saat Ini)

1. **`lib/messaging/push_service.dart` (0.0% coverage):** bergantung langsung pada plugin `FirebaseMessaging` dan `FlutterLocalNotificationsPlugin` sehingga belum dibungkus dengan wrapper/adapter untuk unit test murni tanpa channel native.
2. **Eksekusi `integration_test` pada perangkat Android nyata:** proyek belum dijalankan di perangkat/emulator Android karena folder `android/` (Gradle) sengaja tidak disertakan pada modul ini; eksekusi terverifikasi menggunakan `flutter-tester`.
3. **Alur refresh token 401 penuh di `lib/data/api_client.dart` (51.2% coverage):** cache GET dan konfigurasi timeout/gzip sudah diuji, sedangkan cabang retry 401 -> refresh -> retry request belum diuji lewat `HttpClientAdapter` mock.

---

## Refleksi

**1. Bug apa yang paling mungkin terlewat tanpa pengujian yang Anda tulis?**
Dua bug nyata yang terlewat bila hanya mengandalkan uji manual skenario sukses: (a) blok `try/catch` mati di `LoginPage._handleLogin` karena `AuthNotifier.login` memakai `AsyncValue.guard` yang menyimpan error di state tanpa melempar exception — sehingga kegagalan server saat login tidak pernah tampil ke pengguna, dan (b) kondisi batas `ttl == Duration.zero` (`difference <= ttl`) pada `InMemoryAnnouncementCache` yang membuat cache kadang tetap dianggap *fresh* ketika dieksekusi dalam milidetik yang sama.

**2. Bagian mana yang perlu fake, dan bagaimana fake itu membuat pengujian lebih konsisten?**
`TokenStore` (`flutter_secure_storage`), `AuthRepository`, `AnnouncementRepository`, `AiKeyStore`, `http.Client`, dan `FcmTokenInitializer` perlu diganti dengan fake (`FakeTokenStore`, `FakeAuthRepository`, `FakeAnnouncementRepository`, `_MemKeyStore`, `MockClient`). Dengan fake, pengujian tidak bergantung pada internet, Keychain/Keystore perangkat, atau Firebase Console, berjalan deterministik dalam hitungan detik, serta mudah mensimulasikan kondisi error (`Exception('Koneksi gagal')`, HTTP `503`) untuk memverifikasi penanganan gagal.

**3. Apa perbedaan nilai yang diberikan pengujian widget dan pengujian integrasi pada fitur Anda?**
**Pengujian widget** memverifikasi satu halaman/komponen secara terisolasi dan cepat (misalnya apakah `LoginPage` menampilkan `login_error_banner`, apakah `AnnouncementPage` menampilkan spinner loading lalu detail/error, dan apakah `HomePage` memunculkan empty state saat query tak cocok). **Pengujian integrasi** (`integration_test/app_test.dart`) memverifikasi integrasi lintas komponen — `GoRouter` redirect guard, `AuthNotifier`, pencarian di `HomePage`, navigasi ke `AnnouncementPage`, interaksi fallback offline di `ChatScreen`, hingga logout kembali ke `LoginPage` — dalam satu alur pengguna utuh dari awal hingga akhir.
