# Temuan Performa (Baseline Audit) — Minggu 11

Referensi: [Codelab #11 — Praktikum: Optimasi Performa Aplikasi Nyata](https://jti-polinema.github.io/flutter-codelab/11-minggu-11-performance-optimization/index.html#6)

Audit dilakukan pada codebase lanjutan **Campus Notification App** (hasil Minggu 10) sebelum optimasi diterapkan.

---

## Temuan Bottleneck yang Diidentifikasi

| # | Area | Lokasi Kode Awal (Minggu 10) | Masalah Performa | Dampak |
|---|---|---|---|---|
| 1 | **Rebuild Berlebih & Paint** | `lib/pages/home_page.dart`, `lib/features/chat_screen.dart` | `HomePage.build()` melakukan `ref.watch(searchQueryProvider)` dan `ref.watch(filteredAnnouncementsProvider)` pada root widget sehingga setiap ketikan huruf dan pembaruan daftar ikut me-rebuild `Scaffold`, `AppBar`, `TextField`, dan kartu `DEBUG FCM`. Pada `ChatScreen`, setiap chunk `askStream` me-rebuild seluruh layar (termasuk `AppBar`, banner privasi, dan input bar). | Memboroskan budget UI thread (`< 16,67 ms`) dan memicu repaint area statis yang tidak berubah. |
| 2 | **Lazy Loading & Pagination** | `lib/features/announcements/data/repositories/announcement_repository_impl.dart`, `lib/pages/home_page.dart` | `getAll()` memuat seluruh daftar sekaligus tanpa `fetchPage` / infinite scroll. Bila daftar pengumuman bertambah besar, seluruh item ikut diproses pada initial load. | Waktu pemuatan awal dan memori list meningkat linear terhadap jumlah total data. |
| 3 | **Jaringan & Repository Cache** | `lib/features/announcements/data/repositories/announcement_repository_impl.dart`, `lib/data/api_client.dart` | Repository tidak memiliki cache *Stale-While-Revalidate*; setiap `getAll()` membuat list baru tanpa cache hit. `buildApiClient()` pada `api_client.dart` belum memiliki `connectTimeout`, `receiveTimeout`, header kompresi `Accept-Encoding: gzip`, retry sementara, maupun cache GET. | Request berulang ke sumber data, risiko hang tanpa timeout, dan konsumsi kuota jaringan lebih besar. |
| 4 | **Memori & Lifecycle** | `lib/ai/ai_service.dart`, `lib/main.dart` | `AiService._responseCache` tidak dibatasi kapasitas maksimalnya; `PaintingBinding.instance.imageCache.maximumSizeBytes` belum dibatasi; penggunaan `cacheExtent` di `ListView.builder` memicu peringatan `deprecated_member_use` di Flutter 3.50.1. | Risiko pertumbuhan memori tanpa batas pada sesi panjang serta warning saat static analysis. |

