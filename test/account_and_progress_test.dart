import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/services/account_service.dart';
import 'package:cou_youth_mobile/services/auth_service.dart';
import 'package:cou_youth_mobile/services/progress_service.dart';
import 'package:cou_youth_mobile/widgets/progress_report_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  tearDown(AccountService.clear);

  test('reads a leader account from the platform', () {
    AccountService.updateFrom({
      'account': {
        'is_admin': true,
        'has_youth_profile': false,
        'can_view_youth_progress': true,
        'admin_url': 'https://example.org/admin',
        'roles': [
          {'role': 'diocesan_admin', 'label': 'Diocesan Admin', 'unit': 'Namirembe Diocese'},
        ],
      },
    });

    final account = AccountService.current.value!;
    expect(account.hasLeaderTools, isTrue);
    expect(account.hasYouthProfile, isFalse);
    expect(account.canViewYouthProgress, isTrue);
    expect(account.adminUrl, 'https://example.org/admin');
    expect(account.roles.single.display, 'Diocesan Admin · Namirembe Diocese');
  });

  test('a youth account has no leader tools', () {
    AccountService.updateFrom({
      'account': {'is_admin': false, 'has_youth_profile': true, 'roles': <dynamic>[], 'admin_url': null},
    });

    final account = AccountService.current.value!;
    expect(account.hasLeaderTools, isFalse);
    expect(account.adminUrl, isNull);
  });

  test('a response without an account block leaves the account unchanged', () {
    AccountService.updateFrom({'user': {'id': 1}});
    expect(AccountService.current.value, isNull);
  });

  test('a login asking for a code is recognised', () {
    expect(AuthService.requiresTwoFactor({'two_factor_required': true, 'challenge': 'abc'}), isTrue);
    expect(AuthService.requiresTwoFactor({'token': 'x'}), isFalse);
  });

  test('youth progress list sends filters and reads the page', () async {
    late Uri requested;
    final client = MockClient((request) async {
      requested = request.url;
      return http.Response(
        jsonEncode({
          'data': [
            {'id': 7, 'name': 'Grace', 'profile_percent': 71},
          ],
          'meta': {'current_page': 1, 'last_page': 3, 'total': 51},
          'stats': {'youth': 51},
          'filters': {
            'dioceses': [
              {'id': 2, 'name': 'Namirembe'},
            ],
            'age_groups': {'teen': 'Teens'},
            'learning': {'none': 'No courses yet'},
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final service = ProgressService(api: ApiClient(baseUrl: 'https://example.org/api/v1', client: client));

    final page = await service.youth(query: 'gra', dioceseId: 2, learning: 'none');

    expect(requested.path, '/api/v1/admin/youth-progress');
    expect(requested.queryParameters, {'q': 'gra', 'diocese_id': '2', 'learning': 'none', 'page': '1'});
    expect(page.items.single['name'], 'Grace');
    expect(page.hasMore, isTrue);
    expect(page.total, 51);
    expect(page.ageGroups['teen'], 'Teens');
  });

  testWidgets('progress report shows courses and next steps', (tester) async {
    Map<String, dynamic>? tapped;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ProgressReportView(
          report: {
            'profile': {
              'percent': 57,
              'checks': [
                {'label': 'Profile photo', 'done': false},
              ],
            },
            'totals': {'enrolled': 1, 'completed': 0, 'lessons_done': 1, 'certificates': 0, 'academy_certified': 0},
            'courses': [
              {'course_id': 3, 'title': 'Faith Foundations', 'status': 'in_progress', 'percent': 50, 'lessons_done': 1, 'lessons_total': 2, 'quizzes_total': 1, 'quizzes_passed': 0, 'best_score': 40},
            ],
            'academy': <dynamic>[],
            'engagement': {'streak_current': 2, 'streak_best': 5},
            'next_steps': [
              {'icon': 'fa-user-pen', 'text': 'Finish your profile: add profile photo.', 'target': {'screen': 'profile'}},
            ],
          },
          onNextStep: (target) => tapped = target,
        ),
      ),
    ));

    await tester.tap(find.text('Finish your profile: add profile photo.'));
    expect(tapped, {'screen': 'profile'});

    await tester.scrollUntilVisible(find.text('Faith Foundations'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Faith Foundations'), findsOneWidget);
    expect(find.textContaining('Quizzes 0/1 passed (best 40%)'), findsOneWidget);
  });
}
