import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week_15_secure_mobile_development/core/app_config.dart';
import 'package:week_15_secure_mobile_development/data/api_client.dart';
import 'package:week_15_secure_mobile_development/data/auth_repository.dart';
import 'package:week_15_secure_mobile_development/data/token_store.dart';
import 'package:week_15_secure_mobile_development/pages/login_page.dart';
import 'package:week_15_secure_mobile_development/providers/auth_provider.dart';

class _FakeTokenStore implements TokenStore {
  String? _access;
  String? _refresh;
  bool clearCalled = false;

  @override
  Future<void> save({required String access, required String refresh}) async {
    _access = access;
    _refresh = refresh;
  }

  @override
  Future<String?> readAccess() async => _access;

  @override
  Future<String?> readRefresh() async => _refresh;

  @override
  Future<void> clear() async {
    clearCalled = true;
    _access = null;
    _refresh = null;
  }
}

class _FailingRefreshAuthRepo extends AuthRepository {
  @override
  Future<String> refresh(String refreshToken) async {
    throw Exception('Refresh token dicabut server');
  }
}

class _AuthStatusAdapter implements HttpClientAdapter {
  _AuthStatusAdapter({required this.statusSequence});
  final List<int> statusSequence;
  int callCount = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final code = statusSequence[callCount.clamp(0, statusSequence.length - 1)];
    callCount++;
    return ResponseBody.fromString(
      '{"status":$code}',
      code,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  group('TokenStore & Kredensial (M1 / M9)', () {
    test('FakeTokenStore menyimpan dan menghapus token saat logout', () async {
      final store = _FakeTokenStore();
      await store.save(access: 'acc-1', refresh: 'ref-1');
      expect(await store.readAccess(), 'acc-1');
      expect(await store.readRefresh(), 'ref-1');

      await store.clear();
      expect(await store.readAccess(), isNull);
      expect(await store.readRefresh(), isNull);
      expect(store.clearCalled, isTrue);
    });

    testWidgets(
      'LoginPage tidak menanamkan kredensial hardcoded di controller',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStoreProvider.overrideWithValue(_FakeTokenStore()),
            ],
            child: const MaterialApp(home: LoginPage()),
          ),
        );
        await tester.pumpAndSettle();

        final emailField = tester.widget<TextFormField>(
          find.byKey(const Key('login_email_field')),
        );
        final passField = tester.widget<TextFormField>(
          find.byKey(const Key('login_password_field')),
        );
        expect(emailField.controller?.text, isEmpty);
        expect(passField.controller?.text, isEmpty);

        // Uji negatif: submit form kosong harus ditolak
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Format email tidak valid'), findsOneWidget);
        expect(find.text('Kata sandi minimal 6 karakter'), findsOneWidget);
      },
    );
  });

  group('Keamanan Jaringan, TLS & Certificate Pinning (M5 / M8)', () {
    test('AppConfig mewajibkan HTTPS dan menolak URL HTTP cleartext', () {
      expect(AppConfig.isHttpsUrl(Uri.parse(AppConfig.apiBaseUrl)), isTrue);
      expect(AppConfig.isHttpsUrl(Uri.parse('http://insecure.test')), isFalse);
    });

    test(
      'uji negatif: buildApiClient menolak request HTTP tanpa TLS',
      () async {
        final adapter = _AuthStatusAdapter(statusSequence: [200]);
        final dio = buildApiClient(
          _FakeTokenStore(),
          AuthRepository(),
          baseUrl: 'http://insecure.example.test',
        )..httpClientAdapter = adapter;

        await expectLater(
          () => dio.get<dynamic>('/announcements'),
          throwsA(
            isA<DioException>().having(
              (e) => e.type,
              'type',
              DioExceptionType.badCertificate,
            ),
          ),
        );
        expect(adapter.callCount, 0);
      },
    );

    test(
      'endpoint /auth dan /me tidak di-cache pada cache GET lokal',
      () async {
        final adapter = _AuthStatusAdapter(statusSequence: [200, 200]);
        final dio = buildApiClient(_FakeTokenStore(), AuthRepository())
          ..httpClientAdapter = adapter;

        await dio.get<dynamic>('/me/profile');
        await dio.get<dynamic>('/me/profile');
        expect(adapter.callCount, 2);
      },
    );

    test(
      'uji negatif: 401 dengan refresh gagal menghapus seluruh token lokal',
      () async {
        final store = _FakeTokenStore();
        await store.save(access: 'expired-acc', refresh: 'revoked-ref');
        final adapter = _AuthStatusAdapter(statusSequence: [401]);
        final dio = buildApiClient(store, _FailingRefreshAuthRepo())
          ..httpClientAdapter = adapter;

        await expectLater(
          () => dio.get<dynamic>('/announcements'),
          throwsA(isA<DioException>()),
        );
        expect(store.clearCalled, isTrue);
        expect(await store.readAccess(), isNull);
        expect(await store.readRefresh(), isNull);
      },
    );

    test('buildPinnedDio menolak byte sertifikat invalid & memakai IOHttpClientAdapter', () {
      expect(() => buildPinnedDio([1, 2, 3]), throwsA(isA<TlsException>()));
      final dio = buildPinnedDio(const []);
      expect(dio.httpClientAdapter, isA<IOHttpClientAdapter>());
    });
  });
}
