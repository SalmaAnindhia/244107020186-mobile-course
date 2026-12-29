// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_core/firebase_core.dart';

import 'core/secure_logger.dart';
import 'features/announcements/presentation/pages/announcement_page.dart';
import 'features/chat_screen.dart';
import 'messaging/push_service.dart';
import 'monitoring/telemetry_service.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';
import 'providers/auth_provider.dart';
import 'routes.dart';

/// Membangun router aplikasi dengan redirect guard berbasis [authStateProvider].
GoRouter createAppRouter(
  ProviderContainer container,
  Listenable refreshListenable,
) {
  return GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final loggedIn = container.read(authStateProvider).value ?? false;
      final goingLogin = state.matchedLocation == Routes.login;

      if (!loggedIn && !goingLogin) return Routes.login;
      if (loggedIn && goingLogin) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(path: Routes.home, builder: (context, state) => const HomePage()),
      GoRoute(
        path: Routes.announcement,
        builder: (context, state) =>
            AnnouncementPage(id: state.pathParameters['id'] ?? '1'),
      ),
      GoRoute(
        path: Routes.aiChat,
        builder: (context, state) => const ChatScreen(),
      ),
    ],
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Batasi memory image cache agar tidak memicu GC berlebih pada perangkat RAM kecil.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 50 << 20;

  try {
    await Firebase.initializeApp();
    configureCrashReporting();
  } catch (e) {
    logSecureEvent('Firebase initializeApp skipped/fallback: $e');
  }

  try {
    registerBackgroundHandler();
  } catch (e) {
    logSecureEvent('registerBackgroundHandler fallback: $e');
  }

  final container = ProviderContainer();

  await container.read(authStateProvider.future);

  final authListenable = ValueNotifier<int>(0);
  container.listen(authStateProvider, (_, _) => authListenable.value++);

  final router = createAppRouter(container, authListenable);

  try {
    await PushService.initLocalNotifications(
      onSelectNotification: (route) => router.go(route),
    );
    await PushService.requestNotificationPermission();
    PushService.listenForeground((route) => router.go(route));
    await PushService.handleTerminated((route) => router.go(route));
  } catch (e) {
    logSecureEvent('Push setup fallback: $e');
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: CampusNotifyApp(router: router),
    ),
  );
}

class CampusNotifyApp extends StatelessWidget {
  final GoRouter router;

  const CampusNotifyApp({super.key, required this.router});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Campus Notification App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueAccent),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
