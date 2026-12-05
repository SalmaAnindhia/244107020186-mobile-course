import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week_7_clean_architecture/features/auth/domain/entities/auth_session.dart';
import 'package:week_7_clean_architecture/features/auth/domain/repositories/auth_repository.dart';
import 'package:week_7_clean_architecture/features/auth/presentation/providers/auth_providers.dart';

class _StubAuthRepository implements AuthRepository {
  bool loggedIn = false;
  bool clearCalled = false;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    if (!email.contains('@') || password.length < 6) {
      throw Exception('Email atau kata sandi tidak valid');
    }
    return AuthSession(
      access: 'fake-access-$email',
      refresh: 'fake-refresh-$email',
    );
  }

  @override
  Future<String> refresh(String refreshToken) async => 'renewed-$refreshToken';

  @override
  Future<void> saveSession(AuthSession session) async {
    loggedIn = true;
  }

  @override
  Future<bool> isLoggedIn() async => loggedIn;

  @override
  Future<void> clearSession() async {
    clearCalled = true;
    loggedIn = false;
  }
}

void main() {
  group('AuthNotifier', () {
    test(
      'login sukses mengubah state menjadi true dan menyimpan sesi',
      () async {
        final repo = _StubAuthRepository();
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        expect(await container.read(authStateProvider.future), isFalse);

        await container
            .read(authStateProvider.notifier)
            .login('salma@polinema.ac.id', 'password123');

        final state = container.read(authStateProvider);
        expect(state.hasError, isFalse);
        expect(state.value, isTrue);
        expect(repo.loggedIn, isTrue);
      },
    );

    test('login gagal menyimpan AsyncError tanpa melempar exception tak tertangani', () async {
      final repo = _StubAuthRepository();
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await container.read(authStateProvider.future);

      await container
          .read(authStateProvider.notifier)
          .login('bukan-email', '123');

      final state = container.read(authStateProvider);
      expect(state.hasError, isTrue);
      expect(
        state.error.toString(),
        contains('Email atau kata sandi tidak valid'),
      );
      expect(repo.loggedIn, isFalse);
    });

    test(
      'logout membersihkan sesi dan mengembalikan state menjadi false',
      () async {
        final repo = _StubAuthRepository()..loggedIn = true;
        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        expect(await container.read(authStateProvider.future), isTrue);

        await container.read(authStateProvider.notifier).logout();

        final state = container.read(authStateProvider);
        expect(state.hasError, isFalse);
        expect(state.value, isFalse);
        expect(repo.clearCalled, isTrue);
      },
    );
  });
}
