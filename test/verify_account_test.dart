import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/screens/verify_account_screen.dart';
import 'package:cou_youth_mobile/services/account_service.dart';
import 'package:cou_youth_mobile/services/account_verification_service.dart';
import 'package:cou_youth_mobile/widgets/verify_account_banner.dart';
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
  late List<String> calls;
  late Map<String, dynamic> lastBody;

  AccountVerificationService service({bool wrongCode = false}) {
    final client = MockClient((request) async {
      calls.add(request.url.path.replaceFirst('/api/v1', ''));
      lastBody = request.body.isEmpty
          ? {}
          : jsonDecode(request.body) as Map<String, dynamic>;
      if (request.url.path.endsWith('/verify') && wrongCode) {
        return _json({
          'message': 'The code is incorrect.',
          'errors': {
            'code': ['The code is incorrect.'],
          },
        }, 422);
      }
      if (request.url.path.endsWith('/phone/request')) {
        return _json({'message': 'Sent', 'phone': '256772123456'});
      }
      return _json({'message': 'OK'});
    });
    return AccountVerificationService(
      api: ApiClient(baseUrl: 'https://example.org/api/v1', client: client),
    );
  }

  Future<bool?> open(
    WidgetTester tester,
    AccountVerificationService service, {
    bool codeAlreadySent = false,
  }) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => VerifyAccountScreen(
                        service: service,
                        codeAlreadySent: codeAlreadySent,
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return result;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  setUp(() {
    calls = [];
    lastBody = {};
    AccountService.clear();
    AccountService.verification.value = const VerificationStatus(
      verified: false,
      email: 'grace@example.org',
    );
  });

  test('reads verification from /me and from a sign-in', () {
    AccountService.updateFrom({
      'user': {'email': 'a@b.org', 'phone': '256772000001'},
      'verification': {
        'verified': false,
        'phone_verification_required': true,
        'verification_channels': ['email'],
        'default_channel': 'email',
      },
      'account': {'is_admin': false},
    });
    expect(AccountService.needsVerification, isTrue);
    expect(AccountService.verification.value!.channels, ['email']);

    AccountService.updateFrom({
      'user': {'email': 'a@b.org', 'verified': true},
    });
    expect(AccountService.needsVerification, isFalse);
  });

  test('verification switched off never asks', () {
    AccountService.updateFrom({
      'verification': {'verified': false, 'phone_verification_required': false},
    });
    expect(AccountService.needsVerification, isFalse);
  });

  testWidgets('after sign-up the emailed code is entered and verified', (
    tester,
  ) async {
    final api = service();
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async => result = await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) =>
                    VerifyAccountScreen(service: api, codeAlreadySent: true),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(
      find.text('We sent a 6-digit code to grace@example.org. Enter it below.'),
      findsOneWidget,
    );

    await tapText(tester, 'Verify');
    expect(find.text('Enter the 6-digit code.'), findsOneWidget);
    expect(calls, isEmpty);

    await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '123456');
    await tapText(tester, 'Verify');

    expect(calls, ['/auth/email/verify']);
    expect(lastBody, {'code': '123456'});
    expect(result, isTrue);
    expect(AccountService.needsVerification, isFalse);
  });

  testWidgets('a wrong code shows under the code box', (tester) async {
    await open(tester, service(wrongCode: true), codeAlreadySent: true);

    await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '000000');
    await tapText(tester, 'Verify');

    expect(find.text('The code is incorrect.'), findsOneWidget);
    expect(AccountService.needsVerification, isTrue);
  });

  testWidgets('a member who skipped can send a code by SMS later', (tester) async {
    await open(tester, service());

    await tapText(tester, 'Phone (SMS)');
    await tester.enterText(find.widgetWithText(TextField, 'Mobile number'), '0772 123456');
    await tapText(tester, 'Send code');

    expect(calls, ['/auth/phone/request']);
    expect(find.text('We sent a 6-digit code to 256772123456. Enter it below.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '654321');
    await tapText(tester, 'Verify');

    expect(calls.last, '/auth/phone/verify');
    expect(lastBody, {'phone': '256772123456', 'code': '654321'});
    expect(AccountService.needsVerification, isFalse);
  });

  testWidgets('the banner shows only while the account is unverified', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VerifyAccountBanner())),
    );
    expect(find.text('Verify your account'), findsOneWidget);

    AccountService.markVerified();
    await tester.pump();
    expect(find.text('Verify your account'), findsNothing);
  });
}
