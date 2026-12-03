import 'package:cou_youth_mobile/app/app_features.dart';
import 'package:cou_youth_mobile/core/api/api_client.dart';
import 'package:cou_youth_mobile/core/utils/external_links.dart';
import 'package:cou_youth_mobile/screens/chatbot_screen.dart';
import 'package:cou_youth_mobile/services/chatbot_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeChatbot extends ChatbotService {
  _FakeChatbot()
    : super(api: ApiClient(baseUrl: 'https://example.test/api/v1'));

  final reports = <Map<String, String?>>[];

  @override
  Future<String> ask(String message) async => 'An answer about $message';

  @override
  Future<void> report({
    required String question,
    required String answer,
    required String reason,
    String? details,
  }) async {
    reports.add({
      'question': question,
      'answer': answer,
      'reason': reason,
      'details': details,
    });
  }
}

void main() {
  testWidgets('members can report an assistant answer', (tester) async {
    final fake = _FakeChatbot();
    await tester.pumpWidget(MaterialApp(home: ChatbotScreen(service: fake)));

    // The greeting is not an answer to anything, so it has no Report button.
    expect(find.text('Report'), findsNothing);

    await tester.enterText(find.byType(TextField).last, 'events');
    await tester.tap(find.byIcon(Icons.send_rounded).last);
    await tester.pumpAndSettle();

    expect(find.text('An answer about events'), findsOneWidget);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    // A reason is required.
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a reason.'), findsOneWidget);

    await tester.tap(find.text('Wrong or misleading'));
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();

    expect(fake.reports, hasLength(1));
    expect(fake.reports.single['question'], 'events');
    expect(fake.reports.single['answer'], 'An answer about events');
    expect(fake.reports.single['reason'], 'inaccurate');
    expect(find.textContaining('will review this answer'), findsOneWidget);
  });

  test('donations open the website on iOS and stay in the app on Android', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(donateOnWebsite, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(donateOnWebsite, isFalse);
    debugDefaultTargetPlatformOverride = null;

    final donate = appFeatures.singleWhere((f) => f.label == 'Donate');
    expect(donate.onOpen, isNotNull);
  });
}
