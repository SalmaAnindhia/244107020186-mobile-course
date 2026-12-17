import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Kontrak telemetry agar Crashlytics & Analytics mudah diuji tanpa Firebase nyata.
abstract interface class TelemetryClient {
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  });

  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    bool fatal = false,
  });
}

class FirebaseTelemetryClient implements TelemetryClient {
  const FirebaseTelemetryClient();

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  }) async {
    await FirebaseAnalytics.instance.logEvent(
      name: name,
      parameters: parameters,
    );
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    bool fatal = false,
  }) async {
    await FirebaseCrashlytics.instance.recordError(error, stack, fatal: fatal);
  }
}

/// Service monitoring rilis beta dengan sanitasi PII & secret sebelum pengiriman.
class TelemetryService {
  const TelemetryService(this._client);

  final TelemetryClient _client;

  static const String appVersion = '1.2.0+3';

  static final RegExp _emailPattern = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );
  static final RegExp _phonePattern = RegExp(r'(\+62|62|0)8[1-9][0-9]{7,11}');
  static final RegExp _nikPattern = RegExp(r'\b\d{16}\b');
  static final RegExp _tokenPattern = RegExp(
    r'(Bearer\s+[A-Za-z0-9._-]+|mock-(access|refresh)-[^\s]+|AIza[0-9A-Za-z_-]+)',
  );

  static const Set<String> _blockedKeys = {
    'email',
    'password',
    'token',
    'access_token',
    'refresh_token',
    'api_key',
    'phone',
    'nik',
  };

  /// Menyensor kredensial & PII pada teks log sebelum dikirim ke Crashlytics/AI.
  static String sanitizeLogText(String raw) {
    return raw
        .replaceAll(_tokenPattern, '[TOKEN_DISENSOR]')
        .replaceAll(_emailPattern, '[EMAIL_DISENSOR]')
        .replaceAll(_phonePattern, '[NO_HP_DISENSOR]')
        .replaceAll(_nikPattern, '[NIK_DISENSOR]');
  }

  /// Memfilter parameter sensitif dari event Analytics.
  static Map<String, Object> sanitizeParameters(Map<String, Object> input) {
    final safe = <String, Object>{};
    for (final entry in input.entries) {
      final lowerKey = entry.key.toLowerCase();
      if (_blockedKeys.contains(lowerKey)) continue;
      final value = entry.value;
      safe[entry.key] = value is String ? sanitizeLogText(value) : value;
    }
    return Map<String, Object>.unmodifiable(safe);
  }

  Future<void> logBetaFeedback({String screenName = 'home'}) {
    return _client.logEvent(
      name: 'beta_feedback_sent',
      parameters: sanitizeParameters({
        'screen_name': screenName,
        'app_version': appVersion,
      }),
    );
  }

  Future<void> logSafeEvent(
    String name, {
    Map<String, Object> parameters = const {},
  }) {
    return _client.logEvent(
      name: name,
      parameters: sanitizeParameters(parameters),
    );
  }

  Future<void> recordNonFatal(Object error, [StackTrace? stack]) {
    final sanitizedError = sanitizeLogText(error.toString());
    return _client.recordError(
      Exception(sanitizedError),
      stack ?? StackTrace.current,
      fatal: false,
    );
  }
}

final telemetryClientProvider = Provider<TelemetryClient>(
  (_) => const FirebaseTelemetryClient(),
);

final telemetryServiceProvider = Provider<TelemetryService>(
  (ref) => TelemetryService(ref.watch(telemetryClientProvider)),
);

/// Memasang handler Crashlytics global secara aman dengan fallback lokal.
void configureCrashReporting() {
  try {
    FlutterError.onError = (details) {
      try {
        FirebaseCrashlytics.instance.recordFlutterFatalError(details);
      } catch (e) {
        debugPrint('Crashlytics fallback (FlutterError): $e');
      }
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      try {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      } catch (e) {
        debugPrint('Crashlytics fallback (PlatformDispatcher): $e');
      }
      return true;
    };
  } catch (e) {
    debugPrint('configureCrashReporting fallback: $e');
  }
}
