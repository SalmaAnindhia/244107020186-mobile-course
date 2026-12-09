# AI Log — Minggu 10: Integrasi Fitur AI

Referensi: [Codelab #10 | Integrasi Fitur AI](https://jti-polinema.github.io/flutter-codelab/10-minggu-10-ai-feature-integration/index.html)

Basis project: lanjutan **Campus Notification App** dari `09-week-9-ai-assisted-development` (tanpa menambahkan folder `android/` maupun file Gradle).

---

## 1. System Prompt & User Prompt yang Digunakan pada Fitur Chat AI

### System Prompt (`AiService.systemPrompt`)

```text
Kamu asisten kampus JTI Polinema yang ramah.
Jawab dalam Bahasa Indonesia secara ringkas (maksimal 2-3 kalimat)
berdasarkan konteks pengumuman kampus.
Jangan meminta atau menampilkan data pribadi seperti NIK, nomor telepon, atau token.
```

### Contoh User Prompt (Sebelum & Sesudah Sanitasi Privasi)

- **Input mentah pengguna:** `Kapan batas akhir KRS? Hubungi 081234567890 atau salma@polinema.ac.id NIK 3573010101010001`
- **Prompt setelah `AiService.sanitizeUserPrompt()`:** `Kapan batas akhir KRS? Hubungi [NO_HP_DISENSOR] atau [EMAIL_DISENSOR] NIK [NIK_DISENSOR]`
- **Konteks yang dikirim ke model:** ringkasan `AnnouncementRepository.getAll()` (judul, kategori, tanggal, isi pengumuman publik) — tanpa token auth, token FCM, atau kredensial pengguna.

---

## 2. Output Awal AI & Verifikasi / Perbaikan

### Output Awal yang Dihasilkan / Diusulkan AI

Pada draf awal dari codelab & AI assistant:
1. Contoh `AiService` di codelab memakai endpoint `gemini-pro:generateContent` dan langsung membaca `FlutterSecureStorage` di constructor tanpa abstraksi interface, sehingga sulit diuji pada `flutter test` tanpa platform channel.
2. Pada iterasi awal `fallbackReply`, pencocokan memakai `.any(hay.contains)` dan langsung mengambil `matches.first` tanpa skoring. Saat ditanya `"Ruang kuliah Pemrograman Mobile pindah ke mana?"`, kata `"mobile"` ikut cocok pada pengumuman Webinar sehingga yang muncul justru pengumuman webinar, bukan perubahan ruang kuliah.
3. Pada `HomePage`, `FloatingActionButton.extended("Tanya AI")` sempat menutupi bagian kanan kartu `DEBUG FCM` di layar sempit `412px`.

### Tindak Lanjut & Keputusan Teknis

| Aspek | Draf Awal AI | Keputusan & Perbaikan Akhir | Bukti Verifikasi |
|---|---|---|---|
| Penyimpanan API Key & Testabilitas | `FlutterSecureStorage` dipakai langsung di `AiService` | Abstraksi `AiKeyStore` (`SecureAiKeyStore` untuk runtime, `_InMemoryKeyStore` untuk test) + `http.Client` yang bisa di-inject | 6 unit & widget test pada `test/ai_chat_test.dart` lulus tanpa device/network |
| Endpoint Model | `gemini-pro:generateContent` | Diperbarui ke `gemini-2.5-flash:generateContent` dengan guard status HTTP != 200 dan validasi payload `candidates` | Terverifikasi lewat `MockClient` di `test/ai_chat_test.dart` |
| Privasi & Biaya | Belum ada sensor PII dan cache | Tambah `sanitizeUserPrompt` (email, HP, NIK 16 digit), cache respons per query ternormalisasi, dan batas `maxRequestsPerSession = 20` | Test membuktikan HTTP dipanggil 1x untuk 2 pertanyaan sama dan PII tersensor |
| Offline Fallback | `matches.first` tanpa urutan relevansi | Tambah skoring jumlah kata kunci cocok (`scored..sort(...)`) sehingga pengumuman paling relevan dipilih lebih dulu | Terverifikasi pada `screenshots/chat_offline_mode.png` |
| Tata Letak UI | FAB menutupi sisi kanan `DEBUG FCM` | Tambah padding kanan `132` pada pembungkus `DEBUG FCM` + `TextOverflow.ellipsis` | Terverifikasi pada `screenshots/home_ai_entry.png` |

---

## 3. Bukti Mesin Hijau (Setelah Edit Terakhir)

```text
> dart format --output=none --set-exit-if-changed lib test
Formatted 26 files (0 changed) in 0.39 seconds.

> flutter analyze
Analyzing 10-week-10-ai-feature-integration...
No issues found! (ran in 7.4s)

> flutter test
00:08 +21: All tests passed!
```

