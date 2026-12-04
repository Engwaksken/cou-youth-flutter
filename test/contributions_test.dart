import 'dart:convert';

import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/screens/contributions_screen.dart';
import 'package:cou_youth_mobile/screens/donation_checkout_screen.dart';
import 'package:cou_youth_mobile/services/donation_checkout_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

DonationCheckoutService _service(MockClientHandler handler) =>
    DonationCheckoutService(
      api: ApiClient(
        baseUrl: 'https://example.org/api/v1',
        client: MockClient(handler),
      ),
    );

const _fee = {
  'id': 3,
  'name': 'Annual membership',
  'year': 2026,
  'organisation': null,
  'currency': 'UGX',
  'amount': 20000,
  'paid': 5000,
  'remaining': 15000,
  'minimum': 100,
  'due_date': '2026-12-31',
  'is_paid': false,
  'is_overdue': false,
};

void main() {
  testWidgets('contributions show what is paid and left to pay', (
    tester,
  ) async {
    final service = _service(
      (request) async => http.Response(
        jsonEncode({
          'success': true,
          'data': [
            _fee,
            {
              ..._fee,
              'id': 4,
              'name': 'Diocese levy',
              'paid': 5000,
              'amount': 5000,
              'remaining': 0,
              'is_paid': true,
            },
          ],
        }),
        200,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: ContributionsScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Annual membership, 2026'), findsOneWidget);
    expect(find.text('UGX 5,000 of 20,000 paid'), findsOneWidget);
    expect(find.text('Pay UGX 15,000'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Diocese levy, 2026'), findsOneWidget);
  });

  testWidgets('paying a contribution sends the fee, not a campaign', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    final requested = <String>[];
    final service = _service((request) async {
      requested.add(request.url.path);
      if (request.url.path.endsWith('/payment-gateways')) {
        return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 1,
                'name': 'Card USD',
                'provider': 'flutterwave',
                'currency': 'USD',
              },
              {
                'id': 2,
                'name': 'Card UGX',
                'provider': 'flutterwave',
                'currency': 'UGX',
              },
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
    });

    await tester.pumpWidget(
      MaterialApp(
        home: DonationCheckoutScreen(
          contribution: Map<String, dynamic>.from(_fee),
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pay contribution'), findsOneWidget);
    expect(find.text('UGX 15,000 left to pay'), findsOneWidget);
    // Only the gateway in the fee's currency, and no campaign or anonymity.
    expect(find.text('Card UGX'), findsOneWidget);
    expect(find.text('Card USD'), findsNothing);
    expect(find.text('Donate anonymously'), findsNothing);
    expect(requested.any((p) => p.endsWith('/donation-campaigns')), isFalse);

    final amount = find.byType(TextFormField).first;
    await tester.enterText(amount, '20000');
    await tester.ensureVisible(find.text('Proceed to pay'));
    await tester.tap(find.text('Proceed to pay'));
    await tester.pumpAndSettle();
    expect(find.text('You have UGX 15,000 left to pay.'), findsOneWidget);
    expect(sent, isNull);

    await tester.enterText(amount, '15000');
    await tester.ensureVisible(find.text('Proceed to pay'));
    await tester.tap(find.text('Proceed to pay'));
    await tester.pumpAndSettle();

    expect(sent?['membership_fee_id'], 3);
    expect(sent?.containsKey('campaign_id'), isFalse);
    expect(sent?['payment_gateway_id'], 2);
    expect(sent?['currency'], 'UGX');
    expect(find.text('Contribution paid'), findsOneWidget);
  });
}
