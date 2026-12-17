import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../features/announcements/domain/entities/announcement.dart';

/// Abstraksi penyimpanan aman API Key agar mudah di-mock saat unit/widget test.
abstract interface class AiKeyStore {
  Future<String?> readApiKey();
  Future<void> saveApiKey(String key);
  Future<void> clearApiKey();
}

class SecureAiKeyStore implements AiKeyStore {
  const SecureAiKeyStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _apiKeyStorageKey = 'ai_api_key';

  @override
  Future<String?> readApiKey() => _storage.read(key: _apiKeyStorageKey);

  @override
  Future<void> saveApiKey(String key) =>
      _storage.write(key: _apiKeyStorageKey, value: key.trim());

  @override
  Future<void> clearApiKey() => _storage.delete(key: _apiKeyStorageKey);
}

class AiResult {
  const AiResult({required this.text, this.fromCache = false});

  final String text;
  final bool fromCache;
}

/// Service komunikasi LLM API (Gemini) dengan penyimpanan key aman,
/// sanitasi data sensitif, cache lokal hemat biaya, dan dukungan streaming.
class AiService {
  AiService({
    AiKeyStore? keyStore,
    http.Client? httpClient,
    this.streamChunkDelay = const Duration(milliseconds: 25),
    this.maxRequestsPerSession = 20,
  }) : _keyStore = keyStore ?? const SecureAiKeyStore(),
       _httpClient = httpClient ?? http.Client();

  final AiKeyStore _keyStore;
  final http.Client _httpClient;
  final Duration streamChunkDelay;
  final int maxRequestsPerSession;

  static const int maxCacheEntries = 50;
  final Map<String, String> _responseCache = {};
  int _requestCount = 0;

  static const String apiUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  static const String systemPrompt =
      'Kamu asisten kampus JTI Polinema yang ramah. '
      'Jawab dalam Bahasa Indonesia secara ringkas (maksimal 2-3 kalimat) '
      'berdasarkan konteks pengumuman kampus. '
      'Jangan meminta atau menampilkan data pribadi seperti NIK, nomor telepon, atau token.';

  static final RegExp _emailPattern = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );
  static final RegExp _phonePattern = RegExp(r'(\+62|62|0)8[1-9][0-9]{7,11}');
  static final RegExp _nikPattern = RegExp(r'\b\d{16}\b');

  /// Menyensor PII (email, nomor HP, NIK 16 digit) sebelum dikirim ke cloud AI.
  static String sanitizeUserPrompt(String input) {
    return input
        .trim()
        .replaceAll(_emailPattern, '[EMAIL_DISENSOR]')
        .replaceAll(_phonePattern, '[NO_HP_DISENSOR]')
        .replaceAll(_nikPattern, '[NIK_DISENSOR]');
  }

  Future<bool> hasApiKey() async {
    final key = await _keyStore.readApiKey();
    return key != null && key.trim().isNotEmpty;
  }

  Future<void> saveApiKey(String key) => _keyStore.saveApiKey(key);

  Future<void> clearApiKey() => _keyStore.clearApiKey();

  /// Mengirim pertanyaan ke LLM API dengan cache lokal & guard biaya sesi.
  Future<AiResult> ask(
    String question, {
    List<Announcement> announcements = const [],
  }) async {
    final sanitized = sanitizeUserPrompt(question);
    if (sanitized.isEmpty) {
      throw Exception('Pertanyaan tidak boleh kosong.');
    }

    final cacheKey = sanitized.toLowerCase();
    final cached = _responseCache[cacheKey];
    if (cached != null) {
      return AiResult(text: cached, fromCache: true);
    }

    final apiKey = await _keyStore.readApiKey();
    if (apiKey == null || apiKey.trim().isEmpty) {
      throw Exception(
        'API key belum diatur. Silakan isi di pengaturan atau gunakan mode offline.',
      );
    }

    if (_requestCount >= maxRequestsPerSession) {
      throw Exception(
        'Batas pemakaian sesi tercapai ($maxRequestsPerSession request). Gunakan mode offline.',
      );
    }

    final contextLines = announcements
        .map((a) => '- [${a.category}] ${a.title} (${a.date}): ${a.body}')
        .join('\n');

    final promptPayload =
        '$systemPrompt\n\n'
        'Konteks Pengumuman Kampus:\n$contextLines\n\n'
        'Pertanyaan Pengguna: $sanitized';

    _requestCount++;
    final response = await _httpClient.post(
      Uri.parse('$apiUrl?key=${apiKey.trim()}'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': promptPayload},
            ],
          },
        ],
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Gagal memanggil AI API (HTTP ${response.statusCode}).');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>?;
    final first = candidates != null && candidates.isNotEmpty
        ? candidates.first
        : null;
    final content = first is Map<String, dynamic>
        ? first['content'] as Map<String, dynamic>?
        : null;
    final parts = content?['parts'] as List<dynamic>?;
    final answer = (parts != null && parts.isNotEmpty && parts.first is Map)
        ? (parts.first['text'] as String?)?.trim()
        : null;

    if (answer == null || answer.isEmpty) {
      throw Exception('Respons AI kosong atau tidak valid.');
    }

    if (_responseCache.length >= maxCacheEntries) {
      _responseCache.remove(_responseCache.keys.first);
    }
    _responseCache[cacheKey] = answer;
    return AiResult(text: answer);
  }

  /// Memancarkan respons secara bertahap (streaming UX) setelah respons diterima.
  Stream<AiResult> askStream(
    String question, {
    List<Announcement> announcements = const [],
  }) async* {
    final result = await ask(question, announcements: announcements);
    if (result.fromCache || streamChunkDelay == Duration.zero) {
      yield result;
      return;
    }

    final words = result.text.split(' ');
    final buffer = StringBuffer();
    for (var i = 0; i < words.length; i++) {
      if (i > 0) buffer.write(' ');
      buffer.write(words[i]);
      yield AiResult(text: buffer.toString(), fromCache: result.fromCache);
      if (i < words.length - 1) {
        await Future<void>.delayed(streamChunkDelay);
      }
    }
  }

  /// Fallback lokal saat AI API error, sibuk, atau offline.
  String fallbackReply(
    String question, {
    required List<Announcement> announcements,
  }) {
    final normalized = sanitizeUserPrompt(question).toLowerCase();
    final keywords = normalized
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 3)
        .toList();

    final scored =
        announcements
            .map((a) {
              final hay = '${a.title} ${a.category} ${a.body}'.toLowerCase();
              final score = keywords.where(hay.contains).length;
              return (item: a, score: score);
            })
            .where((entry) => entry.score > 0)
            .toList()
          ..sort((a, b) => b.score.compareTo(a.score));

    if (scored.isEmpty) {
      if (announcements.isEmpty) {
        return '[Mode Offline] Belum ada data pengumuman lokal yang tersedia.';
      }
      final summary = announcements
          .take(2)
          .map((a) => '• ${a.title}')
          .join('\n');
      return '[Mode Offline] Layanan AI tidak tersedia. Ringkasan pengumuman lokal:\n$summary';
    }

    final top = scored.first.item;
    return '[Mode Offline] Berdasarkan pengumuman "${top.title}" (${top.date}): ${top.body}';
  }
}
