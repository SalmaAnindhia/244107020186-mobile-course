import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:week_12_testing_quality_assurance/ai/ai_service.dart';
import 'package:week_12_testing_quality_assurance/features/ai_chat/presentation/providers/ai_chat_providers.dart';
import 'package:week_12_testing_quality_assurance/features/announcements/domain/entities/announcement.dart';
import 'package:week_12_testing_quality_assurance/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:week_12_testing_quality_assurance/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:week_12_testing_quality_assurance/features/chat_screen.dart';

class _InMemoryKeyStore implements AiKeyStore {
  _InMemoryKeyStore([this._key]);
  String? _key;

  @override
  Future<void> clearApiKey() async => _key = null;

  @override
  Future<String?> readApiKey() async => _key;

  @override
  Future<void> saveApiKey(String key) async => _key = key.trim();
}

class _FakeAnnouncementRepo implements AnnouncementRepository {
  static const items = [
    Announcement(
      id: '1',
      title: 'Batas Akhir Pengisian KRS Semester Ganjil',
      category: 'Akademik',
      date: '08 Oktober 2026',
      body: 'Batas akhir pengisian KRS adalah Jumat, 10 Oktober 2026 pukul 23.59 WIB.',
    ),
    Announcement(
      id: '3',
      title: 'Perubahan Ruang Kuliah Pemrograman Mobile',
      category: 'Jadwal Kuliah',
      date: 'Hari ini, 12:45 WIB',
      body: 'Dipindahkan ke Lab JTI Gedung Presisi Lt. 6 Ruang A2 pukul 13.00 WIB.',
    ),
  ];

  @override
  Future<List<Announcement>> getAll() async => items;

  @override
  Future<List<Announcement>> fetchPage({
    required int page,
    int pageSize = 10,
  }) async {
    final start = (page - 1) * pageSize;
    if (start >= items.length) return const [];
    final end = (start + pageSize).clamp(0, items.length);
    return items.sublist(start, end);
  }

  @override
  Future<Announcement> getById(String id) async =>
      items.firstWhere((e) => e.id == id, orElse: () => items.first);
}

void main() {
  group('AiService', () {
    test('sanitizeUserPrompt menyensor email, nomor HP, dan NIK', () {
      const raw =
          'Hubungi 081234567890 atau salma@polinema.ac.id NIK 3573010101010001';
      final clean = AiService.sanitizeUserPrompt(raw);

      expect(clean, contains('[NO_HP_DISENSOR]'));
      expect(clean, contains('[EMAIL_DISENSOR]'));
      expect(clean, contains('[NIK_DISENSOR]'));
      expect(clean, isNot(contains('081234567890')));
      expect(clean, isNot(contains('salma@polinema.ac.id')));
    });

    test(
      'ask memakai API key, memanggil HTTP 1x, dan cache pertanyaan sama',
      () async {
        var callCount = 0;
        final client = MockClient((request) async {
          callCount++;
          expect(request.url.queryParameters['key'], 'secret-test-key');
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': 'Batas akhir KRS adalah 10 Oktober 2026 pukul 23.59 WIB.',
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final service = AiService(
          keyStore: _InMemoryKeyStore('secret-test-key'),
          httpClient: client,
          streamChunkDelay: Duration.zero,
        );

        final first = await service.ask(
          'Kapan batas akhir KRS?',
          announcements: _FakeAnnouncementRepo.items,
        );
        expect(first.fromCache, isFalse);
        expect(first.text, contains('10 Oktober 2026'));

        final second = await service.ask(
          '  kapan batas akhir krs? ',
          announcements: _FakeAnnouncementRepo.items,
        );
        expect(second.fromCache, isTrue);
        expect(callCount, 1);
      },
    );

    test(
      'ask gagal bila API key kosong & fallbackReply membaca data lokal',
      () async {
        final service = AiService(
          keyStore: _InMemoryKeyStore(),
          httpClient: MockClient((_) async => http.Response('{}', 500)),
          streamChunkDelay: Duration.zero,
        );

        await expectLater(() => service.ask('Info KRS?'), throwsException);

        final fallback = service.fallbackReply(
          'Kapan batas KRS?',
          announcements: _FakeAnnouncementRepo.items,
        );
        expect(fallback, contains('[Mode Offline]'));
        expect(fallback, contains('10 Oktober 2026'));
      },
    );

    test('askStream memancarkan respons bertahap', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'Halo mahasiswa JTI'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final service = AiService(
        keyStore: _InMemoryKeyStore('key-1'),
        httpClient: client,
        streamChunkDelay: const Duration(milliseconds: 1),
      );

      final chunks = await service.askStream('Halo').toList();
      expect(chunks.map((c) => c.text).toList(), [
        'Halo',
        'Halo mahasiswa',
        'Halo mahasiswa JTI',
      ]);
    });
  });

  group('ChatScreen widget', () {
    testWidgets('mengirim pertanyaan dan menampilkan respons AI', (
      tester,
    ) async {
      final keyStore = _InMemoryKeyStore('valid-key');
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'Kelas dipindah ke Lab JTI Ruang A2.'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final service = AiService(
        keyStore: keyStore,
        httpClient: client,
        streamChunkDelay: Duration.zero,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            announcementRepositoryProvider.overrideWithValue(
              _FakeAnnouncementRepo(),
            ),
            aiKeyStoreProvider.overrideWithValue(keyStore),
            aiServiceProvider.overrideWithValue(service),
          ],
          child: const MaterialApp(home: ChatScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('chat_input_field')),
        'Ruang mobile pindah ke mana?',
      );
      await tester.tap(find.byKey(const Key('chat_send_button')));
      await tester.pumpAndSettle();

      expect(find.text('Ruang mobile pindah ke mana?'), findsOneWidget);
      expect(find.text('Kelas dipindah ke Lab JTI Ruang A2.'), findsOneWidget);
    });

    testWidgets(
      'ketika API error tampil AlertDialog fallback dan bisa pakai Mode Offline',
      (tester) async {
        final keyStore = _InMemoryKeyStore();
        final service = AiService(
          keyStore: keyStore,
          httpClient: MockClient((_) async => http.Response('err', 503)),
          streamChunkDelay: Duration.zero,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              announcementRepositoryProvider.overrideWithValue(
                _FakeAnnouncementRepo(),
              ),
              aiKeyStoreProvider.overrideWithValue(keyStore),
              aiServiceProvider.overrideWithValue(service),
            ],
            child: const MaterialApp(home: ChatScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('chat_input_field')),
          'Kapan batas KRS?',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('ai_fallback_dialog')), findsOneWidget);
        expect(find.text('Layanan AI Sibuk'), findsOneWidget);

        await tester.tap(find.byKey(const Key('fallback_offline_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('ai_fallback_dialog')), findsNothing);
        expect(find.text('Mode Offline'), findsOneWidget);
        expect(
          find.textContaining('Batas akhir pengisian KRS'),
          findsOneWidget,
        );
      },
    );
  });
}
