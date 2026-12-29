// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:week_15_secure_mobile_development/ai/ai_service.dart';
import 'package:week_15_secure_mobile_development/data/auth_repository.dart';
import 'package:week_15_secure_mobile_development/data/token_store.dart';
import 'package:week_15_secure_mobile_development/features/ai_chat/presentation/providers/ai_chat_providers.dart';
import 'package:week_15_secure_mobile_development/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:week_15_secure_mobile_development/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:week_15_secure_mobile_development/main.dart';
import 'package:week_15_secure_mobile_development/messaging/push_providers.dart';
import 'package:week_15_secure_mobile_development/providers/auth_provider.dart';

class _IntegrationTokenStore implements TokenStore {
  String? _access;
  String? _refresh;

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
    _access = null;
    _refresh = null;
  }
}

class _IntegrationAuthRepo implements AuthRepository {
  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    return AuthSession(access: 'it-acc-$email', refresh: 'it-ref-$email');
  }

  @override
  Future<String> refresh(String refreshToken) async => 'it-renewed';
}

class _IntegrationKeyStore implements AiKeyStore {
  @override
  Future<void> clearApiKey() async {}
  @override
  Future<String?> readApiKey() async => null;
  @override
  Future<void> saveApiKey(String key) async {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'alur utama: login -> cari pengumuman -> buka detail -> tanya AI offline -> logout',
    (tester) async {
      tester.view.physicalSize = const Size(412, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(_IntegrationTokenStore()),
          authRepositoryProvider.overrideWithValue(_IntegrationAuthRepo()),
          announcementRepositoryProvider.overrideWithValue(
            AnnouncementRepositoryImpl(),
          ),
          fcmTokenInitializerProvider.overrideWithValue(
            ({required onToken}) async => onToken('it-fcm-token-123456'),
          ),
          aiKeyStoreProvider.overrideWithValue(_IntegrationKeyStore()),
          aiServiceProvider.overrideWithValue(
            AiService(
              keyStore: _IntegrationKeyStore(),
              httpClient: MockClient((_) async => http.Response('err', 503)),
              streamChunkDelay: Duration.zero,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authStateProvider.future);
      final authListenable = ValueNotifier<int>(0);
      addTearDown(authListenable.dispose);
      container.listen(authStateProvider, (_, _) => authListenable.value++);

      final router = createAppRouter(container, authListenable);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: CampusNotifyApp(router: router),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Belum login -> diarahkan ke LoginPage
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);

      // 2. Isi kredensial uji dan masuk ke akun
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'tester@example.ac.id',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'secret123',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Batas Akhir Pengisian KRS Semester Ganjil'),
        findsOneWidget,
      );

      // 3. Cari pengumuman & verifikasi empty state + reset
      await tester.enterText(
        find.byKey(const Key('search_announcement_field')),
        'tidak-ada',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('empty_search_state')), findsOneWidget);

      await tester.tap(find.byKey(const Key('reset_search_button')));
      await tester.pumpAndSettle();

      // 4. Buka detail pengumuman #1 lalu kembali
      await tester.tap(find.text('Batas Akhir Pengisian KRS Semester Ganjil'));
      await tester.pumpAndSettle();
      expect(find.text('Detail Pengumuman'), findsOneWidget);
      expect(find.text('ID: 1'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // 5. Buka Asisten Kampus AI dan gunakan Mode Offline
      await tester.tap(find.byKey(const Key('fab_tanya_ai')));
      await tester.pumpAndSettle();
      expect(find.text('Asisten Kampus AI'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('chat_input_field')),
        'Kapan batas KRS?',
      );
      await tester.tap(find.byKey(const Key('chat_send_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fallback_offline_button')));
      await tester.pumpAndSettle();
      expect(find.text('Mode Offline'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // 6. Logout kembali ke LoginPage
      await tester.tap(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    },
  );
}
