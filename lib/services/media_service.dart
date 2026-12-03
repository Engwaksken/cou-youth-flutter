import '../core/api/api_client.dart';
import '../core/api/api_config.dart';
import 'branding_service.dart';

class MediaService {
  MediaService({ApiClient? api}) : api = api ?? ApiConfig.client;

  final ApiClient api;

  Future<List<Map<String, dynamic>>> list({String? type}) async {
    final query = type == null || type.trim().isEmpty
        ? ''
        : '?type=${Uri.encodeQueryComponent(type.trim())}';

    final response = await api.get('/media$query');
    final raw = response['data'];

    if (raw is Map && raw['data'] is List) {
      return (raw['data'] as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    return const <Map<String, dynamic>>[];
  }

  /// Address of an uploaded file. Newer platforms send `url`; older ones only a
  /// storage `path`, which the site serves from its /storage folder.
  static String? fileUrl(Map<String, dynamic> item) {
    for (final key in ['url', 'file_url', 'source_url', 'path']) {
      final value = '${item[key] ?? ''}'.trim();
      if (value.isNotEmpty && value != 'null') {
        return BrandingService.resolveUrl(value);
      }
    }
    return null;
  }

  static bool isImage(Map<String, dynamic> item) =>
      '${item['type']}' == 'image' ||
      '${item['mime_type'] ?? ''}'.startsWith('image/');
}
