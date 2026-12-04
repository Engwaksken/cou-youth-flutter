import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/screens/course_detail_screen.dart';
import 'package:cou_youth_mobile/screens/quiz_screen.dart';
import 'package:cou_youth_mobile/services/course_service.dart';
import 'package:cou_youth_mobile/services/daily_verse_service.dart';
import 'package:cou_youth_mobile/services/quiz_service.dart';
import 'package:cou_youth_mobile/widgets/lesson_assignment_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

ApiClient _api(MockClientHandler handler) => ApiClient(
  baseUrl: 'https://example.org/api/v1',
  client: MockClient(handler),
);

void main() {
  group('Daily verse', () {
    test('reads the admins\' verse and version', () {
      final result = DailyVerseService.parse({
        'enabled': true,
        'verse': {
          'ref': 'Psalm 119:105',
          'text': 'Thy word is a lamp unto my feet',
          'translation_code': 'KJV',
        },
      });
      expect(result.enabled, isTrue);
      expect(result.verse?.reference, 'Psalm 119:105');
      expect(result.verse?.translation, 'KJV');
    });

    test('is hidden when admins turn it off', () {
      final result = DailyVerseService.parse({'enabled': false, 'verse': null});
      expect(result.enabled, isFalse);
      expect(result.verse, isNull);
    });
  });

  testWidgets('a written assignment is handed in and shows its status', (
    tester,
  ) async {
    http.BaseRequest? sent;
    final service = CourseService(
      _api((request) async {
        sent = request;
        return http.Response(
          jsonEncode({
            'message': 'Assignment handed in. A leader will review it.',
            'submission': {
              'status': 'submitted',
              'status_label': 'Waiting for review',
              'body': 'God provided school fees.',
            },
          }),
          201,
        );
      }),
    );
    Map<String, dynamic>? saved;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) => LessonAssignmentCard(
                lessonId: 11,
                assignment: {
                  'instructions': 'Share a testimony.',
                  'submission_type': 'text',
                  'required': true,
                  'submission': saved,
                },
                service: service,
                canSubmit: true,
                onSubmitted: (value) => setState(() => saved = value),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Share a testimony.'), findsOneWidget);
    expect(find.text('Required'), findsOneWidget);

    await tester.tap(find.text('Hand in assignment'));
    await tester.pump();
    expect(find.text('Write your answer before handing in.'), findsOneWidget);
    expect(sent, isNull);

    await tester.enterText(find.byType(TextField), 'God provided school fees.');
    await tester.tap(find.text('Hand in assignment'));
    await tester.pumpAndSettle();

    expect(sent?.url.path, '/api/v1/lessons/11/assignment');
    final body = (sent as http.Request).body;
    expect(sent?.headers['content-type'], startsWith('multipart/form-data'));
    expect(body, contains('name="body"'));
    expect(body, contains('God provided school fees.'));
    expect(saved?['status'], 'submitted');
    expect(find.text('Waiting for review'), findsOneWidget);
  });

  testWidgets('the final exam is locked until every lesson is done', (
    tester,
  ) async {
    final service = CourseService(
      _api(
        (request) async => http.Response(
          jsonEncode({
            'id': 7,
            'title': 'Walking with Jesus',
            'availability': 'open',
            'pass_mark': 70,
            'is_enrolled': true,
            'enrolment': {'progress_percent': 50},
            'progress': {
              'lessons_done': 1,
              'lessons_total': 2,
              'has_exam': true,
            },
            'quizzes': <dynamic>[],
            'exams': [
              {
                'id': 5,
                'title': 'Final exam',
                'questions_count': 10,
                'time_limit_label': '30 mins',
                'unlocked': false,
              },
            ],
            'lessons': <dynamic>[],
          }),
          200,
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: CourseDetailScreen(courseId: 7, service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Final exam'), findsWidgets);
    expect(
      find.text('Opens once you have completed every lesson.'),
      findsOneWidget,
    );
  });

  testWidgets('a timed exam shows the clock and hands itself in', (
    tester,
  ) async {
    var submitted = false;
    final api = _api((request) async {
      if (request.method == 'POST') {
        submitted = true;
        return http.Response(
          jsonEncode({
            'message':
                'Time ran out before your answers arrived, so this attempt scores 0%.',
            'attempt': {'percentage': 0, 'passed': false},
          }),
          201,
        );
      }
      return http.Response(
        jsonEncode({
          'kind': 'exam',
          'pass_mark': 70,
          'can_submit': true,
          'time_limit_minutes': 30,
          'seconds_left': 3,
          'quiz': {
            'title': 'Final exam',
            'questions': [
              {
                'id': 1,
                'question': 'Who is the Son of God?',
                'type': 'single_choice',
                'options': ['Jesus', 'Moses'],
              },
            ],
          },
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: QuizScreen(quizId: 5, service: QuizService(api))),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Time left'), findsOneWidget);
    expect(find.text('0:03'), findsOneWidget);
    expect(find.text('Submit exam'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(submitted, isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('Take the exam again'), findsOneWidget);
  });
}
