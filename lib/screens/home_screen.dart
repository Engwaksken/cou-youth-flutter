import 'package:flutter/material.dart';

import '../app/app_features.dart';
import '../core/api/api_config.dart';
import '../core/localization/app_strings.dart';
import '../core/theme/app_colors.dart';
import '../services/branding_service.dart';
import '../services/daily_verse_service.dart';
import '../widgets/youth_app_icon.dart';
import '../widgets/youth_list_group.dart';
import '../widgets/youth_screen_scaffold.dart';
import 'accessibility_screen.dart';
import 'notifications_screen.dart';
import 'safety_center_screen.dart';
import '../widgets/verify_account_banner.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onOpenDrawer});

  final VoidCallback? onOpenDrawer;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _firstName;

  /// Null until loaded or when the platform can't be reached (built-in verse shows).
  DailyVerseResult? _verse;

  bool get _signedIn =>
      ApiConfig.client.authToken != null &&
      ApiConfig.client.authToken!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadMemberName();
    _loadVerse();
  }

  Future<void> _loadVerse() async {
    try {
      final result = await DailyVerseService(ApiConfig.client).today();
      if (mounted) setState(() => _verse = result);
    } catch (_) {
      // Offline or an older server: the built-in verse shows.
    }
  }

  Future<void> _loadMemberName() async {
    if (!_signedIn) return;

    try {
      final response = await ApiConfig.client.get('/me');
      final user = response['user'] is Map
          ? Map<String, dynamic>.from(response['user'] as Map)
          : <String, dynamic>{};
      final fullName = '${user['name'] ?? ''}'.trim();

      if (fullName.isEmpty || !mounted) return;

      final first = fullName.split(RegExp(r'\s+')).first;
      setState(() => _firstName = first);
    } catch (_) {
      // Home personalisation is optional.
    }
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    final shortcuts = <Widget>[
      for (final feature in appFeatures)
        YouthAppIcon(
          icon: feature.icon,
          label: feature.label,
          onTap: () => feature.open(context),
        ),
    ];

    return ValueListenableBuilder<BrandingData>(
      valueListenable: BrandingService.current,
      builder: (context, brand, _) => YouthScreenScaffold(
        title: brand.appName,
        subtitle: 'Faith • Community • Opportunity',
        leading: widget.onOpenDrawer == null
            ? null
            : IconButton(
                tooltip: 'Open menu',
                onPressed: widget.onOpenDrawer,
                icon: const Icon(Icons.menu_rounded),
              ),
        actions: [
          IconButton(
            tooltip: 'Accessibility',
            onPressed: () => _open(context, const AccessibilityScreen()),
            icon: const Icon(
              Icons.accessibility_new_outlined,
              color: Colors.white,
            ),
          ),
          IconButton(
            tooltip: strings.text('notifications'),
            onPressed: () => _open(context, const NotificationsScreen()),
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: Colors.white,
            ),
          ),
        ],
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            const VerifyAccountBanner(),
            _WelcomePanel(firstName: _firstName, verse: _verse),
            const SizedBox(height: 20),
            const YouthSectionTitle('Quick access'),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                child: YouthExpandableGrid(children: shortcuts),
              ),
            ),
            const SizedBox(height: 20),
            YouthListGroup(
              children: [
                YouthListRow(
                  icon: Icons.shield_outlined,
                  title: 'Safety Centre',
                  subtitle: 'Report a concern and manage your safety settings.',
                  onTap: () => _open(context, const SafetyCenterScreen()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel({this.firstName, this.verse});

  final String? firstName;
  final DailyVerseResult? verse;

  static const _verses = <({String text, String reference})>[
    (
      text:
          'Let no man despise thy youth; but be thou an example of the believers.',
      reference: '1 Timothy 4:12',
    ),
    (
      text:
          'Trust in the Lord with all thine heart; and lean not unto thine own understanding.',
      reference: 'Proverbs 3:5',
    ),
    (
      text: 'I can do all things through Christ which strengtheneth me.',
      reference: 'Philippians 4:13',
    ),
    (
      text: 'Thy word is a lamp unto my feet, and a light unto my path.',
      reference: 'Psalm 119:105',
    ),
    (
      text: 'Be strong and of a good courage; be not afraid.',
      reference: 'Joshua 1:9',
    ),
    (
      text: 'Rejoice evermore. Pray without ceasing.',
      reference: '1 Thessalonians 5:16–17',
    ),
    (text: 'We walk by faith, not by sight.', reference: '2 Corinthians 5:7'),
  ];

  ({String text, String reference}) get _todayVerse {
    final now = DateTime.now();
    final day = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(now.year, 1, 1)).inDays;
    return _verses[day % _verses.length];
  }

  @override
  Widget build(BuildContext context) {
    // The admins' verse; hidden when they turn it off; built-in when offline.
    final result = this.verse;
    final showVerse = result == null || result.enabled;
    final fallback = _todayVerse;
    final verse = result?.verse != null
        ? (text: result!.verse!.text, reference: result.verse!.reference)
        : fallback;
    final translation = result?.verse?.translation ?? '';
    final name = firstName?.trim();
    final welcome = name == null || name.isEmpty ? 'Welcome' : 'Welcome, $name';

    return Semantics(
      header: true,
      child: Container(
        padding: const EdgeInsets.all(18),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -20,
              top: -26,
              child: Container(
                width: 116,
                height: 116,
                decoration: BoxDecoration(
                  color: AppColors.primaryFaint,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              right: 24,
              bottom: -34,
              child: Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.auto_stories_outlined,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        welcome,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (showVerse) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Daily Bible Verse',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '“${verse.text}”',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppColors.textSecondary,
                                height: 1.5,
                                fontStyle: FontStyle.italic,
                              ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          translation.isEmpty
                              ? verse.reference
                              : '${verse.reference} · $translation',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
