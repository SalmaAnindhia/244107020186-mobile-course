// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/token_mask.dart';
import '../../../../messaging/push_providers.dart';
import '../../../../routes.dart';
import '../../../auth/presentation/providers/auth_providers.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  String _token = '(belum ada)';
  final List<String> _log = [];

  @override
  void initState() {
    super.initState();
    _initToken();
  }

  Future<void> _initToken() async {
    try {
      final initFcmToken = ref.read(fcmTokenInitializerProvider);
      await initFcmToken(
        onToken: (token) async {
          if (!mounted) return;
          final masked = maskToken(token);
          setState(() {
            _token = masked;
            _log.add(
              '${TimeOfDay.now().format(context)} token dikirim ke '
              'POST /devices: $masked',
            );
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _log.add('Gagal ambil token: $e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Notification App'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authStateProvider.notifier).logout(),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('DEBUG', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('FCM token: $_token'),
            const SizedBox(height: 8),
            const Text('Log:'),
            ..._log.map(Text.new),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => context.go(Routes.announcementPath('3')),
              child: const Text('Buka Pengumuman #3'),
            ),
          ],
        ),
      ),
    );
  }
}
