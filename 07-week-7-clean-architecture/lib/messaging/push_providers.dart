import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'push_service.dart';

typedef FcmTokenInitializer = Future<void> Function({
  required Future<void> Function(String token) onToken,
});

/// Provider infrastruktur lintas fitur untuk inisialisasi token FCM.
/// Presentation membaca provider ini tanpa mengimpor `PushService` langsung.
final fcmTokenInitializerProvider = Provider<FcmTokenInitializer>(
  (_) =>
      ({required onToken}) => PushService.initFcmToken(onToken: onToken),
);
