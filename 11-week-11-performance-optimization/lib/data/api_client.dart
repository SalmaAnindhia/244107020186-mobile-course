import 'package:dio/dio.dart';

import 'auth_repository.dart';
import 'token_store.dart';

/// Cache GET ringan in-memory untuk mengurangi request jaringan berulang.
class _GetCacheEntry {
  const _GetCacheEntry(this.response, this.savedAt);
  final Response<dynamic> response;
  final DateTime savedAt;
}

Dio buildApiClient(
  TokenStore store,
  AuthRepository auth, {
  Duration cacheTtl = const Duration(minutes: 2),
  int maxRetries = 2,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://example-campus-api.test',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {'Accept-Encoding': 'gzip'},
    ),
  );

  final getCache = <String, _GetCacheEntry>{};

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        if (options.method == 'GET') {
          final key = options.uri.toString();
          final entry = getCache[key];
          if (entry != null &&
              DateTime.now().difference(entry.savedAt) <= cacheTtl) {
            return handler.resolve(entry.response);
          }
        }
        final access = await store.readAccess();
        if (access != null) {
          options.headers['Authorization'] = 'Bearer $access';
        }
        handler.next(options);
      },
      onResponse: (response, handler) {
        if (response.requestOptions.method == 'GET' &&
            response.statusCode == 200) {
          getCache[response.requestOptions.uri.toString()] = _GetCacheEntry(
            response,
            DateTime.now(),
          );
        }
        handler.next(response);
      },
      onError: (e, handler) async {
        if (e.response?.statusCode == 401) {
          final refresh = await store.readRefresh();
          if (refresh == null) return handler.next(e);
          try {
            final renewed = await auth.refresh(refresh);
            await store.save(access: renewed, refresh: refresh);
            final retry = await dio.fetch(
              e.requestOptions..headers['Authorization'] = 'Bearer $renewed',
            );
            return handler.resolve(retry);
          } catch (_) {
            await store.clear();
          }
        }

        final attempt = (e.requestOptions.extra['retry_attempt'] as int?) ?? 0;
        final isTransient =
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError;
        if (isTransient && attempt < maxRetries) {
          e.requestOptions.extra['retry_attempt'] = attempt + 1;
          await Future<void>.delayed(
            Duration(milliseconds: 200 * (attempt + 1)),
          );
          try {
            final retried = await dio.fetch(e.requestOptions);
            return handler.resolve(retried);
          } catch (_) {}
        }

        handler.next(e);
      },
    ),
  );
  return dio;
}
