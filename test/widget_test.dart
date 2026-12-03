import 'package:cou_youth_mobile/app/app_features.dart';
import 'package:cou_youth_mobile/screens/home_screen.dart';
import 'package:cou_youth_mobile/screens/profile_screen.dart';
import 'package:cou_youth_mobile/services/branding_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Home shows two rows of shortcuts and the rest behind Show all', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    // Title follows the short name from Admin > Settings (built-in until loaded).
    expect(find.text(BrandingData.fallback.shortName), findsOneWidget);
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

  test('Home shortcuts do not repeat the bottom tabs', () {
    final labels = appFeatures.map((f) => f.label).toList();
    expect(labels.toSet().length, labels.length);
    expect(labels, isNot(contains('Events')));
    expect(labels, isNot(contains('Courses')));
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
