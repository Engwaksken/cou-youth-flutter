import 'package:cou_youth_mobile/app/app_features.dart';
import 'package:cou_youth_mobile/screens/home_screen.dart';
import 'package:cou_youth_mobile/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Home shows two rows of shortcuts and the rest behind Show all', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    // The app's own name, not the website's short name.
    expect(find.text('COU Youth App'), findsOneWidget);
    expect(find.text('Quick access'), findsOneWidget);
    expect(find.text('Safety Centre'), findsOneWidget);

    // 800px test screen: 4 columns, so the first 8 shortcuts are visible.
    final visible = appFeatures.take(8).map((f) => f.label);
    final hidden = appFeatures.skip(8).map((f) => f.label);
    for (final label in visible) {
      expect(find.text(label), findsOneWidget);
    }
    for (final label in hidden) {
      expect(find.text(label), findsNothing);
    }

    final showAll = find.textContaining('Show all');
    await tester.ensureVisible(showAll);
    await tester.tap(showAll);
    await tester.pumpAndSettle();

    for (final label in hidden) {
      expect(find.text(label), findsOneWidget);
    }
  });

  test('Home shortcuts start with Courses and do not repeat Events', () {
    final labels = appFeatures.map((f) => f.label).toList();
    expect(labels.toSet().length, labels.length);
    expect(labels.first, 'Courses');
    expect(labels, isNot(contains('Events')));
  });

  testWidgets('Profile lists account settings, not app shortcuts', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: ProfileScreen(onExitSession: () async {})),
    );
    await tester.pump();

    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Privacy Policy'), 200);
    expect(find.text('Privacy Policy'), findsOneWidget);
    // These live on Home; Profile no longer repeats them.
    expect(find.text('Youth Assistant'), findsNothing);
    expect(find.text('Opportunities'), findsNothing);
    // Signed out: no delete option.
    expect(find.text('Delete account'), findsNothing);
  });
}
