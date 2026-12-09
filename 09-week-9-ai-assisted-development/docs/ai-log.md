# AI Log — Minggu 9: AI-Assisted Development / Vibe Coding

Referensi: [Codelab #09 | AI-Assisted Development / Vibe Coding](https://jti-polinema.github.io/flutter-codelab/09-minggu-9-ai-assisted-development-vibe-coding/index.html)

Basis project: lanjutan **Campus Notification App** dari `06-week-6-authentication-security-fcm` (tanpa menambah folder `android/`/Gradle).

---

## 1. Prompt & Context Engineering — Formula 5 Slot (Praktikum 1)

### Konteks yang Diberikan (Tanpa Secret)

- Struktur folder awal Minggu 6 (`lib/{data,messaging,pages,providers}`, `routes.dart`, `main.dart`).
- Paket dari `pubspec.yaml`: `flutter_riverpod: ^3.4.3`, `go_router: ^18.0.2`, `dio: ^5.11.1`, `flutter_secure_storage: ^11.2.0`, `firebase_core`, `firebase_messaging`, `flutter_local_notifications`.
- Semua token FCM/JWT diganti placeholder `TOKEN_PLACEHOLDER`; file `google-services.json` tidak ditempel ke prompt.

### Prompt 5 Slot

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

---

## 2. Output Awal AI & Verifikasi 6 Langkah (Praktikum 2)

### Ringkasan Output Awal AI

Pada iterasi generasi pertama, AI mengusulkan kode filter langsung di `HomePage` dan menyebut pemanggilan helper berikut:

```dart
// Potongan output awal AI (memiliki halusinasi & bug)
import 'package:flutter/material.dart'; // disarankan AI ikut masuk di file domain

final results = ref.read(announcementsListProvider).searchFuzzy(query);
// serta fallback filter inline di widget:
final filtered = items.where((a) => a.title.contains(query)).toList();
```

### Temuan Bug & Halusinasi yang Dibuktikan

| # | Temuan pada Output Awal AI | Jenis | Cara Membuktikan |
|---|---|---|---|
| 1 | `AsyncValue.searchFuzzy(query)` | **Halusinasi API (method fiktif)** | Dicek di API `flutter_riverpod` 3.5.0 dan autocomplete IDE: `AsyncValue<List<Announcement>>` tidak memiliki method `searchFuzzy`; `flutter analyze` menolak kode tersebut. |
| 2 | `items.where((a) => a.title.contains(query))` | **Bug logika (case-sensitive & tanpa `.trim()`)** | Dibuktikan dengan **test merah**: query `'  mobile  '` atau `'krs'` mengembalikan list kosong (`0` item) padahal seharusnya cocok dengan `'Batas Akhir Pengisian KRS Semester Ganjil'` dan 2 pengumuman `'Mobile'`. |
| 3 | Import `flutter/material.dart` di `domain/` & logika filter di widget | **Pelanggaran layer** | Dicek dengan `rg "import 'package:(flutter\|dio\|sqflite\|firebase)" lib -g "**/domain/**"`; harus menghasilkan `0` hasil. |

---

## 3. Siklus Debug (Test Merah) & Refactor Clean Architecture (Praktikum 3)

1. **Reproduksi:** Mengetik `'krs'` atau `'  mobile  '` pada filter case-sensitive menghasilkan 0 pengumuman; saat kosong tampil layar kosong tanpa tombol reset; dan saat widget test `HomePage` dijalankan pada lebar `412px`, muncul `RenderFlex overflowed by 14 pixels` di baris kategori+tanggal kartu serta error `dependOnInheritedWidgetOfExactType` karena `TimeOfDay.now().format(context)` dipanggil sinkron dari `initState()`.
2. **Isolasi ke Use Case Murni:** Logika filter dipindahkan ke `SearchAnnouncementsUseCase` (`lib/features/announcements/domain/usecases/search_announcements_use_case.dart`) yang melakukan `query.trim().toLowerCase()` dan mencocokkan `title` serta `category`.
3. **Data Dipindah ke Repository:** Data pengumuman statis dari `AnnouncementPage._getAnnouncementData` (Minggu 6) dipindahkan ke `AnnouncementRepository` (`domain/`) dan `AnnouncementRepositoryImpl` (`data/`).
4. **Susunan Layer Akhir:**
   `HomePage` (UI saja) -> `searchQueryProvider` / `filteredAnnouncementsProvider` (Riverpod state saja) -> `SearchAnnouncementsUseCase` (aturan filter murni Dart) -> `AnnouncementRepository` / `AnnouncementRepositoryImpl` (sumber data).
5. **Perbaikan UI & Lifecycle dari Verifikasi Test:**
   - Membungkus badge kategori & tanggal di `_AnnouncementCard` dengan `Flexible` + `TextOverflow.ellipsis` untuk menghilangkan overflow 14 px.
   - Memindahkan pemanggilan `_initToken()` ke `WidgetsBinding.instance.addPostFrameCallback` dan memformat jam dengan `DateTime.now()` agar bebas error `dependOnInheritedWidgetOfExactType`.
   - Mengekstrak `fcmTokenInitializerProvider` ke `lib/messaging/push_providers.dart` agar `HomePage` tidak memanggil `PushService` langsung dan mudah diuji dengan `ProviderScope`.

---

## 4. AI Challenge: Review Kode Search & Keputusan Final

### Prompt Review

```text
Review kode search Flutter ini sebagai senior dev.
Konteks: feature-first (presentation->domain<-data),
Riverpod, GoRouter, SQLite + Dio.
Fokus: kebenaran, arsitektur, test. Abaikan style.
Beri 3 temuan + level blocker/saran + alasan.
```

### Output Review AI vs Keputusan Final

| # | Temuan / Saran AI | Level | Bukti Verifikasi (`rg` / `flutter test`) | Keputusan Final | Alasan Teknis |
|---|---|---|---|---|---|
| 1 | `HomePage` masih mengimpor `PushService` langsung dari Minggu 6 sehingga widget sulit diuji | Blocker | **Terbukti.** Awalnya `rg "PushService" lib -g "**/pages/**"` menunjuk `home_page.dart`. Setelah memakai `fcmTokenInitializerProvider`, `rg` menjadi **0 hasil** dan widget test `HomePage` lulus. | **Terima + Refactor** | Memisahkan infrastruktur lintas fitur lewat provider menjaga sterilitas presentation sekaligus memungkinkan override pada `ProviderScope`. |
| 2 | Belum ada widget test untuk memverifikasi empty state dan tombol reset | Saran | **Terbukti.** Test bawaan Minggu 6 (`auth_push_test.dart`, `route_from_message_test.dart`) belum menguji UI pencarian. | **Terima** | Ditambahkan di `test/search_filter_test.dart` yang menguji query kosong, `'krs'`, `'zzz-tak-ada'` (empty state), dan tombol `Reset Pencarian`. |
| 3 | Tambahkan package `rxdart` untuk debounce `Stream` pada search bar dan simpan `TextEditingController` di `StateProvider` domain | Saran | **Cek arsitektur & `pubspec.yaml`:** `StateProvider` bukan bagian dari domain murni, `TextEditingController` adalah objek UI Flutter, dan `rxdart` menambah dependency baru untuk data lokal 3 item. | **Tolak** | Menaruh `TextEditingController` ke domain melanggar *dependency rule* (domain tidak boleh mengimpor Flutter), sedangkan menambah `rxdart` untuk pencarian sinkron atas daftar kecil merupakan *over-engineering*. Diputuskan memakai `Notifier<String>` (`SearchQueryNotifier`) di presentation + `SearchAnnouncementsUseCase` murni di domain. |

---

## 5. Bukti Mesin Hijau & Sterilitas Layer

Dijalankan dari `09-week-9-ai-assisted-development/` setelah edit terakhir:

```text
> dart format --output=none --set-exit-if-changed lib test
Formatted 22 files (0 changed) in 0.19 seconds.

> flutter analyze
Analyzing 09-week-9-ai-assisted-development...
No issues found! (ran in 4.5s)

> flutter test
00:05 +15: All tests passed!
```

Pemeriksaan sterilitas `rg`:

```powershell
rg "import 'package:(flutter|dio|sqflite|firebase)" lib -g "**/domain/**"
# 0 hasil

rg "Dio\(|openDatabase|getDatabasesPath|FlutterSecureStorage|SharedPreferences\.getInstance|jsonDecode" lib -g "**/presentation/**" -g "lib/pages/**"
# 0 hasil

rg "PushService" lib -g "**/presentation/**" -g "lib/pages/**"
# 0 hasil
```

