# Review Checklist & Audit Tengah Semester — Minggu 8

Referensi: [Codelab #08 — Mid Project Review & Code Review](https://jti-polinema.github.io/flutter-codelab/08-minggu-8-mid-project-review-code-review/index.html)

---

## 1. Audit Riwayat Git (Praktikum 1)

Pemeriksaan dilakukan pada root repository `244107020186-mobile-course` sebelum perbaikan:

```text
git log --oneline -15
git branch -a
git status
```

### Temuan Audit

| Kategori | Temuan di Repository | Status |
|---|---|---|
| Branching | Hanya ada branch `* main` dan `remotes/origin/main`; belum ada `develop`, `feature/*`, atau `fix/*` | Perlu dibuat `develop` & branch kerja per fitur/fix |
| Commit langsung ke `main` | Seluruh commit minggu 1–7 masuk langsung ke `main` | Ke depan masuk via PR ke `develop` |
| Pesan commit | Banyak pesan samar (`ss`, `fixx`, `fixxx`, `laporan`, `laporan fix`, `laporan fixx`, `praktikum+laporan`, `menambah foto`) | Perlu format Conventional Commits |
| File sensitif / artefak | `07-week-7-clean-architecture/android/app/google-services.json` ikut ter-commit pada `3870fb5` padahal README menyatakan file tidak disertakan; file crash log `hs_err_pid*.log` & `replay_pid*.log` sudah ter-ignore oleh `*.log` di `.gitignore`, namun `pubspec.lock` sempat berubah saat `flutter pub get` | Perlu perhatian sebelum release |

### Simulasi Perbaikan Pesan Commit (Sebelum vs Sesudah)

| Commit Lama | Pesan Lama | Pesan Konvensional (Sesudah) | Alasan |
|---|---|---|---|
| `ff33f12` | `ss` | `docs(week7): tambah tangkapan layar hasil uji aplikasi` | Menjelaskan tipe (`docs`), scope (`week7`), dan isi perubahan secara spesifik |
| `3870fb5` | `praktikum+laporan` | `refactor(week7): terapkan feature-first clean architecture campus_notify` | Menjelaskan tipe (`refactor`), scope (`week7`), dan inti perubahan arsitektur |
| `b6281a6` | `fixxx` | `fix(week3): perbaiki navigasi dan state form pada tugas` | Menjelaskan apa yang diperbaiki dan di modul mana, sehingga mudah ditelusuri bila perlu `git revert` |

---

## 2. Pemeriksaan Sterilitas Layer (Minggu 7 -> Minggu 8)

Dijalankan dari `07-week-7-clean-architecture/` menggunakan `rg`:

```powershell
rg "Dio\(|openDatabase|getDatabasesPath|FlutterSecureStorage|SharedPreferences\.getInstance|jsonDecode" lib -g "**/presentation/**"
rg "import 'package:(flutter|dio|sqflite|firebase)" lib -g "**/domain/**" -g "lib/core/**"
rg "PushService" lib -g "**/presentation/**"
```

| Pemeriksaan | Folder | Sebelum Review | Sesudah Perbaikan |
|---|---|---|---|
| Widget menyentuh Dio / database / storage / `jsonDecode` | `presentation` | 0 hasil | **0 hasil** |
| Import Flutter / Dio / SQLite / Firebase | `domain` & `core` | 0 hasil | **0 hasil** |
| Widget mengimpor/memanggil `PushService` langsung | `presentation` | **1 hasil** (`home_page.dart:30`) | **0 hasil** (dipindah via `fcmTokenInitializerProvider`) |

---

## 3. Pemeriksaan Mesin (Static Analysis, Formatter, Test, CI)

| Pemeriksaan | Perintah | Hasil |
|---|---|---|
| Formatter | `dart format --output=none --set-exit-if-changed lib test` | Sebelumnya 9 file gagal format; sesudah format: **Formatted 27 files (0 changed)** (exit code 0) |
| Static analysis | `flutter analyze` | Sebelumnya 4 info `deprecated_member_use`; sesudah perbaikan: **No issues found!** (ran in 9.6s) |
| Unit test | `flutter test` | Sebelumnya 4 test lulus; sesudah penambahan test: **+12: All tests passed!** |
| CI GitHub Actions | `.github/workflows/ci.yml` | Dibuat untuk menjalankan `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`, dan `flutter test` pada setiap `pull_request` |

---

## 4. Checklist Kesiapan Tengah Semester

- [x] Struktur feature-first (`auth`, `announcements`, `home`) + infrastruktur lintas fitur (`messaging`) terverifikasi bersih dengan `rg`.
- [x] `flutter analyze` bersih (`No issues found!`).
- [x] `dart format --output=none --set-exit-if-changed lib test` bersih (`0 changed`).
- [x] `flutter test` hijau (`12/12` lulus, termasuk skenario gagal login, logout, sanitasi `routeFromMessage`, dan `maskToken`).
- [x] Workflow CI `.github/workflows/ci.yml` tersedia untuk menolak PR kotor.
- [x] Dokumentasi review (`docs/review-checklist.md`, `docs/peer-review-notes.md`, `docs/ai-review-vs-keputusan.md`) dan `README.md` terisi.
- [ ] Langkah GitHub oleh mahasiswa/pasangan: push branch `develop` & `fix/*`, buka PR ke `develop`, lakukan peer review & merge di GitHub, lalu simpan tangkapan layar PR/CI ke `screenshots/`.

