class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://couyp.kemmytech.com/api/v1',
  );

  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'production',
  );

  static const bool enableDebugLogs = bool.fromEnvironment(
    'ENABLE_DEBUG_LOGS',
    defaultValue: false,
  );

  static const Duration apiTimeout = Duration(seconds: 30);

  /// Public website origin, derived from the API URL (".../api/v1" removed).
  static String get siteUrl {
    final uri = Uri.parse(apiBaseUrl);
    return '${uri.scheme}://${uri.authority}';
  }

  static String get privacyPolicyUrl => '$siteUrl/privacy';

  static String get accountDeletionUrl => '$siteUrl/account/delete';

  static bool get isProduction => environment == 'production';
}
