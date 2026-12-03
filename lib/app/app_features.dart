import 'package:flutter/material.dart';

import '../screens/annual_theme_screen.dart';
import '../screens/chatbot_screen.dart';
import '../screens/church_locator_screen.dart';
import '../screens/donation_checkout_screen.dart';
import '../screens/life_groups_screen.dart';
import '../screens/media_resources_screen.dart';
import '../screens/opportunities_screen.dart';
import '../screens/prayer_screen.dart';
import '../screens/youth_hubs_screen.dart';

/// A place in the app reachable from the Home shortcuts.
///
/// Home is the one screen that shows these as a grid; the drawer lists them too.
/// Other screens link only to what belongs to them, so the same tiles do not
/// repeat from screen to screen. Courses and Events are bottom tabs, so they are
/// not here.
class AppFeature {
  const AppFeature({
    required this.icon,
    required this.label,
    required this.builder,
  });

  final IconData icon;
  final String label;
  final WidgetBuilder builder;
}

final List<AppFeature> appFeatures = [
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
    builder: (_) => const DonationCheckoutScreen(),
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
