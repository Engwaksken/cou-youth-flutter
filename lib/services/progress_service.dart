import '../core/api/api_client.dart';
import '../core/api/api_config.dart';

/// One page of the leader's youth progress list.
class YouthProgressPage {
  const YouthProgressPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.stats,
    required this.dioceses,
    required this.ageGroups,
    required this.learningFilters,
  });

  final List<Map<String, dynamic>> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final Map<String, dynamic> stats;
  final List<Map<String, dynamic>> dioceses;
  final Map<String, String> ageGroups;
  final Map<String, String> learningFilters;

  bool get hasMore => currentPage < lastPage;
}

class ProgressService {
  ProgressService({ApiClient? api}) : api = api ?? ApiConfig.client;

  final ApiClient api;

  /// The signed-in member's own progress.
  Future<Map<String, dynamic>> mine() async => _data(await api.get('/me/progress'));

  /// Youth in the leader's churches, with optional filters.
  Future<YouthProgressPage> youth({
    String query = '',
    int? dioceseId,
    String age = '',
    String learning = '',
    int page = 1,
  }) async {
    final params = <String, String>{
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (dioceseId != null) 'diocese_id': '$dioceseId',
      if (age.isNotEmpty) 'age': age,
      if (learning.isNotEmpty) 'learning': learning,
      'page': '$page',
    };
    final path = Uri(path: '/admin/youth-progress', queryParameters: params).toString();
    final response = await api.get(path);

    final meta = _map(response['meta']);
    final filters = _map(response['filters']);

    return YouthProgressPage(
      items: _list(response['data']),
      currentPage: _int(meta['current_page'], 1),
      lastPage: _int(meta['last_page'], 1),
      total: _int(meta['total'], 0),
      stats: _map(response['stats']),
      dioceses: _list(filters['dioceses']),
      ageGroups: _strings(filters['age_groups']),
      learningFilters: _strings(filters['learning']),
    );
  }

  /// One young person's full progress, for a leader.
  Future<Map<String, dynamic>> youthDetail(int userId) async =>
      _data(await api.get('/admin/youth-progress/$userId'));

  static Map<String, dynamic> _data(Map<String, dynamic> response) {
    final data = response['data'];
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static List<Map<String, dynamic>> _list(dynamic value) => value is List
      ? value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
      : <Map<String, dynamic>>[];

  static Map<String, String> _strings(dynamic value) => value is Map
      ? value.map((key, label) => MapEntry('$key', '$label'))
      : <String, String>{};

  static int _int(dynamic value, int fallback) =>
      value is int ? value : int.tryParse('$value') ?? fallback;
}
