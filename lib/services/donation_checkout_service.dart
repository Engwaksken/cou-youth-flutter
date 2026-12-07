import '../core/api/api_client.dart';
import '../core/api/api_config.dart';

class DonationCheckoutService {
  DonationCheckoutService({ApiClient? api}) : api = api ?? ApiConfig.client;

  final ApiClient api;

  List<Map<String, dynamic>> _extractList(
    Map<String, dynamic> response, {
    List<String> nestedKeys = const [],
  }) {
    dynamic raw = response['data'] ?? response;

    if (raw is Map) {
      for (final key in nestedKeys) {
        final candidate = raw[key];
        if (candidate is List) {
          raw = candidate;
          break;
        }
      }

      if (raw is Map && raw['data'] is List) {
        raw = raw['data'];
      }
    }

    if (raw is! List) return const <Map<String, dynamic>>[];

    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<List<Map<String, dynamic>>> campaigns() async {
    final response = await api.get('/donation-campaigns');
    return _extractList(response, nestedKeys: const ['campaigns']);
  }

  Future<List<Map<String, dynamic>>> gateways() async {
    final response = await api.get('/payment-gateways');
    return _extractList(
      response,
      nestedKeys: const ['gateways', 'payment_gateways'],
    );
  }

  /// Membership contributions the signed-in member can pay online.
  Future<List<Map<String, dynamic>>> contributions() async {
    final response = await api.get('/membership-contributions');
    return _extractList(response);
  }

  Future<Map<String, dynamic>> donate({
    int? campaignId,
    int? membershipFeeId,
    int? courseId,
    required int gatewayId,
    required double amount,
    String currency = 'UGX',
    String? name,
    String? email,
    String? phone,
    String? payerReference,
    bool anonymous = false,
  }) {
    return api.post('/donations', {
      'campaign_id': ?campaignId,
      'membership_fee_id': ?membershipFeeId,
      // Tuition for a paid course.
      'course_id': ?courseId,
      'payment_gateway_id': gatewayId,
      'amount': amount,
      'currency': currency,
      'is_anonymous': anonymous,
      if (name != null && name.trim().isNotEmpty) 'donor_name': name.trim(),
      if (email != null && email.trim().isNotEmpty) 'donor_email': email.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'donor_phone': phone.trim(),
      // Merchant code / bank transfer: the transaction ID from the SMS or slip.
      if (payerReference != null && payerReference.trim().isNotEmpty)
        'payer_reference': payerReference.trim(),
    });
  }

  Future<Map<String, dynamic>> donationStatus(int donationId) async {
    final response = await api.get('/donations/$donationId');
    final raw = response['data'];

    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);

    return const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> verifyDonation(int donationId) async {
    final response = await api.post('/donations/$donationId/verify', const {});
    final raw = response['data'];

    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);

    return const <String, dynamic>{};
  }

  Future<Map<String, dynamic>> receipt(int donationId) async {
    final response = await api.get('/donations/$donationId/receipt');
    return Map<String, dynamic>.from(response);
  }
}
