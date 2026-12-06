import 'package:cou_youth_mobile/widgets/payment_status_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _donation(
  String status, [
  Map<String, dynamic>? summary,
]) => {'id': 7, 'status': status, 'summary': ?summary};

Future<PaymentStatusResult?> _open(
  WidgetTester tester,
  Future<Map<String, dynamic>> Function(int) check, {
  Map<String, dynamic>? initial,
  Duration timeout = const Duration(minutes: 3),
}) async {
  PaymentStatusResult? result;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await showDialog<PaymentStatusResult>(
              context: context,
              builder: (_) => PaymentStatusDialog(
                donationId: 7,
                check: check,
                initial: initial,
                interval: const Duration(milliseconds: 50),
                timeout: timeout,
              ),
            );
          },
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pump();
  return result;
}

void main() {
  testWidgets('waits for the PIN, then shows success with the receipt', (
    tester,
  ) async {
    var calls = 0;
    await _open(
      tester,
      (_) async => ++calls < 3
          ? _donation('pending', {
              'title': 'Check your phone',
              'amount': 'UGX 20,000',
              'prompt': true,
              'message': 'A payment prompt has been sent to 256772123456.',
            })
          : _donation('successful', {
              'title': 'Thank you for your gift!',
              'amount': 'UGX 20,000',
              'message': 'Your payment has been confirmed.',
              'receipt_number': 'COU-RCP-1',
              'method': 'Mobile Money',
              'emailed_to': 'giver@example.org',
            }),
    );
    await tester.pump(const Duration(milliseconds: 10));

    expect(find.text('Check your phone'), findsOneWidget);
    expect(find.text('UGX 20,000'), findsOneWidget);
    expect(find.textContaining('enter your PIN'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Thank you for your gift!'), findsOneWidget);
    expect(find.text('COU-RCP-1'), findsOneWidget);
    expect(find.text('giver@example.org'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(calls, 3);
  });

  testWidgets('a declined payment says why and offers to try again', (
    tester,
  ) async {
    PaymentStatusResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showDialog<PaymentStatusResult>(
                context: context,
                builder: (_) => PaymentStatusDialog(
                  donationId: 7,
                  check: (_) async => _donation('failed', {
                    'title': 'Payment not completed',
                    'message': 'Insufficient balance. No money was taken.',
                  }),
                  interval: const Duration(milliseconds: 50),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Payment not completed'), findsOneWidget);
    expect(
      find.text('Insufficient balance. No money was taken.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(result?.retry, isTrue);
    expect(result?.status, 'failed');
  });

  testWidgets('an already finished payment shows its result without asking', (
    tester,
  ) async {
    var calls = 0;
    await _open(tester, (_) async {
      calls++;
      return const {};
    }, initial: _donation('test_successful'));
    await tester.pumpAndSettle();

    expect(find.text('Test payment successful'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets(
    'stops waiting after the time limit and says the receipt will follow',
    (tester) async {
      await _open(
        tester,
        (_) async => _donation('pending'),
        timeout: const Duration(milliseconds: 120),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.text('Still waiting for confirmation'), findsOneWidget);
      expect(find.textContaining('receipt will be emailed'), findsOneWidget);
    },
  );
}
