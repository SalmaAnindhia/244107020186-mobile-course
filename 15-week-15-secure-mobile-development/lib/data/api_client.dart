import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../core/app_config.dart';
import 'auth_repository.dart';
import 'token_store.dart';

/// Cache GET ringan in-memory (khusus data non-sensitif; mengecualikan endpoint auth).
class _GetCacheEntry {
  const _GetCacheEntry(this.response, this.savedAt);
  final Response<dynamic> response;
  final DateTime savedAt;
}

/// Membangun Dio dengan certificate pinning ketat (`withTrustedRoots: false`)
/// dan menolak sertifikat tidak dikenal (`badCertificateCallback = false`).
Dio buildPinnedDio(
  List<int> pinnedCaBytes, {
  String baseUrl = AppConfig.apiBaseUrl,
}) {
  if (pinnedCaBytes.isEmpty) {
    throw ArgumentError.value(
      pinnedCaBytes,
      'pinnedCaBytes',
      'Sertifikat CA untuk pinning tidak boleh kosong.',
    );
  }
  final context = SecurityContext(withTrustedRoots: false)
    ..setTrustedCertificatesBytes(pinnedCaBytes);

  return Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: const {'Accept-Encoding': 'gzip'},
      ),
    )
    ..httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient(context: context);
        client.badCertificateCallback = (_, _, _) => false;
        return client;
      },
    );
}

Dio buildApiClient(
  TokenStore store,
  AuthRepository auth, {
  String baseUrl = AppConfig.apiBaseUrl,
  List<int>? pinnedCaBytes,
  Duration cacheTtl = const Duration(minutes: 2),
  int maxRetries = 2,
}) {
  final dio = pinnedCaBytes != null
      ? buildPinnedDio(pinnedCaBytes, baseUrl: baseUrl)
      : Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
            headers: const {'Accept-Encoding': 'gzip'},
          ),
        );

  final getCache = <String, _GetCacheEntry>{};

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Tolak komunikasi cleartext (wajib HTTPS).
        if (!AppConfig.isHttpsUrl(options.uri)) {
          return handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.badCertificate,
              error: 'Koneksi tidak terenkripsi (HTTP) ditolak oleh kebijakan keamanan.',
            ),
          );
        }

        final isPublicCacheable =
            options.method == 'GET' &&
            !options.path.startsWith('/auth') &&
            !options.path.startsWith('/me');
        if (isPublicCacheable) {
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
        final opts = response.requestOptions;
        final isPublicCacheable =
            opts.method == 'GET' &&
            !opts.path.startsWith('/auth') &&
            !opts.path.startsWith('/me') &&
            response.statusCode == 200;
        if (isPublicCacheable) {
          getCache[opts.uri.toString()] = _GetCacheEntry(
            response,
            DateTime.now(),
          );
        }
        handler.next(response);
      },
      onError: (e, handler) async {
        if (e.response?.statusCode == 401) {
          getCache.clear();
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
