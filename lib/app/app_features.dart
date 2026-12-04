import 'package:flutter/material.dart';

import '../core/utils/external_links.dart';
import '../screens/annual_theme_screen.dart';
import '../screens/chatbot_screen.dart';
import '../screens/church_locator_screen.dart';
import '../screens/courses_screen.dart';
import '../screens/life_groups_screen.dart';
import '../screens/media_resources_screen.dart';
import '../screens/opportunities_screen.dart';
import '../screens/prayer_screen.dart';
import '../screens/youth_hubs_screen.dart';

/// A place in the app reachable from the Home shortcuts.
///
/// Home is the one screen that shows these as a grid; the drawer lists them too.
/// Other screens link only to what belongs to them, so the same tiles do not
/// repeat from screen to screen. Events is a bottom tab, so it is not here;
/// Courses is here as well as its tab, so youth can jump straight to learning.
class AppFeature {
  const AppFeature({
    required this.icon,
    required this.label,
    this.builder,
    this.onOpen,
  }) : assert(builder != null || onOpen != null);

  final IconData icon;
  final String label;

  /// The screen to push, for features that are a screen.
  final WidgetBuilder? builder;

  /// Custom opening, for features that depend on the platform (e.g. Donate).
  final Future<void> Function(BuildContext context)? onOpen;

  Future<void> open(BuildContext context) async {
    final custom = onOpen;
    if (custom != null) return custom(context);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: builder!));
  }
}

final List<AppFeature> appFeatures = [
  AppFeature(
    icon: Icons.school_outlined,
    label: 'Courses',
    builder: (_) => const CoursesScreen(),
  ),
  AppFeature(
    icon: Icons.auto_stories_outlined,
    label: 'Annual Theme',
    builder: (_) => const AnnualThemeScreen(),
  ),
  AppFeature(
    icon: Icons.location_on_outlined,
    label: 'Churches',
    builder: (_) => const ChurchLocatorScreen(),
  ),
  AppFeature(
    icon: Icons.groups_2_outlined,
    label: 'Life Groups',
    builder: (_) => const LifeGroupsScreen(),
  ),
  AppFeature(
    icon: Icons.volunteer_activism_outlined,
    label: 'Prayer',
    builder: (_) => const PrayerScreen(),
  ),
  AppFeature(
    icon: Icons.folder_open_outlined,
    label: 'Media',
    builder: (_) => const MediaResourcesScreen(),
  ),
  AppFeature(
    icon: Icons.work_outline,
    label: 'Opportunities',
    builder: (_) => const OpportunitiesScreen(),
  ),
  AppFeature(
    icon: Icons.smart_toy_outlined,
    label: 'Assistant',
    builder: (_) => const ChatbotScreen(),
  ),
  AppFeature(
    icon: Icons.handshake_outlined,
    label: 'Donate',
    onOpen: openDonate,
  ),
  AppFeature(
    icon: Icons.public_outlined,
    label: 'Missions',
    builder: (_) => const YouthHubsScreen(initialType: 'mission'),
  ),
  AppFeature(
    icon: Icons.auto_awesome_outlined,
    label: 'Talent Hub',
    builder: (_) => const YouthHubsScreen(initialType: 'talent'),
  ),
  AppFeature(
    icon: Icons.storefront_outlined,
    label: 'Youth Business',
    builder: (_) => const YouthHubsScreen(initialType: 'youth_business'),
  ),
];
