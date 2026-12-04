import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/core/api/api_config.dart';
import 'package:cou_youth_mobile/screens/course_detail_screen.dart';
import 'package:cou_youth_mobile/services/course_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _course({required bool enrolled}) => {
  'id': 7,
  'title': 'Walking with Jesus',
  'age_category': 'all',
  'availability': 'open',
  'pass_mark': 70,
  'is_enrolled': enrolled,
  'enrolment': enrolled ? {'progress_percent': 0, 'completed_at': null} : null,
  'progress': enrolled
      ? {'lessons_done': 0, 'lessons_total': 1, 'score': null, 'passed': true}
      : null,
  'quizzes': <dynamic>[],
  'lessons': [
    enrolled
        ? {
            'id': 11,
            'title': 'Prayer basics',
            'duration_label': '60 mins',
            'locked': false,
            'is_completed': false,
            'sections': [
              {
                'key': 'objectives',
                'heading': 'Learning objectives',
                'type': 'list',
                'items': ['Pray daily', 'Listen to God'],
              },
              {
                'key': 'memory_verse',
                'heading': 'Memory verse',
                'type': 'text',
                'text': 'Pray without ceasing.',
              },
            ],
            'quiz': null,
          }
        : {
            'id': 11,
            'title': 'Prayer basics',
            'duration_label': '60 mins',
            'locked': true,
          },
  ],
};

void main() {
  setUp(() => ApiConfig.client.authToken = 'test-token');
  tearDown(() => ApiConfig.client.authToken = null);

  testWidgets('enrolling shows Enrolled and lessons then open', (tester) async {
    var enrolled = false;
    final client = MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.path.endsWith('/courses/7/enrol')) {
        enrolled = true;
        return http.Response(
          jsonEncode({
            'message': 'You are now enrolled.',
            'is_enrolled': true,
            'enrolment': {'progress_percent': 0},
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/courses/7')) {
        return http.Response(jsonEncode(_course(enrolled: enrolled)), 200);
      }
      return http.Response('{}', 404);
    });
    final service = CourseService(
      ApiClient(baseUrl: 'https://example.org/api/v1', client: client),
    );

    await tester.pumpWidget(
      MaterialApp(home: CourseDetailScreen(courseId: 7, service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Enrol in course'), findsOneWidget);
    expect(find.text('Enrolled'), findsNothing);
    expect(find.text('60 mins'), findsOneWidget);

    // Before enrolling, a lesson tap explains why it is locked.
    await tester.tap(find.text('Prayer basics'));
    await tester.pump();
    expect(
      find.text('Enrol in this course to open its lessons.'),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));

    await tester.tap(find.text('Enrol in course'));
    await tester.pumpAndSettle();

    expect(find.text('Enrolled'), findsOneWidget);
    expect(find.text('Enrol in course'), findsNothing);
    expect(find.text('Start learning'), findsOneWidget);

    await tester.tap(find.text('Prayer basics'));
    await tester.pumpAndSettle();

    // The lesson screen shows the structured lesson.
    expect(find.text('By the end of this lesson you will'), findsOneWidget);
    expect(find.text('Listen to God'), findsOneWidget);
    expect(find.text('Pray without ceasing.'), findsOneWidget);
    expect(find.text('Mark complete'), findsOneWidget);
  });

  test('course JSON helpers read enrolment and progress', () {
    final course = _course(enrolled: true);
    expect(CourseJson.isEnrolled(course), isTrue);
    expect(
      CourseJson.progress({
        'enrolment': {'progress_percent': 40},
      }),
      40,
    );
    expect(
      CourseJson.isCompleted({
        'enrolment': {'completed_at': '2026-12-05'},
      }),
      isTrue,
    );
    expect(CourseJson.isEnrolled(_course(enrolled: false)), isFalse);
  });
}
