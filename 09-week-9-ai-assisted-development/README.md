# Week 9 — AI-Assisted Development / Vibe Coding

Panduan: [Codelab #09 | AI-Assisted Development / Vibe Coding](https://jti-polinema.github.io/flutter-codelab/09-minggu-9-ai-assisted-development-vibe-coding/index.html)

## Tujuan

Melanjutkan aplikasi **Campus Notification App** dari [`06-week-6-authentication-security-fcm`](../06-week-6-authentication-security-fcm/) dengan menambahkan fitur kecil **Pencarian Pengumuman + Empty State** melalui workflow *AI-assisted development* (`Prompt -> Generate -> Verify -> Test -> Refactor -> Explain`), tanpa menambahkan folder Android/Gradle.

---

## Fitur Utama

1. **Basis Minggu 6 Tetap Utuh:** login mock + validasi form, guard rute `GoRouter` + `AuthNotifier`, penyimpanan token di `flutter_secure_storage`, Dio interceptor refresh token, dan deep link FCM via `routeFromMessage`.
2. **Pencarian Pengumuman Real-Time:** `TextField` pencarian di `HomePage` yang memfilter pengumuman berdasarkan judul maupun kategori secara *case-insensitive* dan mengabaikan spasi di tepi (`trim`).
3. **Empty State & Reset Pencarian:** tampilan khusus saat query tidak cocok dengan tombol **Reset Pencarian** dan tombol hapus (`X`) pada kolom pencarian.
4. **Pemisahan Layer Clean Architecture:** logika pencarian diisolasi pada `SearchAnnouncementsUseCase` (`domain`), sumber data pengumuman pada `AnnouncementRepository` / `AnnouncementRepositoryImpl` (`domain` + `data`), dan state pencarian pada `SearchQueryNotifier` + `filteredAnnouncementsProvider` (`presentation`).

---

## Prompt Inti (Formula 5 Slot)

```text
Peran   : Senior Flutter developer.
Konteks : Project campus_notify (Minggu 6) memakai flutter_riverpod 3.x, go_router,
          dan data pengumuman statis yang sebelumnya ada di AnnouncementPage.
          Target arsitektur fitur baru: presentation -> domain <- data.
Tugas   : Tambahkan fitur pencarian judul/kategori pengumuman + empty state
          di HomePage tanpa mengubah alur login, guard rute, atau token FCM.
Batas   : Jangan sentuh token/secret, jangan tambah package baru atau folder Gradle,
          jangan taruh data/logika filter di widget, maksimal 80 baris per fungsi.
Output  : Kode entity, repository, use case, provider, UI + empty state,
          serta minimal 3 test case dan langkah uji manual.
```

Dokumentasi lengkap prompt, output awal AI, bukti halusinasi/bug, debugging dengan test merah, serta tabel terima/tolak AI ada di [`docs/ai-log.md`](docs/ai-log.md).

---

## Stack Teknologi

| Kebutuhan | Paket / Alat |
|---|---|
| Framework & Bahasa | Flutter 3.50.1 / Dart 3.14.0 |
| State management & DI | `flutter_riverpod` (`^3.4.3`) |
| Navigasi & deep link | `go_router` (`^18.0.2`) |
| HTTP & Penyimpanan aman | `dio` (`^5.11.1`), `flutter_secure_storage` (`^11.2.0`) |
| Push messaging | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` |
| Kualitas kode & test | `flutter_lints`, `dart format`, `flutter analyze`, `flutter_test` |

---

## Struktur Folder (Tanpa Gradle)

```text
09-week-9-ai-assisted-development/
├── analysis_options.yaml
├── pubspec.yaml
├── README.md
├── docs/
│   └── ai-log.md
├── screenshots/
│   ├── search_all.png
│   ├── search_match.png
│   └── search_empty.png
├── lib/
│   ├── main.dart
│   ├── routes.dart
│   ├── data/
│   │   ├── api_client.dart
│   │   ├── api_errors.dart
│   │   ├── auth_repository.dart
│   │   └── token_store.dart
│   ├── messaging/
│   │   ├── push_providers.dart
│   │   ├── push_service.dart
│   │   └── route_from_message.dart
│   ├── providers/
│   │   └── auth_provider.dart
│   ├── pages/
│   │   ├── home_page.dart
│   │   └── login_page.dart
│   └── features/announcements/
│       ├── domain/
│       │   ├── entities/announcement.dart
│       │   ├── repositories/announcement_repository.dart
│       │   └── usecases/
│       │       ├── get_announcement_use_case.dart
│       │       └── search_announcements_use_case.dart
│       ├── data/repositories/announcement_repository_impl.dart
│       └── presentation/
│           ├── pages/announcement_page.dart
│           └── providers/announcement_providers.dart
└── test/
    ├── auth_push_test.dart
    ├── route_from_message_test.dart
    └── search_filter_test.dart
```

---

## Cara Menjalankan

1. Masuk ke folder `09-week-9-ai-assisted-development` dan unduh dependency:

```powershell
cd 09-week-9-ai-assisted-development
flutter pub get
```

2. Jalankan pemeriksaan formatter, static analysis, dan seluruh test:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

3. Untuk menguji fitur pencarian secara terisolasi lewat widget test:

```powershell
flutter test test/search_filter_test.dart
```

---

## Hasil yang Dicapai

### 1. Uji Manual 3 Query pada Fitur Pencarian (`screenshots/`)

| Query Kosong (Semua Tampil) | Query Cocok (`mobile`) | Query Tak Cocok (`zzz-tak-ada`) — Empty State |
|---|---|---|
| ![Semua pengumuman](screenshots/search_all.png) | ![Hasil pencarian mobile](screenshots/search_match.png) | ![Empty state pencarian](screenshots/search_empty.png) |

### 2. Refactoring ke Clean Architecture & Verifikasi Bug

- **Data statis & filter dipisahkan dari UI:** daftar pengumuman dipindahkan dari `AnnouncementPage` ke `AnnouncementRepositoryImpl`, sedangkan logika pencarian dipindahkan ke `SearchAnnouncementsUseCase` (`domain`).
- **Halusinasi & bug yang ditemukan:** output awal AI memanggil method fiktif `searchFuzzy()` dan memakai filter case-sensitive tanpa `.trim()` (`a.title.contains(query)`). Keduanya dibuktikan lewat pemeriksaan API/test merah sebelum diperbaiki.
- **Bug UI & lifecycle yang diperbaiki saat verifikasi test:** memperbaiki overflow horizontal 14 px pada baris kategori/tanggal di `_AnnouncementCard` dengan `Flexible` + `TextOverflow.ellipsis`, memindahkan `_initToken()` ke `addPostFrameCallback` agar bebas error `dependOnInheritedWidgetOfExactType`, dan memisahkan `HomePage` dari pemanggilan langsung `PushService` memakai `fcmTokenInitializerProvider`.

### 3. Bukti Mesin Hijau (`flutter analyze`, `dart format`, `flutter test`)

```text
> dart format --output=none --set-exit-if-changed lib test
Formatted 22 files (0 changed) in 0.19 seconds.

> flutter analyze
Analyzing 09-week-9-ai-assisted-development...
No issues found! (ran in 4.5s)

> flutter test
00:05 +15: All tests passed!
```

Ringkasan 15 test yang lulus:
- [`test/auth_push_test.dart`](test/auth_push_test.dart) (4 test): validasi `routeFromMessage`, payload id, pembacaan status login dari token, dan pembersihan sesi saat refresh gagal.
- [`test/route_from_message_test.dart`](test/route_from_message_test.dart) (7 test): edge case `routeFromMessage` dan pemetaan error jaringan `friendlyMessage`.
- [`test/search_filter_test.dart`](test/search_filter_test.dart) (4 test): unit test `SearchAnnouncementsUseCase` (query kosong/spasi, case-insensitive + trim, query tak cocok -> kosong) dan widget test `HomePage` (tampil 3 item, filter `'krs'`, tampil empty state pada `'zzz-tak-ada'`, dan tombol `Reset Pencarian`).

---

## Refleksi

**1. Satu halusinasi AI apa yang Anda temukan dan bagaimana membuktikannya?**
AI sempat mengusulkan pemanggilan `searchFuzzy()` pada provider Riverpod dan filter `a.title.contains(query)` tanpa `.toLowerCase()` maupun `.trim()`. Method `searchFuzzy()` terbukti fiktif saat dicek melalui autocomplete/`flutter analyze`, sedangkan bug case-sensitive dan whitespace dibuktikan melalui unit test `SearchAnnouncementsUseCase` dengan input `'krs'` dan `'  mobile  '`.

**2. Prompt mana yang paling membantu dan apa yang Anda ubah?**
Prompt 5 slot (*Peran, Konteks, Tugas, Batas, Output*) paling membantu karena secara eksplisit membatasi agar arsitektur `presentation -> domain <- data` tidak dilanggar, tidak ada secret/token yang ikut terkirim, dan tidak menambah dependency maupun folder Gradle. Pada iterasi kedua, saya memperjelas kontrak `AnnouncementRepository` dan versi `flutter_riverpod` (`^3.4.3`, `Notifier` alih-alih `StateProvider`) agar kode hasil generasi sesuai dengan SDK terpasang.

**3. Satu refactor apa yang Anda lakukan pada kode AI?**
Saya mengeluarkan logika filter pencarian dari widget `HomePage` ke `SearchAnnouncementsUseCase` murni di `domain/`, memindahkan data pengumuman dari `AnnouncementPage` ke `AnnouncementRepositoryImpl`, serta memisahkan `PushService` dari `HomePage` memakai `fcmTokenInitializerProvider` sehingga `HomePage` dapat diuji langsung melalui widget test.

**4. Keputusan terima/tolak mana yang paling sulit?**
Menolak saran AI untuk menambahkan package `rxdart` (debounce stream) dan menyimpan `TextEditingController` di provider/domain. Secara teori debounce terdengar rapi, tetapi untuk daftar pengumuman lokal berukuran kecil hal itu hanya menambah dependency eksternal dan mencampurkan objek UI Flutter ke layer yang tidak semestinya. Mempertahankan `Notifier<String>` dan use case murni terbukti jauh lebih sederhana, steril, dan mudah diuji.

