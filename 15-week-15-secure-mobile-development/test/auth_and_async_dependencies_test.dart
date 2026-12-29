import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week_15_secure_mobile_development/data/auth_repository.dart';
import 'package:week_15_secure_mobile_development/data/token_store.dart';
import 'package:week_15_secure_mobile_development/features/announcements/domain/entities/announcement.dart';
import 'package:week_15_secure_mobile_development/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:week_15_secure_mobile_development/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:week_15_secure_mobile_development/providers/auth_provider.dart';

class FakeTokenStore implements TokenStore {
  String? access;
  String? refresh;
  bool clearCalled = false;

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
    clearCalled = true;
    access = null;
    refresh = null;
  }
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.error});
  final Exception? error;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    if (error != null) throw error!;
    if (!email.contains('@') || password.length < 6) {
      throw Exception('Email atau kata sandi tidak valid');
    }
    return AuthSession(access: 'fake-$email', refresh: 'fake-ref-$email');
  }

  @override
  Future<String> refresh(String refreshToken) async {
    if (error != null) throw error!;
    return 'renewed-$refreshToken';
  }
}

class FakeAnnouncementRepository implements AnnouncementRepository {
  FakeAnnouncementRepository({this.items = const [], this.error});

  final List<Announcement> items;
  final Exception? error;

  @override
  Future<List<Announcement>> getAll() async {
    if (error != null) throw error!;
    return items;
  }

  @override
  Future<List<Announcement>> fetchPage({
    required int page,
    int pageSize = 10,
  }) async {
    if (error != null) throw error!;
    final start = (page - 1) * pageSize;
    if (start >= items.length) return const [];
    final end = (start + pageSize).clamp(0, items.length);
    return items.sublist(start, end);
  }

  @override
  Future<Announcement> getById(String id) async {
    if (error != null) throw error!;
    return items.firstWhere((e) => e.id == id);
  }
}

void main() {
  group('AuthNotifier dengan FakeTokenStore & FakeAuthRepository', () {
    test('login sukses menyimpan token dan mengubah state ke true', () async {
      final tokenStore = FakeTokenStore();
      final container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(tokenStore),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
      );
      addTearDown(container.dispose);

      expect(await container.read(authStateProvider.future), isFalse);

      await container
          .read(authStateProvider.notifier)
          .login('salma@polinema.ac.id', 'password123');

      final state = container.read(authStateProvider);
      expect(state.hasError, isFalse);
      expect(state.value, isTrue);
      expect(tokenStore.access, 'fake-salma@polinema.ac.id');
    });

    test(
      'login gagal menyimpan AsyncError agar error bisa tampil di UI',
      () async {
        final tokenStore = FakeTokenStore();
        final container = ProviderContainer(
          overrides: [
            tokenStoreProvider.overrideWithValue(tokenStore),
            authRepositoryProvider.overrideWithValue(
              FakeAuthRepository(error: Exception('Server auth down')),
            ),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authStateProvider.future);
        await container
            .read(authStateProvider.notifier)
            .login('salma@polinema.ac.id', 'password123');

        final state = container.read(authStateProvider);
        expect(state.hasError, isTrue);
        expect(state.error.toString(), contains('Server auth down'));
        expect(tokenStore.access, isNull);
      },
    );

    test('logout membersihkan token dan mengubah state ke false', () async {
      final tokenStore = FakeTokenStore()
        ..access = 'existing'
        ..refresh = 'existing-ref';
      final container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(tokenStore),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
      );
      addTearDown(container.dispose);

      expect(await container.read(authStateProvider.future), isTrue);

      await container.read(authStateProvider.notifier).logout();

      final state = container.read(authStateProvider);
      expect(state.hasError, isFalse);
      expect(state.value, isFalse);
      expect(tokenStore.clearCalled, isTrue);
    });
  });

  group('PaginatedAnnouncementsNotifier & FakeAnnouncementRepository', () {
    test('meneruskan data dari fake repository saat sukses', () async {
      final container = ProviderContainer(
        overrides: [
          announcementRepositoryProvider.overrideWithValue(
            FakeAnnouncementRepository(
              items: const [
                Announcement(
                  id: '1',
                  title: 'Pengumuman 1',
                  category: 'Akademik',
                  date: 'Hari ini',
                  body: 'Isi 1',
                ),
              ],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      container.read(paginatedAnnouncementsProvider);
      await Future<void>.delayed(Duration.zero);

      final state = container.read(paginatedAnnouncementsProvider);
      expect(state.error, isNull);
      expect(state.isInitialLoading, isFalse);
      expect(state.items, hasLength(1));
      expect(state.items.first.title, 'Pengumuman 1');
    });

    test(
      'error repository tidak berubah diam-diam menjadi daftar kosong',
      () async {
        final container = ProviderContainer(
          overrides: [
            announcementRepositoryProvider.overrideWithValue(
              FakeAnnouncementRepository(error: Exception('Koneksi gagal')),
            ),
          ],
        );
        addTearDown(container.dispose);

        container.read(paginatedAnnouncementsProvider);
        await Future<void>.delayed(Duration.zero);

        final state = container.read(paginatedAnnouncementsProvider);
        expect(state.isInitialLoading, isFalse);
        expect(state.items, isEmpty);
        expect(state.error, isNotNull);
        expect(state.error.toString(), contains('Koneksi gagal'));
      },
    );
  });
}
