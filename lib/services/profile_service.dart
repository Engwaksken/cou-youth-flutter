import '../core/api/api_client.dart';
import '../core/api/api_config.dart';

class Diocese {
  const Diocese({required this.id, required this.name});

  final int id;
  final String name;

  factory Diocese.fromJson(Map<String, dynamic> json) => Diocese(
    id: int.tryParse('${json['id']}') ?? 0,
    name: '${json['name'] ?? ''}',
  );
}

class LocalChurch {
  const LocalChurch({required this.id, required this.name, this.parish});

  final int id;
  final String name;

  /// Shown next to the name, because many churches share one ("St Paul's").
  final String? parish;

  String get label =>
      parish == null || parish!.isEmpty ? name : '$name · $parish';

  factory LocalChurch.fromJson(Map<String, dynamic> json) {
    final parish = json['parish'];
    return LocalChurch(
      id: int.tryParse('${json['id']}') ?? 0,
      name: '${json['name'] ?? ''}',
      parish: parish == null || '$parish'.trim().isEmpty ? null : '$parish',
    );
  }
}

/// Dioceses and local churches for the profile form, and saving the profile.
class ProfileService {
  ProfileService({ApiClient? client}) : _client = client ?? ApiConfig.client;

  final ApiClient _client;

  Future<List<Diocese>> dioceses() async {
    Map<String, dynamic> response;
    try {
      response = await _client.get('/profile-options');
    } on ApiException catch (e) {
      // Servers from before December 2026 only have the general unit list.
      if (e.statusCode != 404) rethrow;
      final units = await _client.get('/organisation-units?type=diocese');
      return _list(units['data']).map(Diocese.fromJson).toList();
    }
    return _list(response['dioceses']).map(Diocese.fromJson).toList();
  }

  Future<List<LocalChurch>> churches(int dioceseId) async {
    try {
      final response = await _client.get(
        '/profile-options/churches?diocese_id=$dioceseId',
      );
      return _list(response['data']).map(LocalChurch.fromJson).toList();
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const [];
      rethrow;
    }
  }

  Future<Map<String, dynamic>> me() => _client.get('/me');

  Future<Map<String, dynamic>> update(Map<String, dynamic> body) =>
      _client.patch('/me', body);

  static List<Map<String, dynamic>> _list(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
      : const [];
}
