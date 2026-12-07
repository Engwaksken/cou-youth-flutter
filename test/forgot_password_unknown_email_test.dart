import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/screens/auth_recovery_screen.dart';
import 'package:cou_youth_mobile/services/auth_recovery_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _missing =
    'We could not find an account with this email address. Check it, or sign up.';

AuthRecoveryService _service() => AuthRecoveryService(
      api: ApiClient(
        baseUrl: 'https://example.org/api/v1',
        client: MockClient((request) async {
          final email = (jsonDecode(request.body) as Map)['email'];
          if (email == 'grace@example.com') {
            return http.Response(jsonEncode({'message': 'Sent'}), 200);
          }
          return http.Response(
            jsonEncode({
              'message': _missing,
              'errors': {
                'email': [_missing],
              },
            }),
            422,
          );
        }),
      ),
    );

Future<void> _request(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextField).first, email);
  await tester.ensureVisible(find.text('Send code'));
  await tester.tap(find.text('Send code'));
  // The screen keeps an animation running, so pump a few frames rather than settle.
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('an unknown email is flagged on the field and no code is sent', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AuthRecoveryScreen(onSignedIn: () {}, service: _service()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await _request(tester, 'nobody@example.com');
    expect(find.text(_missing), findsOneWidget);
    expect(find.textContaining('has been sent'), findsNothing);

    await _request(tester, 'grace@example.com');
    expect(find.text(_missing), findsNothing);
    expect(
      find.text('A password reset code has been sent to grace@example.com.'),
      findsOneWidget,
    );
  });
}
