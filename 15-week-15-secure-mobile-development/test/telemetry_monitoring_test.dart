// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week_15_secure_mobile_development/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:week_15_secure_mobile_development/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:week_15_secure_mobile_development/messaging/push_providers.dart';
import 'package:week_15_secure_mobile_development/monitoring/telemetry_service.dart';
import 'package:week_15_secure_mobile_development/pages/home_page.dart';

class _FakeTelemetryClient implements TelemetryClient {
  final List<({String name, Map<String, Object> parameters})> events = [];
  final List<({String error, bool fatal})> errors = [];

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  }) async {
    events.add((name: name, parameters: parameters));
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    bool fatal = false,
  }) async {
    errors.add((error: error.toString(), fatal: fatal));
  }
}

void main() {
  group('TelemetryService (Analytics & Crashlytics)', () {
    test('sanitizeLogText menyensor token, email, nomor HP, dan NIK', () {
      const raw =
          'Gagal Bearer abc.xyz.123 oleh salma@polinema.ac.id HP 081234567890 NIK 3573010101010001';
      final clean = TelemetryService.sanitizeLogText(raw);

      expect(clean, contains('[TOKEN_DISENSOR]'));
      expect(clean, contains('[EMAIL_DISENSOR]'));
      expect(clean, contains('[NO_HP_DISENSOR]'));
      expect(clean, contains('[NIK_DISENSOR]'));
      expect(clean, isNot(contains('abc.xyz.123')));
      expect(clean, isNot(contains('salma@polinema.ac.id')));
      expect(clean, isNot(contains('081234567890')));
    });

    test(
      'sanitizeParameters menghapus key sensitif dan menjaga parameter aman',
      () {
        final safe = TelemetryService.sanitizeParameters({
          'screen_name': 'home',
          'app_version': '1.2.0+3',
          'email': 'salma@polinema.ac.id',
          'token': 'secret-jwt',
          'password': 'password123',
        });

        expect(safe, {'screen_name': 'home', 'app_version': '1.2.0+3'});
        expect(safe.containsKey('email'), isFalse);
        expect(safe.containsKey('token'), isFalse);
        expect(safe.containsKey('password'), isFalse);
      },
    );

    test('logBetaFeedback mengirim event beta_feedback_sent dan recordNonFatal menyensor PII', () async {
      final client = _FakeTelemetryClient();
      final service = TelemetryService(client);

      await service.logBetaFeedback(screenName: 'home');
      await service.recordNonFatal(
        Exception('Timeout user salma@polinema.ac.id token mock-access-123'),
      );

      expect(client.events, hasLength(1));
      expect(client.events.first.name, 'beta_feedback_sent');
      expect(client.events.first.parameters['screen_name'], 'home');
      expect(client.events.first.parameters['app_version'], '1.2.0+3');

      expect(client.errors, hasLength(1));
      expect(client.errors.first.fatal, isFalse);
      expect(client.errors.first.error, contains('[EMAIL_DISENSOR]'));
      expect(client.errors.first.error, contains('[TOKEN_DISENSOR]'));
      expect(
        client.errors.first.error,
        isNot(contains('salma@polinema.ac.id')),
      );
    });
  });

  group('HomePage beta telemetry UI', () {
    testWidgets(
      'tombol Beta Feedback & Non-Fatal Test mencatat event ke TelemetryService',
      (tester) async {
        tester.view.physicalSize = const Size(412, 860);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeClient = _FakeTelemetryClient();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              announcementRepositoryProvider.overrideWithValue(
                AnnouncementRepositoryImpl(),
              ),
              fcmTokenInitializerProvider.overrideWithValue(
                ({required onToken}) async => onToken('beta-fcm-token-123456'),
              ),
              telemetryClientProvider.overrideWithValue(fakeClient),
            ],
            child: const MaterialApp(home: HomePage()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('beta_feedback_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('beta_feedback_snackbar')), findsOneWidget);
        expect(fakeClient.events.single.name, 'beta_feedback_sent');

        await tester.tap(find.byKey(const Key('non_fatal_test_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('non_fatal_snackbar')), findsOneWidget);
        expect(fakeClient.errors, hasLength(1));
        expect(fakeClient.errors.single.fatal, isFalse);
      },
    );
  });
}
