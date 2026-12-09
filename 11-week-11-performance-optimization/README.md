# Week 11 — Optimasi Performa Flutter

Panduan: [Codelab #11 | Optimasi Performa](https://jti-polinema.github.io/flutter-codelab/11-minggu-11-performance-optimization/index.html)

## Tujuan

Mengoptimalkan performa aplikasi **Campus Notification App** (lanjutan dari [`10-week-10-ai-feature-integration`](../10-week-10-ai-feature-integration/)) agar tetap responsif, hemat rebuild, hemat jaringan/memori, dan terukur melalui automated performance tests — tanpa menambahkan folder Android/Gradle.

---

## Optimasi yang Diterapkan

1. **Isolasi Rebuild & Paint (`const`, Ekstraksi Widget, Riverpod `select()`, `RepaintBoundary`):**
   - Memecah `HomePage` ([`lib/pages/home_page.dart`](lib/pages/home_page.dart)) menjadi `_SearchInputBar`, `_AnnouncementListBody`, `_AnnouncementCard`, `_EmptySearchState`, dan `_DebugFcmCard`.
   - Memakai `ref.watch(searchQueryProvider.select((q) => q.isNotEmpty))` di `_SearchInputBar` dan membungkus daftar serta kartu dengan `RepaintBoundary`.
   - Memecah `ChatScreen` ([`lib/features/chat_screen.dart`](lib/features/chat_screen.dart)) menjadi `_ChatAppBarActions`, `_PrivacyBanner`, `_ChatMessageList`, `_ChatInputBar`, dan `_ChatBubble` dengan `select()` pada `hasApiKey`, `messages`, dan `isLoading`.
2. **Lazy Loading & Infinite Scroll Pagination (`ListView.builder` + `scrollCacheExtent`):**
   - Menambahkan `fetchPage({required int page, int pageSize = 10})` pada `AnnouncementRepository` dan `PaginatedAnnouncementsNotifier` di [`announcement_providers.dart`](lib/features/announcements/presentation/providers/announcement_providers.dart).
   - Memakai `ListView.builder` dengan `scrollCacheExtent: const ScrollCacheExtent.pixels(300)` (di `HomePage`) dan `ScrollCacheExtent.pixels(250)` (di `ChatScreen`) serta `ScrollController` yang memuat halaman berikutnya saat mendekati `maxScrollExtent - 200`.
3. **Caching Repository (Stale-While-Revalidate):**
   - Menambahkan `InMemoryAnnouncementCache` di [`announcement_repository_impl.dart`](lib/features/announcements/data/repositories/announcement_repository_impl.dart) dengan 24 item pengumuman terpaginasi (`10 + 10 + 4`). Cache *fresh* langsung dikembalikan tanpa fetch ulang, sedangkan cache *stale* dikembalikan segera sambil memicu revalidasi di latar belakang.
4. **Optimasi Jaringan Dio ([`lib/data/api_client.dart`](lib/data/api_client.dart)):**
   - Menetapkan `connectTimeout: 10s`, `receiveTimeout: 15s`, header kompresi `Accept-Encoding: gzip`, retry otomatis pada error koneksi sementara (maks 2x), dan cache GET in-memory ber-TTL 2 menit.
5. **Hygiene Memori & Lifecycle:**
   - Membatasi cache respons AI (`AiService.maxCacheEntries = 50`), membatasi `PaintingBinding.instance.imageCache.maximumSizeBytes = 50 << 20` di [`lib/main.dart`](lib/main.dart), dan memastikan pembersihan `ScrollController` & `TextEditingController` di `dispose()`.

Dokumentasi audit baseline dan laporan detail metrik before/after tersedia di:
- [`docs/performance-findings.md`](docs/performance-findings.md)
- [`docs/performance-report.md`](docs/performance-report.md)

---

## Stack Teknologi

| Kebutuhan | Paket / Alat |
|---|---|
| Framework & Bahasa | Flutter 3.50.1 / Dart 3.14.0 |
| State management | `flutter_riverpod` (`^3.4.3`) |
| Navigasi | `go_router` (`^18.0.2`) |
| HTTP & Caching | `dio` (`^5.11.1`), `http` (`^1.2.0`) |
| Penyimpanan aman | `flutter_secure_storage` (`^11.2.0`) |
| Push messaging | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` |
| Analisis & Pengujian | `flutter_lints`, `dart format`, `flutter analyze`, `flutter_test` |

---

## Cara Menjalankan

> **Catatan lingkungan Windows (disk `C:` penuh):** arahkan `TEMP` dan `TMP` ke direktori sementara di drive `D:` sebelum menjalankan perintah Flutter.

```powershell
$tmp = "D:\244107020186-mobile-course\.flutter_tmp"
New-Item -ItemType Directory -Force $tmp | Out-Null
$env:TEMP = $tmp
$env:TMP = $tmp

cd 11-week-11-performance-optimization
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test

cd ..
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
```

Untuk profiling DevTools pada perangkat fisik/emulator (bila target platform tersedia):

```powershell
flutter run -d <device_id> --profile
```

---

## Hasil yang Dicapai

### 1. Bukti Screenshot Optimasi UI (`screenshots/`)

| Halaman Utama Terpaginasi (Page 1: 10 Item) | Scroll Lazy Loading ke Page 2 (`#15`–`#19`) | Chat AI Terisolasi + Indikator Cache Lokal |
|---|---|---|
| ![Home page 1 terpaginasi](screenshots/paginated_home_page1.png) | ![Scroll ke page 2](screenshots/paginated_home_scrolled.png) | ![Chat AI teroptimasi dan cache](screenshots/chat_optimized_cache.png) |

### 2. Hasil `flutter analyze`, `dart format`, dan `flutter test`

```text
> dart format --output=none --set-exit-if-changed lib test
Formatted 27 files (0 changed) in 0.30 seconds.

> flutter analyze
Analyzing 11-week-11-performance-optimization...
No issues found! (ran in 5.7s)

> flutter test
00:19 +28: All tests passed!
```

Ringkasan 28 test yang lulus:
- [`test/performance_optimization_test.dart`](test/performance_optimization_test.dart) (7 test baru): cache *fresh* hit (`remoteFetchCount == 1`), cache *stale-while-revalidate* memicu refresh background, `fetchPage` membagi 24 item (`10 + 10 + 4 + 0`), konfigurasi `Dio` timeout/gzip/cache GET (`adapter.requestCount == 1`), lazy loading scroll page 1 -> page 2 di `HomePage`, isolasi `select()` + `dispose()` bersih di `HomePage`, dan isolasi streaming di `ChatScreen`.
- [`test/ai_chat_test.dart`](test/ai_chat_test.dart) (6 test): fitur Asisten Kampus AI (sanitasi PII, cache, streaming, dialog fallback, mode offline).
- [`test/search_filter_test.dart`](test/search_filter_test.dart) (4 test): filter pencarian pengumuman & empty state.
- [`test/route_from_message_test.dart`](test/route_from_message_test.dart) (7 test): deep link FCM & `friendlyMessage`.
- [`test/auth_push_test.dart`](test/auth_push_test.dart) (4 test): validasi payload dan status login token.

---

## Refleksi

**1. Optimasi mana yang memberikan dampak terbesar dan mengapa?**
Kombinasi **isolasi rebuild menggunakan Riverpod `select()` + ekstraksi widget** dan **caching (repository SWR + cache GET Dio + cache respons AI)** memberikan dampak terbesar. `select()` memangkas rebuild yang tidak relevan saat mengetik query atau menerima potongan *streaming* AI, sedangkan caching menghilangkan pengambilan data dan request HTTP berulang secara total dalam masa TTL.

**2. Bagaimana Anda memverifikasi bahwa optimasi benar-benar bekerja (bukan placebo)?**
Optimasi tidak hanya diasumsikan, melainkan dibuktikan lewat angka pada [`test/performance_optimization_test.dart`](test/performance_optimization_test.dart): menghitung jumlah pemanggilan `remoteFetchCount` vs `cacheHitCount`, menghitung `adapter.requestCount` pada `Dio`, menghitung jumlah transisi listener `select()` saat input berulang (`1x` alih-alih `3x`) dan streaming (`2x` alih-alih `5x`), serta memverifikasi item `#15` belum ada di pohon widget sebelum scroll dan baru muncul setelah scroll ke page 2.

**3. Trade-off apa yang Anda hadapi (misalnya kompleksitas kode vs performa)?**
Memecah satu halaman menjadi beberapa widget kecil (`_SearchInputBar`, `_AnnouncementListBody`, `_PrivacyBanner`, `_ChatMessageList`, `_ChatInputBar`) dan menambahkan `InMemoryAnnouncementCache` + `PaginatedAnnouncementsNotifier` membuat jumlah baris kode dan kelas bertambah dibanding versi awal yang serba langsung. Namun trade-off tersebut sepadan karena batas rebuild jauh lebih jelas, UI tetap mulus saat daftar membesar, dan tiap bagian mudah diuji terpisah.

**4. Kapan sebaiknya optimasi premature dihindari?**
Optimasi premature sebaiknya dihindari saat fitur belum stabil, jumlah data masih sangat kecil tanpa bukti bottleneck, atau optimasi tersebut mengorbankan keterbacaan/arsitektur tanpa pengukuran terlebih dahulu. Prinsip yang tepat adalah membangun struktur Clean Architecture yang bersih dulu, melakukan pengukuran/profiling pada bagian yang terasa lambat atau berulang, lalu mengoptimasi tepat pada titik bottleneck-nya.

