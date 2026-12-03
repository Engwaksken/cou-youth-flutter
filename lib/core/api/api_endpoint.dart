import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';

/// The API address the app talks to.
///
/// The address built into the app ([AppConfig.apiBaseUrl]) is the default. An admin
/// can point installed apps at another address from Admin > Settings > Mobile App;
/// the server sends it as `api_base_url` in `/branding`. The app only switches after
/// the new address answers `/branding` itself, and saves it for the next start.
///
/// If a saved address stops answering while the built-in one still works, the app
/// goes back to the built-in address, so a wrong setting cannot strand every install.
class ApiEndpoint {
  ApiEndpoint._();

  static const _prefsKey = 'api_endpoint.override';
  static const _probeTimeout = Duration(seconds: 10);

  static String _current =
      normalise(AppConfig.apiBaseUrl) ?? AppConfig.apiBaseUrl;
  static final List<void Function(String)> _listeners = [];

  /// Swappable for tests.
  static http.Client Function() clientFactory = http.Client.new;

  static String get current => _current;

  static String get builtIn =>
      normalise(AppConfig.apiBaseUrl) ?? AppConfig.apiBaseUrl;

  /// Public website origin of the current API, e.g. "https://example.org".
  static String get siteOrigin {
    final uri = Uri.parse(_current);
    return '${uri.scheme}://${uri.authority}';
  }

  static void addListener(void Function(String) listener) =>
      _listeners.add(listener);

  /// Loads the saved address, if any. Call once before the first request.
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = normalise(prefs.getString(_prefsKey));
      if (saved != null && saved != _current) {
        _set(saved);
        unawaited(_checkSaved(saved));
      }
    } catch (_) {
      // Keep the built-in address.
    }
  }

  /// Applies the `api_base_url` value from `/branding`. Null or empty means "use the
  /// built-in address". Returns true when the address changed.
  static Future<bool> applyRemote(String? value) async {
    final wanted = normalise(value) ?? builtIn;
    if (wanted == _current) return false;
    if (!await answers(wanted)) return false;

    try {
      final prefs = await SharedPreferences.getInstance();
      if (wanted == builtIn) {
        await prefs.remove(_prefsKey);
      } else {
        await prefs.setString(_prefsKey, wanted);
      }
    } catch (_) {
      // Still switch for this session.
    }
    _set(wanted);
    return true;
  }

  /// Whether [baseUrl] serves this platform's `/branding` endpoint.
  static Future<bool> answers(String baseUrl) async {
    final client = clientFactory();
    try {
      final response = await client
          .get(
            Uri.parse('$baseUrl/branding'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_probeTimeout);
      if (response.statusCode != 200) return false;
      final body = jsonDecode(response.body);
      return body is Map && body['data'] is Map;
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }

  /// Only https addresses are accepted (http only for local development builds).
  /// Trailing slashes are dropped and `/api/v1` is added when missing.
  static String? normalise(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) return null;
    final allowHttp = !AppConfig.isProduction;
    if (uri.scheme != 'https' && !(allowHttp && uri.scheme == 'http')) {
      return null;
    }

    var path = uri.path;
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    if (!path.endsWith('/api/v1')) path = '$path/api/v1';

    return '${uri.scheme}://${uri.authority}$path';
  }

  static Future<void> _checkSaved(String saved) async {
    if (await answers(saved)) return;
    if (_current != saved) return;
    // Neither answers: probably offline, so keep the saved address.
    if (!await answers(builtIn)) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
    if (_current == saved) _set(builtIn);
  }

  static void _set(String value) {
    _current = value;
    for (final listener in List.of(_listeners)) {
      listener(value);
    }
  }

  /// Resets state between tests.
  static void debugReset() {
    _current = builtIn;
    _listeners.clear();
    clientFactory = http.Client.new;
  }
}
