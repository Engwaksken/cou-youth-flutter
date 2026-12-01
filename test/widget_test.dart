import 'package:cou_youth_mobile/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Home screen renders core youth platform actions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.text('COU Youth'), findsOneWidget);
    expect(find.text('Quick Access'), findsOneWidget);
    expect(find.text('Explore the platform.'), findsOneWidget);
    // The first six shortcuts are visible; the rest sit behind "See More".
    for (final label in [
      'Annual Theme',
      'Events',
      'Church Locator',
      'Life Groups',
      'Prayer',
      'Donate',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Opportunities'), findsNothing);

    final seeMore = find.textContaining('See More');
    await tester.ensureVisible(seeMore);
    await tester.tap(seeMore);
    await tester.pumpAndSettle();

    for (final label in [
      'Media',
      'Opportunities',
      'Missions',
      'Talent Hub',
      'Youth Business',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });
}
