import '../core/api/api_client.dart';

/// Today's Bible verse, as chosen by the admins (version and schedule).
class DailyVerse {
  const DailyVerse({
    required this.text,
    required this.reference,
    this.translation = '',
  });

  final String text;
  final String reference;

  /// Short version code, e.g. "KJV" or "NIV".
  final String translation;
}

/// Result of asking the platform for today's verse.
class DailyVerseResult {
  const DailyVerseResult({required this.enabled, this.verse});

  /// False when admins have turned the verse off for the app.
  final bool enabled;
  final DailyVerse? verse;
}

class DailyVerseService {
  DailyVerseService(this.api);

  final ApiClient api;

  Future<DailyVerseResult> today() async {
    final response = await api.get('/daily-verse');
    return parse(response);
  }

  static DailyVerseResult parse(Map<String, dynamic> response) {
    final enabled = response['enabled'] != false;
    final raw = response['verse'];
    if (!enabled || raw is! Map) {
      return DailyVerseResult(enabled: enabled);
    }
    final text = '${raw['text'] ?? ''}'.trim();
    final reference = '${raw['ref'] ?? ''}'.trim();
    if (text.isEmpty || reference.isEmpty) {
      return DailyVerseResult(enabled: enabled);
    }
    return DailyVerseResult(
      enabled: true,
      verse: DailyVerse(
        text: text,
        reference: reference,
        translation: '${raw['translation_code'] ?? raw['translation'] ?? ''}'
            .trim(),
      ),
    );
  }
}
