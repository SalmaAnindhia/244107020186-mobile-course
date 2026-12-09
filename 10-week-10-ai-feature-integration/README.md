# Week 10 — Integrasi Fitur AI (Asisten Kampus AI)

Panduan: [Codelab #10 | Integrasi Fitur AI](https://jti-polinema.github.io/flutter-codelab/10-minggu-10-ai-feature-integration/index.html)

## Tujuan

Melanjutkan aplikasi **Campus Notification App** dari [`09-week-9-ai-assisted-development`](../09-week-9-ai-assisted-development/) dengan mengintegrasikan fitur **Asisten Kampus AI** (Chat Interface dengan streaming response, penyimpanan API key aman di `flutter_secure_storage`, filter privasi, cache lokal hemat biaya, dan fallback mode offline berbasis data pengumuman lokal), tanpa menambahkan folder Android/Gradle.

---

## Fitur Utama yang Diintegrasikan

1. **Basis Aplikasi Tetap Lengkap:** seluruh fitur dari Minggu 6 & Minggu 9 tetap berjalan — autentikasi token + guard rute `GoRouter`, push notification & deep link `routeFromMessage`, serta pencarian & filter pengumuman dengan empty state.
2. **AiService ([`lib/ai/ai_service.dart`](lib/ai/ai_service.dart)):**
   - Mengambil dan menyimpan API key secara aman melalui `AiKeyStore` (`flutter_secure_storage`, key `ai_api_key`) — tidak pernah hardcoded di kode sumber.
   - Mengirimkan *system prompt* ramah berbahasa Indonesia + konteks pengumuman kampus ke Gemini API (`generateContent`) menggunakan package `http`.
   - **Streaming Response (`askStream`):** menampilkan teks jawaban secara bertahap dengan indikator mengetik/loading.
   - **Cache Lokal & Batas Kuota:** pertanyaan yang sama dijawab dari cache lokal tanpa memanggil API ulang, disertai batas `maxRequestsPerSession = 20`.
   - **Filter Privasi (`sanitizeUserPrompt`):** menyensor email, nomor HP, dan NIK 16 digit sebelum dikirim ke API eksternal.
   - **Offline Fallback (`fallbackReply`):** menjawab pertanyaan pengguna berdasarkan skor kecocokan kata kunci pada daftar pengumuman lokal saat API key kosong atau layanan AI sedang error/sibuk.
3. **Chat Screen ([`lib/features/chat_screen.dart`](lib/features/chat_screen.dart)) & Controller ([`ai_chat_providers.dart`](lib/features/ai_chat/presentation/providers/ai_chat_providers.dart)):**
   - Diakses melalui tombol **Tanya AI** (FAB maupun ikon AppBar) di `HomePage` menuju rute `/ai-chat`.
   - Dilengkapi *quick prompt chips*, banner status privasi/API key, dialog pengaturan API key aman, indikator streaming, serta **`AlertDialog` "Layanan AI Sibuk"** dengan tombol **Coba Lagi** dan **Gunakan Mode Offline**.

---

## Arsitektur Integrasi AI & Konsep Multimoda

```text
+--------------------+    prompt + konteks     +---------------------------+
| HomePage / ChatUI  | ----------------------> | AiChatNotifier (Riverpod) |
| (lib/features/     | <---------------------- | state + stream + fallback |
|  chat_screen.dart) |   ChatMessage stream    +---------------------------+
+--------------------+                                      |
                                                            v
+--------------------+    API key aman         +---------------------------+
| flutter_secure_    | <---------------------> | AiService                 |
| storage (ai_api_key|                         | (sanitize, cache, http,   |
+--------------------+                         |  askStream, fallbackReply)|
                                               +---------------------------+
                                                            | HTTPS (jika online)
                                                            v
                                               +---------------------------+
                                               | Gemini generateContent API|
                                               +---------------------------+
```

Catatan integrasi multimoda (bagian #3 codelab): arsitektur `AiService` siap diperluas untuk **OCR** (ekstraksi teks dokumen/papan pengumuman via `image_picker`), **Speech-to-Text** (input suara via `record`), maupun **Image Understanding**, dengan prinsip keamanan dan fallback yang sama.

---

## Tabel Risiko & Mitigasi Privasi dan Biaya

| Risiko | Dampak | Mitigasi yang Diterapkan di Aplikasi |
|---|---|---|
| Kebocoran API Key | Penyalahgunaan kuota & tagihan | API key tidak ditaruh di source code; disimpan di `flutter_secure_storage` lewat `SecureAiKeyStore` dan dialog input bertipe `obscureText`. |
| Bocor data sensitif pengguna (PII) | Pelanggaran privasi saat mengirim prompt ke cloud AI | `AiService.sanitizeUserPrompt()` menyensor email, nomor HP (`08`/`+62`), dan NIK 16 digit menjadi `[EMAIL_DISENSOR]`, `[NO_HP_DISENSOR]`, `[NIK_DISENSOR]` sebelum request dikirim. |
| Biaya API melonjak / spam request | Kuota cepat habis akibat pertanyaan berulang | Menyimpan respons di cache lokal (`_responseCache`), menonaktifkan tombol kirim saat `isLoading`, dan membatasi maksimal `20` request per sesi (`maxRequestsPerSession`). |
| AI API error / timeout / key belum diisi | Pengguna menemui error mentah atau layar buntu | Menangkap error secara ramah lewat `AlertDialog` **"Layanan AI Sibuk"** dengan opsi **Coba Lagi** dan **Gunakan Mode Offline**. |
| Respons AI tidak relevan / halusinasi | Informasi jadwal atau pengumuman keliru | Mengikat *system prompt* agar menjawab maksimal 2–3 kalimat berbasis konteks `AnnouncementRepository`, serta menyediakan fallback lokal terverifikasi. |

---

## Stack Teknologi

| Kebutuhan | Paket / Alat |
|---|---|
| Framework & Bahasa | Flutter 3.50.1 / Dart 3.14.0 |
| State management & DI | `flutter_riverpod` (`^3.4.3`) |
| Navigasi | `go_router` (`^18.0.2`) |
| HTTP Client (AI API & REST) | `http` (`^1.2.0`), `dio` (`^5.11.1`) |
| Penyimpanan API Key & Token | `flutter_secure_storage` (`^11.2.0`) |
| Push messaging | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` |
| Kualitas kode & test | `flutter_lints`, `dart format`, `flutter analyze`, `flutter_test` |

---

## Cara Menjalankan

1. Masuk ke folder `10-week-10-ai-feature-integration` dan unduh dependency:

```powershell
cd 10-week-10-ai-feature-integration
flutter pub get
```

2. Jalankan pemeriksaan formatter, static analysis, dan seluruh unit + widget test:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

3. Untuk menjalankan pengujian khusus fitur AI Chat:

```powershell
flutter test test/ai_chat_test.dart
```

4. Dokumentasi system prompt, user prompt, output awal AI, serta keputusan teknis tersedia di [`docs/ai-log.md`](docs/ai-log.md).

---

## Hasil yang Dicapai

### 1. Bukti Screenshot Fitur AI (`screenshots/`)

| Titik Masuk dari Home (`Tanya AI`) | Chat Sukses & Indikator Cache Lokal | Dialog Fallback (`Layanan AI Sibuk`) | Jawaban Mode Offline Lokal |
|---|---|---|---|
| ![Home dengan tombol Tanya AI](screenshots/home_ai_entry.png) | ![Chat sukses dan cache lokal](screenshots/chat_success.png) | ![Dialog layanan AI sibuk](screenshots/chat_fallback_dialog.png) | ![Jawaban mode offline](screenshots/chat_offline_mode.png) |

### 2. Bukti Mesin Hijau (`flutter analyze`, `dart format`, `flutter test`)

```text
> dart format --output=none --set-exit-if-changed lib test
Formatted 26 files (0 changed) in 0.39 seconds.

> flutter analyze
Analyzing 10-week-10-ai-feature-integration...
No issues found! (ran in 7.4s)

> flutter test
00:08 +21: All tests passed!
```

Ringkasan 21 test yang lulus:
- [`test/ai_chat_test.dart`](test/ai_chat_test.dart) (6 test): sensor PII `sanitizeUserPrompt`, pemanggilan HTTP + API key + cache lokal (`callCount == 1`), error API key kosong + `fallbackReply`, `askStream` bertahap, widget test kirim chat sukses, dan widget test `AlertDialog` fallback -> **Mode Offline**.
- [`test/search_filter_test.dart`](test/search_filter_test.dart) (4 test): unit test `SearchAnnouncementsUseCase` dan widget test pencarian + empty state di `HomePage`.
- [`test/route_from_message_test.dart`](test/route_from_message_test.dart) (7 test): sanitasi deep link FCM dan `friendlyMessage`.
- [`test/auth_push_test.dart`](test/auth_push_test.dart) (4 test): validasi payload dan status login token.

---

## Refleksi

**1. Fitur AI mana yang Anda integrasikan dan mengapa?**
Saya mengintegrasikan fitur **Chat Asisten Kampus AI** (`AiService` + `ChatScreen`) ke aplikasi **Campus Notification App**. Fitur ini paling relevan dengan alur aplikasi pengumuman karena mahasiswa bisa langsung menanyakan ringkasan jadwal, batas KRS, atau informasi webinar dalam bahasa alami tanpa harus membuka pengumuman satu per satu.

**2. Bagaimana Anda melindungi privasi pengguna saat menggunakan AI API?**
API key tidak pernah ditaruh di kode sumber, melainkan disimpan di `flutter_secure_storage`. Sebelum teks pertanyaan dikirim ke API eksternal, `AiService.sanitizeUserPrompt()` menyensor email, nomor HP, dan NIK 16 digit menjadi placeholder `[EMAIL_DISENSOR]`/`[NO_HP_DISENSOR]`/`[NIK_DISENSOR]`, serta konteks yang dikirim dibatasi hanya pada data pengumuman publik tanpa token autentikasi atau token FCM.

**3. Fallback apa yang Anda sediakan jika layanan AI error?**
Jika API key belum diatur, koneksi gagal, atau server AI mengembalikan error HTTP, UI menampilkan `AlertDialog` **"Layanan AI Sibuk"** dengan pilihan **Coba Lagi** atau **Gunakan Mode Offline**. Mode offline menjalankan `AiService.fallbackReply()` yang mencocokkan kata kunci pertanyaan dengan daftar pengumuman lokal dari `AnnouncementRepository` berdasarkan skor relevansi tertinggi.

**4. Satu hal yang Anda pelajari tentang UX fitur AI di mobile?**
Pengguna mobile sangat membutuhkan kejelasan status sistem dan kontrol: saat respons ditunggu ada indikator loading/streaming, saat API key belum tersedia ada banner petunjuk dan tombol akses cepat, dan saat API gagal pengguna tidak hanya melihat pesan error mentah melainkan langsung diberi jalur keluar berupa **Mode Offline** agar aplikasi tetap bermanfaat.

