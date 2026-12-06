import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/core/api/api_endpoint.dart';
import 'package:cou_youth_mobile/services/church_locator_service.dart';
import 'package:cou_youth_mobile/widgets/youth_media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final churches = [
    {
      'organisation_unit': {'name': "St Luke's Ntinda"},
      'address': 'Ntinda Road',
      'parish': 'Ntinda Parish',
      'diocese': 'Kampala Diocese',
      'latitude': 0.354,
      'longitude': 32.614,
    },
    {
      'name': 'All Saints Cathedral',
      'address': 'Nakasero Hill',
      'diocese': 'Kampala Diocese',
      'latitude': '0.320',
      'longitude': '32.580',
    },
    {
      'name': 'St James Ruharo',
      'address': 'Mbarara',
      'diocese': 'Ankole Diocese',
    },
  ];

  late Uri lastRequest;
  ChurchLocatorService service() => ChurchLocatorService(
    ApiClient(
      baseUrl: 'https://example.org/api/v1',
      client: MockClient((request) async {
        lastRequest = request.url;
        // An older server that ignores q and returns everything.
        return http.Response(jsonEncode({'data': churches}), 200);
      }),
    ),
  );

  test('search filters by name, parish, diocese and address', () async {
    Future<List<String>> names(String q) async =>
        (await service().search(q)).map(ChurchLocatorService.name).toList();

    expect(await names(''), hasLength(3));
    expect(await names('luke'), ["St Luke's Ntinda"]);
    expect(await names('nakasero'), ['All Saints Cathedral']);
    expect(await names('kampala diocese'), hasLength(2));
    expect(await names('ankole'), ['St James Ruharo']);
    expect(await names('gulu'), isEmpty);
    expect(lastRequest.queryParameters['q'], 'gulu');
  });

  test('near me sends the position and sorts nearest first', () async {
    final results = await service().search(
      '',
      latitude: 0.3476,
      longitude: 32.5825,
    );

    expect(lastRequest.queryParameters['lat'], '0.347600');
    expect(results.map(ChurchLocatorService.name).toList(), [
      'All Saints Cathedral',
      "St Luke's Ntinda",
      'St James Ruharo', // no coordinates: last
    ]);
    expect(ChurchLocatorService.distanceKm(results.first)!, lessThan(4));
  });

  test('media urls resolve storage paths and fix local or http hosts', () {
    final site = ApiEndpoint.siteOrigin; // https://… (built-in address)
    final host = Uri.parse(site).host;

    expect(
      MediaUrl.image({'featured_image': 'content/images/a.jpg'}),
      '$site/storage/content/images/a.jpg',
    );
    expect(
      MediaUrl.image({'image_url': 'http://localhost/storage/a.jpg'}),
      '$site/storage/a.jpg',
    );
    expect(
      MediaUrl.video({'video_url': 'http://$host/storage/v.mp4'}),
      '$site/storage/v.mp4',
    );
    expect(
      MediaUrl.resolve('http://localhost/api/v1/media?signature=abc'),
      'http://localhost/api/v1/media?signature=abc',
    );
    expect(
      MediaUrl.image({'external_url': 'https://youtu.be/dQw4w9WgXcQ'}),
      'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
    );
    expect(
      MediaUrl.courseImage({
        'visual_type': 'icon',
        'image_url': 'https://x/a.jpg',
      }),
      isNull,
    );
  });
}
