import '../api/api_endpoint.dart';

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

  /// Public website origin of the API in use (".../api/v1" removed). Follows the
  /// address set in Admin > Settings > Mobile App.
  static String get siteUrl => ApiEndpoint.siteOrigin;

  static String get privacyPolicyUrl => '$siteUrl/privacy';

  static String get accountDeletionUrl => '$siteUrl/account/delete';

  static String get donateUrl => '$siteUrl/donate';

  static String get contributionsUrl => '$siteUrl/my-contributions';

  static bool get isProduction => environment == 'production';
}
