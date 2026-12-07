import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/screens/course_detail_screen.dart';
import 'package:cou_youth_mobile/services/course_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('reads the department and tutors from the course', () {
    final course = {
      'department': {'id': 2, 'name': 'Bible Study'},
      'tutors': [
        {'id': 5, 'name': 'Rev. Grace', 'photo_url': null},
        {'id': 6, 'name': '', 'photo_url': null},
      ],
    };

    expect(CourseJson.department(course), 'Bible Study');
    expect(CourseJson.tutors(course).map((t) => t.name), ['Rev. Grace']);
    expect(CourseJson.department({'department': null}), '');
    expect(CourseJson.tutors({}), isEmpty);
  });

  testWidgets('the course screen shows its department and tutors', (
    tester,
  ) async {
    final service = CourseService(
      ApiClient(
        baseUrl: 'https://example.org/api/v1',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/courses/7')) {
            return http.Response(
              jsonEncode({
                'id': 7,
                'title': 'Romans',
                'age_category': 'all',
                'availability': 'open',
                'pass_mark': 70,
                'is_enrolled': false,
                'department': {'id': 2, 'name': 'Bible Study'},
                'tutors': [
                  {'id': 5, 'name': 'Rev. Grace', 'photo_url': null},
                  {'id': 6, 'name': 'Peter', 'photo_url': null},
                ],
                'quizzes': <dynamic>[],
                'lessons': <dynamic>[],
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: CourseDetailScreen(courseId: 7, service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bible Study'), findsOneWidget);
    expect(find.textContaining('Your tutors: '), findsOneWidget);
    expect(find.textContaining('Rev. Grace and Peter'), findsOneWidget);
  });
}
