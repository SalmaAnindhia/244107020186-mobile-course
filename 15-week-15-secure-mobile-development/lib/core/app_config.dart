/// Konfigurasi eksplisit aplikasi via `--dart-define` (bukan tempat secret).
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://staging.campus-notify.example.ac.id',
  );

  static bool isHttpsUrl(Uri uri) => uri.scheme.toLowerCase() == 'https';
}
