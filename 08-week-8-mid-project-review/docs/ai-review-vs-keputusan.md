# AI Challenge: AI Review vs Keputusan Final — Minggu 8

Referensi: [Codelab #08 — AI Challenge](https://jti-polinema.github.io/flutter-codelab/08-minggu-8-mid-project-review-code-review/index.html#5)

---

## 1. Prompt yang Digunakan

```text
Review PR Flutter ini sebagai senior Flutter dev.
Konteks: feature-first Clean Architecture (presentation -> domain <- data),
Riverpod, GoRouter, SQLite + Dio.
Fokus: kebenaran, arsitektur, dan test. Abaikan style.
Berikan 5 temuan teratas + level (blocker/saran)
+ alasan + usulan potongan kode perbaikan.
```

---

## 2. Output Awal AI (5 Temuan Teratas)

1. **[Blocker] Error login tertelan diam-diam di `LoginPage._handleLogin` (`login_page.dart` + `auth_providers.dart`).**
   `AuthNotifier.login` memakai `AsyncValue.guard` yang menyimpan error di `state`, sehingga tidak pernah melempar exception. Blok `try/catch` di `LoginPage` menjadi *dead code* dan banner `_errorMessage` tidak pernah muncul.
   *Usulan AI:* hapus `try/catch` dan tampilkan error dari `ref.watch(authStateProvider).hasError`.

2. **[Blocker] `HomePage` mengimpor dan memanggil `PushService` langsung (`home_page.dart:30`).**
   Widget `HomePage` memanggil `PushService.initFcmToken(...)` di `initState` dan mendefinisikan `_mask()` di widget, melanggar pemisahan tanggung jawab presentation vs infrastruktur.
   *Usulan AI:* injeksikan initializer FCM lewat provider Riverpod dan pindahkan masking token ke helper murni.

3. **[Saran] `PushService` mengabaikan `routeFromMessage` (`push_service.dart:72, 90, 97`).**
   `PushService` membaca `message.data['route'] ?? '/'` langsung, padahal sudah ada `routeFromMessage` untuk menormalkan route kosong atau tanpa awalan `/`.
   *Usulan AI:* ganti dengan `routeFromMessage(message.data)`.

4. **[Saran] Buat interface `PushRepository` di `domain/repositories/` yang mengembalikan stream `RemoteMessage` (`firebase_messaging`).**
   AI menyarankan agar fitur `home` disamakan strukturnya dengan `auth` dan `announcements` dengan kontrak repository yang mengekspos `Stream<RemoteMessage>` di folder `domain/`.

5. **[Saran] Ganti semua import `package:flutter/material.dart` ke `package:material_ui/material_ui.dart` dan tambahkan `fpdart` untuk `Either<Failure, T>`.**
   AI melihat 4 info `deprecated_member_use` dari `flutter analyze` di Flutter 3.50.1 serta `Failure` yang belum dipakai di repository, lalu menyarankan migrasi langsung import ke `material_ui` dan penambahan package `fpdart`.

---

## 3. Verifikasi & Keputusan Final (Usulan AI vs Keputusan Final)

| # | Temuan AI | Bukti Verifikasi (Grep / Inspeksi / Test) | Keputusan Final | Alasan Teknis |
|---|---|---|---|---|
| 1 | Error login tertelan (`LoginPage` vs `AuthNotifier`) | **Terbukti.** Inspeksi `auth_providers.dart` L30 (`AsyncValue.guard`) vs `login_page.dart` L33–42 (`try/catch` tidak terjangkau). | **Diterima** | Bug kebenaran nyata. Diperbaiki dengan membaca `authState.hasError` di `LoginPage.build()` dan diverifikasi lewat test `AuthNotifier` login gagal di `test/auth_notifier_test.dart`. |
| 2 | `HomePage` melanggar isolasi layer (`PushService`) | **Terbukti.** `rg "PushService" lib -g "**/presentation/**"` awalnya menghasilkan `home_page.dart:30`. | **Diterima** | Pelanggaran arsitektur nyata. Diperbaiki via `fcmTokenInitializerProvider` (`lib/messaging/push_providers.dart`) + `maskToken` (`lib/core/token_mask.dart`). Setelah perbaikan, `rg` menghasilkan **0 hasil**. |
| 3 | `PushService` mengabaikan `routeFromMessage` | **Terbukti.** Inspeksi `push_service.dart` L72, L90, L97 menunjukkan `message.data['route'] ?? '/'`. | **Diterima** | Mencegah crash `GoRouter` saat payload tidak diawali `/`. Diperbaiki memakai `routeFromMessage(message.data)` dan diuji di `test/route_from_message_test.dart`. |
| 4 | Ekspose `Stream<RemoteMessage>` di `domain/repositories/` | **Melanggar dependency rule.** `RemoteMessage` berasal dari `package:firebase_messaging`. | **Ditolak** | Mengimpor `firebase_messaging` ke folder `domain/` melanggar *dependency rule* Clean Architecture (domain harus murni Dart, terbukti dengan `rg` harus tetap 0 hasil). Infrastruktur FCM cukup dibungkus callback provider di `lib/messaging/`. |
| 5 | Migrasi ke `package:material_ui/material_ui.dart` & tambah `fpdart` | **Cek `pubspec.yaml` & CI:** `material_ui` tidak terdaftar sebagai direct dependency di `pubspec.yaml` (hanya transitif di Flutter 3.50.1) dan belum tentu tersedia di versi Flutter SDK lain di CI. | **Ditolak sebagian** | Mengganti import ke `material_ui` tanpa menambahkannya di `pubspec.yaml` memicu warning `depend_on_referenced_packages` dan berisiko gagal build di Flutter SDK `< 3.47`. Solusi aman: tambah `// ignore: deprecated_member_use` pada 4 import `material.dart`. Penambahan `fpdart` juga ditolak untuk mencegah *over-engineering* dan perubahan dependency baru saat mid-review. |

---

## 4. Ringkasan Bukti AI Verification Checklist

- [x] **Minimal 2 temuan AI terbukti benar dengan bukti:** Temuan #1, #2, dan #3 terbukti lewat inspeksi kode, `rg`, dan unit test baru.
- [x] **Minimal 1 temuan AI ditolak dengan alasan tertulis:** Temuan #4 ditolak karena melanggar *dependency rule* (`domain` mengimpor `firebase_messaging`), dan Temuan #5 ditolak karena risiko kompabilitas SDK/dependency baru.
- [x] **Verifikasi mesin setelah keputusan final:** `dart format --output=none --set-exit-if-changed lib test` (0 changed), `flutter analyze` (`No issues found!`), `flutter test` (`+12: All tests passed!`).

