import 'dart:math' as math;

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:geolocator/geolocator.dart';

/// Why the phone's location could not be read.
class LocationUnavailable implements Exception {
  const LocationUnavailable(this.message, {this.openSettings = false});

  final String message;

  /// True when only the app or system settings can fix it.
  final bool openSettings;

  @override
  String toString() => message;
}

class ChurchLocatorService {
  ChurchLocatorService(this.api);

  final ApiClient api;

  /// Churches matching [query]; with [latitude]/[longitude], nearest first.
  ///
  /// The server matches every word against the church, its parish, archdeaconry,
  /// diocese and address. The same filter runs here too, so results stay right
  /// against an older server that only matched the church name (or ignored `q`).
  Future<List<Map<String, dynamic>>> search(
    String query, {
    double? latitude,
    double? longitude,
  }) async {
    final q = query.trim();
    final params = <String, String>{
      'per_page': '50',
      if (q.isNotEmpty) 'q': q,
      if (latitude != null && longitude != null) ...{
        'lat': latitude.toStringAsFixed(6),
        'lng': longitude.toStringAsFixed(6),
      },
    };
    final response = await api.get(
      Uri(path: '/church-locator', queryParameters: params).toString(),
    );

    var items = _rows(response['data']);
    if (q.isNotEmpty) items = items.where((c) => matches(c, q)).toList();

    if (latitude != null && longitude != null) {
      for (final church in items) {
        church['distance_km'] ??= _distanceTo(church, latitude, longitude);
      }
      items.sort((a, b) {
        final da = _asDouble(a['distance_km']) ?? double.infinity;
        final db = _asDouble(b['distance_km']) ?? double.infinity;
        return da.compareTo(db);
      });
    }
    return items;
  }

  /// The phone's current position, asking for permission when needed.
  Future<Position> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationUnavailable(
        'Location is turned off. Turn on location to find churches near you.',
        openSettings: true,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationUnavailable(
        'Allow location access to find churches near you.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationUnavailable(
        'Location access is blocked for this app. Allow it in Settings.',
        openSettings: true,
      );
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      throw const LocationUnavailable(
        'Your location could not be found. Move to an open area and try again.',
      );
    }
  }

  static Future<void> openLocationSettings() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  // ---- JSON helpers -------------------------------------------------------

  static String name(Map<String, dynamic> c) =>
      _text(c['name'] ?? _unit(c)?['name'], fallback: 'Church of Uganda');

  static String address(Map<String, dynamic> c) =>
      _text(c['address']).isNotEmpty
      ? _text(c['address'])
      : _text(_unit(c)?['address']);

  static String phone(Map<String, dynamic> c) {
    for (final v in [c['contact_phone'], c['phone'], _unit(c)?['phone']]) {
      if (_text(v).isNotEmpty) return _text(v);
    }
    return '';
  }

  static double? latitude(Map<String, dynamic> c) =>
      _asDouble(c['latitude']) ?? _asDouble(_unit(c)?['latitude']);

  static double? longitude(Map<String, dynamic> c) =>
      _asDouble(c['longitude']) ?? _asDouble(_unit(c)?['longitude']);

  static double? distanceKm(Map<String, dynamic> c) =>
      _asDouble(c['distance_km']);

  /// Parish · Diocese line, when the server sends them.
  static String placeLine(Map<String, dynamic> c) => [
    _text(c['parish']),
    _text(c['archdeaconry']),
    _text(c['diocese']),
  ].where((s) => s.isNotEmpty).join(' · ');

  /// Whether every word of [query] appears somewhere in the church's details.
  static bool matches(Map<String, dynamic> c, String query) {
    final haystack = [
      name(c),
      address(c),
      placeLine(c),
      _text(c['service_times']),
      _text(c['youth_fellowship_times']),
    ].join(' ').toLowerCase();
    return query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .every(haystack.contains);
  }

  static String formatDistance(double km) => km < 1
      ? '${(km * 1000).round()} m away'
      : km < 10
      ? '${km.toStringAsFixed(1)} km away'
      : '${km.round()} km away';

  static double? _distanceTo(Map<String, dynamic> c, double lat, double lng) {
    final cLat = latitude(c);
    final cLng = longitude(c);
    if (cLat == null || cLng == null) return null;
    double rad(double d) => d * math.pi / 180;
    final a =
        math.pow(math.sin(rad(cLat - lat) / 2), 2) +
        math.cos(rad(lat)) *
            math.cos(rad(cLat)) *
            math.pow(math.sin(rad(cLng - lng) / 2), 2);
    return 6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static List<Map<String, dynamic>> _rows(dynamic data) {
    final list = data is List
        ? data
        : data is Map && data['data'] is List
        ? data['data'] as List
        : const [];
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Map? _unit(Map<String, dynamic> c) =>
      c['organisation_unit'] is Map ? c['organisation_unit'] as Map : null;

  static String _text(dynamic v, {String fallback = ''}) {
    final s = '${v ?? ''}'.trim();
    return s.isEmpty || s == 'null' ? fallback : s;
  }

  static double? _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse('${v ?? ''}');
  }
}
