import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/screens/donation_checkout_screen.dart';
import 'package:cou_youth_mobile/services/donation_checkout_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('tuition is paid in full, in the course currency', () {
    final payment = DonationCheckoutScreen.tuitionFor(
      courseId: 12,
      courseTitle: 'Leadership Basics',
      tuition: {'required': true, 'balance': 50000, 'currency': 'UGX'},
    );

    expect(payment['kind'], 'tuition');
    expect(payment['id'], 12);
    expect(payment['remaining'], 50000);
    expect(payment['minimum'], 50000);
    expect(payment['currency'], 'UGX');
  });

  testWidgets('paying tuition sends the course, not a campaign or fee', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    final service = DonationCheckoutService(
      api: ApiClient(
        baseUrl: 'https://example.org/api/v1',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/payment-gateways')) {
            return http.Response(
              jsonEncode({
                'data': [
                  {'id': 2, 'name': 'Card UGX', 'provider': 'flutterwave', 'currency': 'UGX'},
                ],
              }),
              200,
            );
          }
          if (request.method == 'POST' && request.url.path.endsWith('/donations')) {
            sent = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'data': {
                  'donation': {'id': 9, 'status': 'successful'},
                  'payment': {'message': 'Paid'},
                },
              }),
              201,
            );
          }
          return http.Response('{}', 200);
        }),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DonationCheckoutScreen(
          contribution: DonationCheckoutScreen.tuitionFor(
            courseId: 12,
            courseTitle: 'Leadership Basics',
            tuition: {'balance': 50000, 'currency': 'UGX'},
          ),
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pay tuition'), findsOneWidget);
    expect(find.text('Tuition: Leadership Basics'), findsOneWidget);
    expect(find.text('Donate anonymously'), findsNothing);

    await tester.ensureVisible(find.text('Proceed to pay'));
    await tester.tap(find.text('Proceed to pay'));
    await tester.pumpAndSettle();

    expect(sent?['course_id'], 12);
    expect(sent?['amount'], 50000);
    expect(sent?.containsKey('membership_fee_id'), isFalse);
    expect(sent?.containsKey('campaign_id'), isFalse);
    expect(find.text('Tuition paid'), findsOneWidget);
  });
}
