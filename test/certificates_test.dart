import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/screens/certificates_screen.dart';
import 'package:cou_youth_mobile/services/certificate_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _rows = [
  {
    'kind': 'course',
    'id': 7,
    'title': 'Walking with Jesus',
    'label': 'Certificate of completion',
    'certificate_number': 'COU-2026-0001-000007',
    'issued_at': '2026-11-02T10:00:00+03:00',
    'details': null,
    'course': {'id': 3, 'title': 'Walking with Jesus'},
  },
  {
    'kind': 'event',
    'id': 7,
    'title': 'Youth Conference 2026',
    'label': 'Certificate of attendance',
    'certificate_number': 'EVT-ABC123',
    'issued_at': '2026-12-01T10:00:00+03:00',
    'details': '28 Nov 2026 to 30 Nov 2026 · Cathedral Hall',
    'event': {'id': 9, 'title': 'Youth Conference 2026'},
  },
];

void main() {
  test(
    'reads course and event certificates, newest first, and older course rows',
    () async {
      late Uri asked;
      final service = CertificateService(
        api: ApiClient(
          baseUrl: 'https://example.org/api/v1',
          client: MockClient((request) async {
            asked = request.url;
            return http.Response(
              jsonEncode({
                'data': [
                  ..._rows,
                  // An older server's course row: no kind or title.
                  {
                    'id': 2,
                    'certificate_number': 'COU-OLD',
                    'issued_at': '2025-01-01T00:00:00Z',
                    'course': {'title': 'Old course'},
                  },
                ],
              }),
              200,
            );
          }),
        ),
      );

      final list = await service.list();

      expect(asked.queryParameters['include'], 'events');
      expect(list.map((c) => c.title), [
        'Youth Conference 2026',
        'Walking with Jesus',
        'Old course',
      ]);
      expect(list.first.kind, CertificateKind.event);
      expect(list.first.details, contains('Cathedral Hall'));
      expect(list.last.kind, CertificateKind.course);
      expect(list.last.label, 'Certificate of completion');
    },
  );

  testWidgets('event certificates show, filter and open in the browser', (
    tester,
  ) async {
    final opened = <String>[];
    final requests = <String>[];
    final service = CertificateService(
      api: ApiClient(
        baseUrl: 'https://example.org/api/v1',
        client: MockClient((request) async {
          requests.add('${request.method} ${request.url.path}');
          if (request.url.path.endsWith('/links')) {
            return http.Response(
              jsonEncode({
                'data': {
                  'view_url':
                      'https://example.org/certificates/shared/event/7?signature=v',
                  'pdf_url':
                      'https://example.org/certificates/shared/event/7?download=1&signature=p',
                },
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'data': _rows}), 200);
        }),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CertificatesScreen(
          service: service,
          openUrl: (context, url) async => opened.add(url),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Youth Conference 2026'), findsOneWidget);
    expect(find.text('Walking with Jesus'), findsOneWidget);
    expect(find.text('Events (1)'), findsOneWidget);

    await tester.tap(find.text('Events (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Walking with Jesus'), findsNothing);

    await tester.tap(find.text('Youth Conference 2026'));
    await tester.pumpAndSettle();
    expect(find.text('Certificate of Attendance'), findsOneWidget);
    expect(find.textContaining('Cathedral Hall'), findsOneWidget);

    await tester.tap(find.text('Download PDF'));
    await tester.pumpAndSettle();

    expect(requests, contains('POST /api/v1/certificates/event/7/links'));
    expect(opened, [
      'https://example.org/certificates/shared/event/7?download=1&signature=p',
    ]);
  });
}
