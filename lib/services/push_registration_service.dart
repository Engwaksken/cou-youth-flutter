import '../core/api/api_client.dart';
import '../core/api/api_config.dart';

/// Backend registration boundary for FCM/APNs tokens.
/// Obtain the platform token using firebase_messaging in the host Flutter app,
/// then pass it to [registerToken]. Firebase server credentials stay on Laravel.
class PushRegistrationService {
  PushRegistrationService([ApiClient? api])
    : _api = api ?? ApiConfig.client;
  final ApiClient _api;

  Future<void> registerToken({
    required String token,
    required String platform,
  }) async {
    await _api.post('/devices', {
      'token': token,
      'platform': platform,
      'provider': 'fcm',
    });
  }
}
