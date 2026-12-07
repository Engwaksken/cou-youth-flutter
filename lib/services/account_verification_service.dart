import '../core/api/api_client.dart';
import '../core/api/api_config.dart';
import 'account_service.dart';

/// Sends and checks the six-digit codes that verify a member's email address
/// or mobile number. The member must be signed in.
class AccountVerificationService {
  AccountVerificationService({ApiClient? api}) : api = api ?? ApiConfig.client;

  final ApiClient api;

  Future<void> sendEmailCode() async {
    await api.post('/auth/email/request', const <String, dynamic>{});
  }

  Future<void> verifyEmail(String code) async {
    await api.post('/auth/email/verify', {'code': code.trim()});
    AccountService.markVerified();
  }

  /// Sends a code by SMS and returns the number in the form the platform stored it.
  Future<String> sendPhoneCode(String phone) async {
    final response = await api.post('/auth/phone/request', {
      'phone': phone.trim(),
    });
    final stored = '${response['phone'] ?? ''}'.trim();
    return stored.isEmpty ? phone.trim() : stored;
  }

  Future<void> verifyPhone(String phone, String code) async {
    await api.post('/auth/phone/verify', {
      'phone': phone.trim(),
      'code': code.trim(),
    });
    AccountService.markVerified(phone: phone.trim());
  }
}
