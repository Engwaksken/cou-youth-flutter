import '../core/api/api_client.dart';
import '../core/api/api_config.dart';

class ChatbotService {
  ChatbotService({ApiClient? api}) : api = api ?? ApiConfig.client;

  final ApiClient api;

  Future<String> ask(String message) async {
    final response = await api.post('/chatbot', {'message': message.trim()});

    final data = response['data'];
    if (data is Map && data['reply'] is String) {
      return (data['reply'] as String).trim();
    }

    throw const ApiException(
      'The assistant did not return a response. Please try again.',
    );
  }

  /// Reasons a member can give when reporting an answer (keys match the platform).
  static const reportReasons = <String, String>{
    'offensive': 'Offensive or hurtful',
    'unsafe': 'Unsafe or harmful advice',
    'inaccurate': 'Wrong or misleading',
    'other': 'Something else',
  };

  /// Sends an answer to the youth ministry team for review.
  Future<void> report({
    required String question,
    required String answer,
    required String reason,
    String? details,
  }) async {
    await api.post('/chatbot/reports', {
      'question': question,
      'answer': answer,
      'reason': reason,
      if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
    });
  }
}
