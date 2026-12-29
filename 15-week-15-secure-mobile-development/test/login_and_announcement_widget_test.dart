import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week_15_secure_mobile_development/data/auth_repository.dart';
import 'package:week_15_secure_mobile_development/data/token_store.dart';
import 'package:week_15_secure_mobile_development/features/announcements/domain/entities/announcement.dart';
import 'package:week_15_secure_mobile_development/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:week_15_secure_mobile_development/features/announcements/presentation/pages/announcement_page.dart';
import 'package:week_15_secure_mobile_development/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:week_15_secure_mobile_development/pages/login_page.dart';
import 'package:week_15_secure_mobile_development/providers/auth_provider.dart';

class _MemTokenStore implements TokenStore {
  String? access;
  String? refresh;

  @override
  Future<void> save({required String access, required String refresh}) async {
    this.access = access;
    this.refresh = refresh;
  }

  @override
  Future<String?> readAccess() async => access;

  @override
  Future<String?> readRefresh() async => refresh;

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }
}

class _StubAuthRepo implements AuthRepository {
  _StubAuthRepo({this.error});
  final Exception? error;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    if (error != null) throw error!;
    return const AuthSession(access: 'acc', refresh: 'ref');
  }

  @override
  Future<String> refresh(String refreshToken) async => 'new-acc';
}

class _StubAnnouncementRepo implements AnnouncementRepository {
  _StubAnnouncementRepo({this.error, this.completer});
  final Exception? error;
  final Completer<Announcement>? completer;

  @override
  Future<List<Announcement>> getAll() async => const [];

  @override
  Future<List<Announcement>> fetchPage({
    required int page,
    int pageSize = 10,
  }) async => const [];

  @override
  Future<Announcement> getById(String id) async {
    if (completer != null) return completer!.future;
    if (error != null) throw error!;
    return Announcement(
      id: id,
      title: 'Pengumuman #$id',
      category: 'Umum',
      date: 'Hari ini',
      body: 'Konten #$id',
    );
  }
}

void main() {
  group('LoginPage widget tests', () {
    testWidgets(
      'menampilkan error validasi form saat email dan password tidak valid',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStoreProvider.overrideWithValue(_MemTokenStore()),
              authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
            ],
            child: const MaterialApp(home: LoginPage()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'bukan-email',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          '123',
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(find.text('Format email tidak valid'), findsOneWidget);
        expect(find.text('Kata sandi minimal 6 karakter'), findsOneWidget);
      },
    );

    testWidgets(
      'regresi: error dari AuthNotifier tampil pada login_error_banner di UI',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStoreProvider.overrideWithValue(_MemTokenStore()),
              authRepositoryProvider.overrideWithValue(
                _StubAuthRepo(error: Exception('Akun terkunci sementara')),
              ),
            ],
            child: const MaterialApp(home: LoginPage()),
          ),
        );
        await tester.pumpAndSettle();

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

        expect(find.byKey(const Key('login_error_banner')), findsOneWidget);
        expect(find.text('Akun terkunci sementara'), findsOneWidget);
      },
    );

    testWidgets(
      'login sukses menyimpan sesi dan mengubah authStateProvider ke true',
      (tester) async {
        final tokenStore = _MemTokenStore();
        final container = ProviderContainer(
          overrides: [
            tokenStoreProvider.overrideWithValue(tokenStore),
            authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: LoginPage()),
          ),
        );
        await tester.pumpAndSettle();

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

        expect(container.read(authStateProvider).value, isTrue);
        expect(tokenStore.access, 'acc');
      },
    );
  });

  group('AnnouncementPage widget tests', () {
    testWidgets('menampilkan loading lalu detail pengumuman saat sukses', (
      tester,
    ) async {
      final completer = Completer<Announcement>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            announcementRepositoryProvider.overrideWithValue(
              _StubAnnouncementRepo(completer: completer),
            ),
          ],
          child: const MaterialApp(home: AnnouncementPage(id: '3')),
        ),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      completer.complete(
        const Announcement(
          id: '3',
          title: 'Perubahan Ruang Kuliah',
          category: 'Jadwal Kuliah',
          date: 'Hari ini',
          body: 'Dipindahkan ke Lab JTI.',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Perubahan Ruang Kuliah'), findsOneWidget);
      expect(find.text('Jadwal Kuliah'), findsOneWidget);
      expect(find.text('ID: 3'), findsOneWidget);
    });

    testWidgets('menampilkan pesan error saat repository gagal memuat detail', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            announcementRepositoryProvider.overrideWithValue(
              _StubAnnouncementRepo(error: Exception('Data tidak ditemukan')),
            ),
          ],
          child: const MaterialApp(home: AnnouncementPage(id: '99')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Data tidak ditemukan'), findsOneWidget);
    });
  });
}
