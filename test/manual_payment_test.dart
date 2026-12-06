import 'package:cou_youth_mobile/widgets/manual_payment_details.dart';
import 'package:cou_youth_mobile/widgets/payment_status_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the merchant code and bank account to pay to', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ManualPaymentDetails(
              details: {
                'merchant': {
                  'network': 'MTN MoMoPay',
                  'code': '123456',
                  'name': 'COU Youth Ministry',
                  'ussd': '*165*3*123456#',
                },
                'bank': {
                  'bank': 'Stanbic Bank Uganda',
                  'account_name': 'Church of Uganda Youth Ministry',
                  'account_number': '9030012345678',
                },
                'instructions': 'Use your name as the reason.',
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('MTN MoMoPay'), findsOneWidget);
    expect(find.text('123456'), findsOneWidget);
    expect(find.text('*165*3*123456#'), findsOneWidget);
    expect(find.text('Stanbic Bank Uganda'), findsOneWidget);
    expect(find.text('9030012345678'), findsOneWidget);
    expect(find.text('Use your name as the reason.'), findsOneWidget);
    expect(find.byTooltip('Copy Merchant code'), findsOneWidget);
    expect(find.byTooltip('Copy Account number'), findsOneWidget);
  });

  testWidgets(
    'a sent transaction ID shows as awaiting confirmation and stops asking',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => PaymentStatusDialog(
                  donationId: 7,
                  interval: const Duration(milliseconds: 50),
                  check: (_) async {
                    calls++;
                    return {
                      'id': 7,
                      'status': 'pending',
                      'summary': {
                        'state': 'awaiting',
                        'title': 'Payment sent for confirmation',
                        'message':
                            'Thank you! We received your transaction ID.',
                        'payer_reference': '12345678901',
                        'method': 'MoMoPay & bank',
                      },
                    };
                  },
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.text('Payment sent for confirmation'), findsOneWidget);
      expect(find.text('12345678901'), findsOneWidget);
      expect(find.text('Awaiting confirmation'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(calls, 1);
    },
  );
}
