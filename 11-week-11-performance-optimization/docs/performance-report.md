# Laporan Optimasi Performa — Minggu 11

Referensi: [Codelab #11 — Optimasi Performa](https://jti-polinema.github.io/flutter-codelab/11-minggu-11-performance-optimization/index.html#7)

---

## 1. Baseline vs Optimasi yang Diterapkan

Karena proyek dikerjakan tanpa folder platform/Gradle (`android/`), verifikasi dan pengukuran objektif dilakukan melalui suite benchmark otomatis [`test/performance_optimization_test.dart`](../test/performance_optimization_test.dart), inspeksi widget rebuild, dan pengujian statis/runtime `flutter analyze` + `flutter test` (dengan `TEMP`/`TMP` diarahkan ke drive `D:`). Untuk profiling Flame Chart di perangkat fisik, gunakan `flutter run -d <device_id> --profile` dan DevTools tab Performance/Memory.

| Kategori | Sebelum Optimasi (Baseline) | Optimasi yang Diterapkan | Alasan Teknis | Hasil Verifikasi Terukur |
|---|---|---|---|---|
| **Widget Rebuild & Paint** | Ketikan 3 huruf (`m` -> `mo` -> `mob`) memicu rebuild penuh `HomePage`; streaming AI memicu rebuild penuh `ChatScreen` pada tiap kata | Ekstrak `_SearchInputBar`, `_DebugFcmCard`, `_ChatAppBarActions`, `_PrivacyBanner`, `_ChatMessageList`, `_ChatInputBar`; pakai `ref.watch(...select(...))`, method tear-off, dan `RepaintBoundary` | `select()` membatasi notifikasi hanya saat nilai spesifik berubah; `RepaintBoundary` mengisolasi area paint kartu dan list chat | Transisi `hasQuery` (`select`) hanya terpanggil **1x** saat kosong -> terisi (bukan 3x); `isLoading` hanya transisi **2x** selama 5 chunk streaming |
| **Lazy Loading & Pagination** | Semua item dimuat sekaligus lewat `getAll()` | Tambah `fetchPage(page, pageSize)` + `PaginatedAnnouncementsNotifier` (10 item/halaman) + `ListView.builder` dengan `scrollCacheExtent: ScrollCacheExtent.pixels(300)` & `ScrollController` threshold `-200 px` | Hanya membangun item di viewport + buffer 300 px dan memuat halaman berikutnya saat mendekati ujung bawah | Dataset 24 pengumuman dimuat bertahap `10 -> 10 -> 4 -> 0`; item `#15` hanya dimuat setelah scroll ke page 2 |
| **Caching Repository (SWR)** | Tanpa cache (`remoteFetchCount` bertambah tiap pemanggilan) | Tambah `InMemoryAnnouncementCache` (TTL 5 menit) dengan strategi *Stale-While-Revalidate* di `AnnouncementRepositoryImpl` | Data segar langsung dikembalikan dari cache; data basi (*stale*) tetap tampil cepat sambil di-refresh di background | 2x `getAll()` dalam TTL menghasilkan `remoteFetchCount == 1`, `cacheHitCount == 1`; cache stale langsung return dan memicu revalidasi background (`remoteFetchCount == 2`) |
| **Jaringan Dio** | Tanpa `connectTimeout`/`receiveTimeout`, tanpa `Accept-Encoding: gzip`, tanpa retry & cache GET | Konfigurasi `connectTimeout: 10s`, `receiveTimeout: 15s`, `Accept-Encoding: gzip`, retry transient (maks 2x), dan GET response cache TTL 2 menit di `lib/data/api_client.dart` | Mencegah request menggantung tanpa batas, menghemat bandwidth, dan menghindari panggilan ulang endpoint GET yang sama | 2x `GET /announcements` ke adapter hanya menembak jaringan **1x** (`adapter.requestCount == 1`) |
| **Memori & API Compatibility** | `_responseCache` tak terbatas, `imageCache` default, dan `cacheExtent` deprecated | Batasi `AiService.maxCacheEntries = 50` (eviction FIFO), cap `imageCache.maximumSizeBytes = 50 << 20`, pastikan `dispose()` pada semua `ScrollController`/`TextEditingController`, dan migrasikan `cacheExtent` ke `scrollCacheExtent` | Mencegah pertumbuhan heap jangka panjang, mencegah memory leak saat unmount, dan memenuhi API Flutter 3.50.1 | Unmount `HomePage` bebas error dispose; `flutter analyze` **0 issues**; 28/28 `flutter test` lulus |

---

## 2. Bukti Eksekusi Mesin (Setelah Perbaikan Terakhir)

```text
> flutter analyze
Analyzing 11-week-11-performance-optimization...
No issues found! (ran in 5.7s)

> dart format --output=none --set-exit-if-changed lib test
Formatted 27 files (0 changed) in 0.30 seconds.

> flutter test
00:19 +28: All tests passed!
```

