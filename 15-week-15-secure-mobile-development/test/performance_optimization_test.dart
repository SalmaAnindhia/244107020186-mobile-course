import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:week_15_secure_mobile_development/ai/ai_service.dart';
import 'package:week_15_secure_mobile_development/data/api_client.dart';
import 'package:week_15_secure_mobile_development/data/auth_repository.dart';
import 'package:week_15_secure_mobile_development/data/token_store.dart';
import 'package:week_15_secure_mobile_development/features/ai_chat/presentation/providers/ai_chat_providers.dart';
import 'package:week_15_secure_mobile_development/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:week_15_secure_mobile_development/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:week_15_secure_mobile_development/features/chat_screen.dart';
import 'package:week_15_secure_mobile_development/messaging/push_providers.dart';
import 'package:week_15_secure_mobile_development/pages/home_page.dart';

class _MemKeyStore implements AiKeyStore {
  _MemKeyStore([this._key]);
  String? _key;
  @override
  Future<void> clearApiKey() async => _key = null;
  @override
  Future<String?> readApiKey() async => _key;
  @override
  Future<void> saveApiKey(String key) async => _key = key.trim();
}

class _FakeTokenStore implements TokenStore {
  @override
  Future<String?> readAccess() async => 'fake-access';
  @override
  Future<String?> readRefresh() async => 'fake-refresh';
  @override
  Future<void> save({required String access, required String refresh}) async {}
  @override
  Future<void> clear() async {}
}

class _CountingAdapter implements HttpClientAdapter {
  int requestCount = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    return ResponseBody.fromString(
      '{"ok":true}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  group('Repository Stale-While-Revalidate & Pagination', () {
    test('getAll memakai cache fresh dan tidak fetch ulang', () async {
      final repo = AnnouncementRepositoryImpl();
      final first = await repo.getAll();
      final second = await repo.getAll();

      expect(first, hasLength(24));
      expect(second, hasLength(24));
      expect(repo.remoteFetchCount, 1);
      expect(repo.cacheHitCount, 1);
    });

    test('cache stale langsung mengembalikan data lama lalu revalidate di background', () async {
      final cache = InMemoryAnnouncementCache(ttl: Duration.zero);
      final repo = AnnouncementRepositoryImpl(cache: cache);

      await repo.getAll();
      expect(repo.remoteFetchCount, 1);

      var revalidated = false;
      final stale = await repo.getAll(onRevalidated: (_) => revalidated = true);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(stale, hasLength(24));
      expect(revalidated, isTrue);
      expect(repo.remoteFetchCount, 2);
    });

    test('fetchPage membagi 24 item menjadi 10 + 10 + 4 + 0', () async {
      final repo = AnnouncementRepositoryImpl();
      expect(await repo.fetchPage(page: 1, pageSize: 10), hasLength(10));
      expect(await repo.fetchPage(page: 2, pageSize: 10), hasLength(10));
      expect(await repo.fetchPage(page: 3, pageSize: 10), hasLength(4));
      expect(await repo.fetchPage(page: 4, pageSize: 10), isEmpty);
    });
  });

  group('Dio Network Optimization', () {
    test('buildApiClient mengatur timeout, gzip, dan cache GET', () async {
      final adapter = _CountingAdapter();
      final dio = buildApiClient(_FakeTokenStore(), AuthRepository())
        ..httpClientAdapter = adapter;

      expect(dio.options.connectTimeout, const Duration(seconds: 10));
      expect(dio.options.receiveTimeout, const Duration(seconds: 15));
      expect(dio.options.headers['Accept-Encoding'], 'gzip');

      await dio.get<Map<String, dynamic>>('/announcements');
      await dio.get<Map<String, dynamic>>('/announcements');

      expect(adapter.requestCount, 1);
    });
  });

  group('Lazy Loading & Rebuild Benchmark', () {
    testWidgets(
      'HomePage memuat page 1 (10 item) lalu muat page 2 saat scroll',
      (tester) async {
        tester.view.physicalSize = const Size(412, 860);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = AnnouncementRepositoryImpl();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              announcementRepositoryProvider.overrideWithValue(repo),
              fcmTokenInitializerProvider.overrideWithValue(
                ({required onToken}) async => onToken('fake-fcm-token'),
              ),
            ],
            child: const MaterialApp(home: HomePage()),
          ),
        );
        await tester.pumpAndSettle();

        // Page 1 berisi 10 item; item #15 belum dimuat sebelum scroll
        expect(
          find.text('Batas Akhir Pengisian KRS Semester Ganjil'),
          findsOneWidget,
        );
        expect(
          find.text('Informasi Akademik & Kegiatan Kampus #15'),
          findsNothing,
        );

        await tester.scrollUntilVisible(
          find.text('Informasi Akademik & Kegiatan Kampus #15'),
          300,
          scrollable: find.descendant(
            of: find.byKey(const Key('paginated_announcement_list')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Informasi Akademik & Kegiatan Kampus #15'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'select() mencegah rebuild berulang pada HomePage dan dispose berjalan bersih',
      (tester) async {
        tester.view.physicalSize = const Size(412, 860);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final container = ProviderContainer(
          overrides: [
            announcementRepositoryProvider.overrideWithValue(
              AnnouncementRepositoryImpl(),
            ),
            fcmTokenInitializerProvider.overrideWithValue(
              ({required onToken}) async => onToken('fake-fcm-token'),
            ),
          ],
        );
        addTearDown(container.dispose);

        var hasQueryChanges = 0;
        container.listen<bool>(
          searchQueryProvider.select((q) => q.isNotEmpty),
          (_, _) => hasQueryChanges++,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: HomePage()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('search_announcement_field')),
          'm',
        );
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('search_announcement_field')),
          'mo',
        );
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('search_announcement_field')),
          'mob',
        );
        await tester.pumpAndSettle();

        // Perubahan empty -> non-empty hanya memicu 1x transisi select()
        expect(hasQueryChanges, 1);

        // Unmount halaman untuk memastikan controller ter-dispose tanpa error
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets('ChatScreen isolasi streaming hanya memperbarui list pesan', (
      tester,
    ) async {
      final keyStore = _MemKeyStore('key-1');
      final service = AiService(
        keyStore: keyStore,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'Satu dua tiga empat lima'},
                    ],
                  },
                },
              ],
            }),
            200,
          ),
        ),
        streamChunkDelay: const Duration(milliseconds: 5),
      );

      final container = ProviderContainer(
        overrides: [
          announcementRepositoryProvider.overrideWithValue(
            AnnouncementRepositoryImpl(),
          ),
          aiKeyStoreProvider.overrideWithValue(keyStore),
          aiServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);

      var loadingTransitions = 0;
      container.listen<bool>(
        aiChatControllerProvider.select((s) => s.isLoading),
        (_, _) => loadingTransitions++,
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ChatScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('chat_input_field')),
        'Tes streaming',
      );
      await tester.tap(find.byKey(const Key('chat_send_button')));
      await tester.pumpAndSettle();

      expect(find.text('Satu dua tiga empat lima'), findsOneWidget);
      // isLoading hanya berubah false -> true -> false (2x), meski 5 chunk masuk
      expect(loadingTransitions, 2);
    });
  });
}
