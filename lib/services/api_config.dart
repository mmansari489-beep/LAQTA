/// Backend proxy settings. The Gemini key NEVER lives in the app.
///
/// Base URL precedence (first that is set wins):
///  1. Runtime override saved from the in-app "عنوان الخادم" dialog
///     (long-press the logo on Home) — handy for a test APK.
///  2. Build-time: `--dart-define=LAQTA_API_BASE=https://your-proxy.example.com`
///  3. Default: `http://10.0.2.2:8787` (the host machine as seen from the
///     Android emulator).
abstract final class ApiConfig {
  static const defaultBaseUrl = 'http://10.0.2.2:8787';

  static const baseUrl = String.fromEnvironment(
    'LAQTA_API_BASE',
    defaultValue: defaultBaseUrl,
  );

  /// Optional shared token matching the proxy's PROXY_TOKEN (weak, anti-casual-abuse only).
  static const proxyToken = String.fromEnvironment('LAQTA_PROXY_TOKEN');
}
