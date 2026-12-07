import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/screens/edit_profile_screen.dart';
import 'package:cou_youth_mobile/services/profile_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  late Map<String, dynamic>? saved;

  Map<String, dynamic> me({bool youth = true, String? typedChurch}) => {
    'user': {
      'id': 1,
      'name': 'Grace Akello',
      'email': 'grace@example.org',
      'phone': '256772000001',
    },
    'youth_profile': youth
        ? {
            'date_of_birth': '2005-04-12',
            'diocese_id': 7,
            'organisation_unit_id': typedChurch == null ? 70 : null,
            'other_church_name': typedChurch,
            'church_name': typedChurch ?? "St Paul's",
            'school_institution': 'Makerere University',
            'interests': ['Music'],
            'talents': <String>[],
            'skills': <String>[],
            'ministry_interests': <String>[],
            'profile_public': false,
          }
        : null,
    'verification': {'phone_verified': true},
  };

  ProfileService service({
    bool youth = true,
    String? typedChurch,
    http.Response Function(Map<String, dynamic>)? onSave,
  }) {
    final client = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'PATCH' && path.endsWith('/me')) {
        saved = jsonDecode(request.body) as Map<String, dynamic>;
        return onSave?.call(saved!) ??
            _json({'message': 'Profile updated successfully.'});
      }
      if (path.endsWith('/me')) {
        return _json(me(youth: youth, typedChurch: typedChurch));
      }
      if (path.endsWith('/profile-options')) {
        return _json({
          'dioceses': [
            {'id': 7, 'name': 'Kampala Diocese'},
            {'id': 9, 'name': 'Mbale Diocese'},
          ],
        });
      }
      if (path.endsWith('/profile-options/churches')) {
        final diocese = request.url.queryParameters['diocese_id'];
        return _json({
          'data': diocese == '7'
              ? [
                  {'id': 70, 'name': "St Paul's", 'parish': 'Mengo Parish'},
                ]
              : [
                  {'id': 90, 'name': 'Nabumali Church', 'parish': null},
                ],
        });
      }
      return _json({'message': 'Not found'}, 404);
    });
    return ProfileService(
      client: ApiClient(baseUrl: 'https://example.org/api/v1', client: client),
    );
  }

  Future<void> open(WidgetTester tester, ProfileService service) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: EditProfileScreen(service: service)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester) async {
    final save = find.text('Save changes');
    await tester.scrollUntilVisible(
      save,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
  }

  setUp(() => saved = null);

  testWidgets('shows every profile field filled in from the platform', (
    tester,
  ) async {
    await open(tester, service());

    expect(find.text('Grace Akello'), findsOneWidget);
    // Date of birth shows as Day / Month / Year dropdowns.
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Apr'), findsOneWidget);
    expect(find.text('2005'), findsOneWidget);
    expect(find.text('Kampala Diocese'), findsOneWidget);
    expect(find.text("St Paul's · Mengo Parish"), findsOneWidget);
    expect(find.text('Makerere University'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Music'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Music'), findsOneWidget);
    expect(
      find.textContaining('A verified number can only be changed'),
      findsOneWidget,
    );
    expect(find.text('Talents'), findsOneWidget);
    expect(find.text('Ministry interests'), findsOneWidget);
  });

  testWidgets('changing diocese clears the church and saves the new choices', (
    tester,
  ) async {
    await open(tester, service());

    await tester.tap(find.text('Kampala Diocese'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mbale Diocese'));
    await tester.pumpAndSettle();
    expect(find.text('Choose your local church'), findsOneWidget);

    await tester.tap(find.text('Choose your local church'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nabumali Church'));
    await tester.pumpAndSettle();

    final talents = find.widgetWithText(TextField, 'Talents');
    await tester.scrollUntilVisible(
      talents,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(talents, 'Singing, Drums');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    await tapSave(tester);

    expect(saved, isNotNull);
    expect(saved!['diocese_id'], 9);
    expect(saved!['organisation_unit_id'], 90);
    expect(saved!['date_of_birth'], '2005-04-12');
    expect(saved!['talents'], ['Singing', 'Drums']);
    expect(saved!['interests'], ['Music']);
    expect(
      saved!.containsKey('phone'),
      isFalse,
      reason: 'a verified number is not sent',
    );
  });

  testWidgets('a member can type a church that is not listed', (
    tester,
  ) async {
    await open(tester, service());

    await tester.tap(find.text("St Paul's · Mengo Parish"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other (type my church)'));
    await tester.pumpAndSettle();

    final churchName = find.widgetWithText(TextFormField, "Your church's name");
    expect(churchName, findsOneWidget);

    // Saving with no name asks for one.
    await tapSave(tester);
    expect(saved, isNull);
    expect(find.text('Type the name of your church.'), findsOneWidget);

    await tester.scrollUntilVisible(
      churchName,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(churchName, ' St Mark Church, Kireka ');
    await tester.pumpAndSettle();
    await tapSave(tester);

    expect(saved, isNotNull);
    expect(saved!['organisation_unit_id'], isNull);
    expect(saved!['other_church_name'], 'St Mark Church, Kireka');
  });

  testWidgets('a typed church loads back into the form', (tester) async {
    await open(tester, service(typedChurch: 'St Mark Church, Kireka'));

    expect(find.text('Other (not in the list)'), findsOneWidget);
    expect(find.text('St Mark Church, Kireka'), findsOneWidget);

    await tapSave(tester);
    expect(saved!['organisation_unit_id'], isNull);
    expect(saved!['other_church_name'], 'St Mark Church, Kireka');
  });

  testWidgets('shows the server message under the field it is about', (
    tester,
  ) async {
    await open(
      tester,
      service(
        onSave: (_) => _json({
          'message': 'Choose a local church in your selected diocese.',
          'errors': {
            'organisation_unit_id': [
              'Choose a local church in your selected diocese.',
            ],
          },
        }, 422),
      ),
    );

    await tapSave(tester);

    expect(find.text('Please check the highlighted fields.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Choose a local church in your selected diocese.'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('Choose a local church in your selected diocese.'),
      findsOneWidget,
    );
  });

  testWidgets('staff accounts see and send only their account details', (
    tester,
  ) async {
    await open(tester, service(youth: false));

    expect(find.text('Your church'), findsNothing);
    expect(find.text('Date of birth'), findsNothing);

    await tapSave(tester);

    expect(saved!.keys.toSet(), {'name', 'email'});
  });
}
