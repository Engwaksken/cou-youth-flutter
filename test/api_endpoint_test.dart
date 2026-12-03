import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_endpoint.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers `/branding` only for the given hosts.
http.Client Function() serverOn(Set<String> hosts) {
  return () => MockClient((request) async {
    if (hosts.contains(request.url.host) &&
        request.url.path.endsWith('/branding')) {
      return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
    }
    return http.Response('not found', 404);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ApiEndpoint.debugReset();
    SharedPreferences.setMockInitialValues({});
  });

  test('normalise keeps https addresses in one shape', () {
    expect(
      ApiEndpoint.normalise('https://Example.org'),
      'https://example.org/api/v1',
    );
    expect(
      ApiEndpoint.normalise('https://example.org/api/v1/'),
      'https://example.org/api/v1',
    );
    expect(
      ApiEndpoint.normalise('https://example.org:8443/v2/api/v1'),
      'https://example.org:8443/v2/api/v1',
    );
    expect(ApiEndpoint.normalise(''), isNull);
    expect(ApiEndpoint.normalise('not a url'), isNull);
    expect(ApiEndpoint.normalise('ftp://example.org'), isNull);
  });

  test('switches to and saves a new address that answers', () async {
    ApiEndpoint.clientFactory = serverOn({'new.example.org'});
    String? notified;
    ApiEndpoint.addListener((url) => notified = url);

    final changed = await ApiEndpoint.applyRemote(
      'https://new.example.org/api/v1',
    );

    expect(changed, isTrue);
    expect(ApiEndpoint.current, 'https://new.example.org/api/v1');
    expect(ApiEndpoint.siteOrigin, 'https://new.example.org');
    expect(notified, 'https://new.example.org/api/v1');
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('api_endpoint.override'),
      'https://new.example.org/api/v1',
    );
  });

  test('keeps the current address when the new one does not answer', () async {
    ApiEndpoint.clientFactory = serverOn({});

    final changed = await ApiEndpoint.applyRemote('https://broken.example.org');

    expect(changed, isFalse);
    expect(ApiEndpoint.current, ApiEndpoint.builtIn);
  });

  test('an empty remote value returns to the built-in address', () async {
    final builtInHost = Uri.parse(ApiEndpoint.builtIn).host;
    ApiEndpoint.clientFactory = serverOn({'new.example.org', builtInHost});
    await ApiEndpoint.applyRemote('https://new.example.org');

    final changed = await ApiEndpoint.applyRemote(null);

    expect(changed, isTrue);
    expect(ApiEndpoint.current, ApiEndpoint.builtIn);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('api_endpoint.override'), isNull);
  });

  test('init uses the saved address', () async {
    SharedPreferences.setMockInitialValues({
      'api_endpoint.override': 'https://saved.example.org/api/v1',
    });
    ApiEndpoint.clientFactory = serverOn({'saved.example.org'});

    await ApiEndpoint.init();

    expect(ApiEndpoint.current, 'https://saved.example.org/api/v1');
  });

  test(
    'init falls back to the built-in address when the saved one is dead',
    () async {
      SharedPreferences.setMockInitialValues({
        'api_endpoint.override': 'https://dead.example.org/api/v1',
      });
      ApiEndpoint.clientFactory = serverOn({
        Uri.parse(ApiEndpoint.builtIn).host,
      });

      await ApiEndpoint.init();
      await pumpEventQueue();

      expect(ApiEndpoint.current, ApiEndpoint.builtIn);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('api_endpoint.override'), isNull);
    },
  );
}
