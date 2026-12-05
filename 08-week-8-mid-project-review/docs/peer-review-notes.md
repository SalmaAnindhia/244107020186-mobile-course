# Catatan Pull Request & Peer Review — Minggu 8

Referensi: [Codelab #08 — Praktikum 2: PR dan peer review](https://jti-polinema.github.io/flutter-codelab/08-minggu-8-mid-project-review-code-review/index.html#3)

---

## 1. Template Pull Request Kecil (Target: `fix/mid-review-campus-notify` -> `develop`)

```markdown
Judul: fix(auth,messaging): tangani error login via AsyncValue, pakai routeFromMessage, dan pisahkan PushService

Masalah:
1. LoginPage._handleLogin membungkus AuthNotifier.login dengan try/catch, padahal AuthNotifier.login memakai AsyncValue.guard sehingga exception tidak pernah dilempar dan pesan error tidak tampil di UI.
2. PushService.listenForeground & handleTerminated memakai message.data['route'] ?? '/' langsung dan mengabaikan helper routeFromMessage.
3. HomePage (layer presentation) masih mengimpor dan memanggil PushService.initFcmToken secara langsung serta menyimpan logika _mask di widget.
4. Sembilan file belum terformat dart format dan flutter analyze melaporkan 4 info deprecated_member_use pada import material.dart di Flutter 3.50.1.

Solusi:
1. Hapus dead try/catch di LoginPage dan baca authState.hasError / authState.error langsung pada build(). Perbarui AuthNotifier.logout agar memakai AsyncLoading + AsyncValue.guard.
2. Gunakan routeFromMessage(message.data) pada PushService untuk memastikan payload tanpa leading slash atau kosong tetap aman bagi GoRouter.
3. Ekstrak maskToken ke lib/core/token_mask.dart dan injeksikan initializer FCM lewat fcmTokenInitializerProvider di lib/messaging/push_providers.dart.
4. Rapikan formatting dengan dart format, tambahkan ignore pada import material.dart agar tetap kompatibel lintas versi Flutter SDK, serta tambahkan .github/workflows/ci.yml dan 8 unit test baru.

Cara uji:
1. cd 07-week-7-clean-architecture
2. dart format --output=none --set-exit-if-changed lib test
3. flutter analyze
4. flutter test
5. Uji manual login dengan email tanpa '@' atau password < 6 karakter (jika validasi form dilewati) serta navigasi ke /pengumuman/3.

Closes #<nomor-issue>
```

---

## 2. Daftar Temuan Review (Format: Observasi -> Dampak -> Usulan Konkret)

| # | Kategori | Lokasi | Observasi -> Dampak -> Usulan Konkret | Tindak Lanjut |
|---|---|---|---|---|
| 1 | **Kebenaran (Blocker)** | `lib/features/auth/presentation/pages/login_page.dart` & `auth_providers.dart` | **Observasi:** `AuthNotifier.login` memakai `AsyncValue.guard`, tetapi `LoginPage._handleLogin` memakai `try/catch` untuk mengisi `_errorMessage`. **Dampak:** `catch` tidak pernah terpanggil (`dead code`), sehingga kegagalan login dari layer data/domain tidak tampil di UI. **Usulan:** Hapus `try/catch` dan `_errorMessage`, lalu tampilkan pesan error dari `authState.hasError` di `build()`. | **Diterapkan** + diuji pada `test/auth_notifier_test.dart` |
| 2 | **Kebenaran (Saran)** | `lib/messaging/push_service.dart` (L72, L90, L97) | **Observasi:** `listenForeground` dan `handleTerminated` memakai `message.data['route'] ?? '/'` alih-alih `routeFromMessage(message.data)`. **Dampak:** Payload FCM seperti `pengumuman/3` (tanpa `/`) atau string kosong/spasi dapat memicu rute tidak valid di `GoRouter`. **Usulan:** Impor `route_from_message.dart` dan panggil `routeFromMessage(message.data)`. | **Diterapkan** + diuji pada `test/route_from_message_test.dart` |
| 3 | **Kebenaran (Saran)** | `lib/features/auth/presentation/providers/auth_providers.dart` (L38–41) | **Observasi:** `logout()` memanggil `clearSession()` lalu `ref.invalidateSelf()` tanpa `AsyncLoading`/`AsyncValue.guard`. **Dampak:** Error saat menghapus token tidak tertangkap state notifier dan memicu reload async yang tidak perlu. **Usulan:** Set `state = const AsyncLoading()` lalu `AsyncValue.guard(() async { await ref.read(logoutUseCaseProvider)(); return false; })`. | **Diterapkan** + diuji pada `test/auth_notifier_test.dart` |
| 4 | **Arsitektur (Request changes)** | `lib/features/home/presentation/pages/home_page.dart` | **Observasi:** `HomePage` mengimpor `messaging/push_service.dart` langsung, memanggil `PushService.initFcmToken` di `initState`, dan menaruh `_mask()` di widget. **Dampak:** Melanggar sterilitas layer `presentation` (`rg "PushService"` menemukan 1 pelanggaran) dan membuat `HomePage` sulit diuji tanpa Firebase. **Usulan:** Pindahkan `maskToken` ke `lib/core/token_mask.dart` dan suntikkan initializer FCM lewat `fcmTokenInitializerProvider` di `lib/messaging/push_providers.dart`. | **Diterapkan** (`rg "PushService"` kini 0 hasil) |
| 5 | **Test (Request changes)** | `test/` | **Observasi:** Hanya ada 4 unit test untuk use case; jalur gagal `AuthNotifier`, `logout`, `routeFromMessage`, dan `maskToken` belum diuji di project Minggu 7. **Dampak:** Regresi pada state auth dan deep linking tidak terdeteksi otomatis. **Usulan:** Tambahkan unit test untuk `AuthNotifier` (sukses, gagal, logout), `routeFromMessage`, dan `maskToken`. | **Diterapkan** (total menjadi 12 test hijau) |
| 6 | **Keterbacaan & Otomatisasi (Saran)** | `lib/`, `test/`, `.github/workflows/ci.yml` | **Observasi:** 9 dari 23 file belum terformat `dart format` dan belum ada CI workflow untuk menolak PR kotor. **Dampak:** Review manusia rawan terganggu masalah spasi dan kode bermasalah bisa lolos ke branch utama. **Usulan:** Jalankan `dart format lib test` dan tambahkan `.github/workflows/ci.yml` dengan `dart format`, `flutter analyze`, dan `flutter test`. | **Diterapkan** |

---

## 3. Catatan Peer Review Pasangan (Diisi Saat Sesi Review GitHub)

- **Reviewer sejawat:** _(isi nama/username GitHub pasangan saat PR dibuka)_
- **Link Issue & PR:** _(isi link issue & PR GitHub setelah push branch `develop` dan `fix/mid-review-campus-notify`)_
- **Keputusan awal:** `Request changes` (temuan #1, #4, #5 wajib diperbaiki sebelum merge)
- **Keputusan akhir setelah tindak lanjut:** `Approve` (menunggu verifikasi pasangan pada PR GitHub)

