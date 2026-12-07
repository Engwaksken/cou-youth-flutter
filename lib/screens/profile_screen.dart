import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/api/api_config.dart';
import '../core/localization/app_locale_controller.dart';
import '../core/localization/app_strings.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/external_links.dart';
import '../services/account_service.dart';
import '../services/branding_service.dart';
import '../widgets/youth_list_group.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';
import 'accessibility_screen.dart';
import 'biometric_settings_screen.dart';
import 'certificates_screen.dart';
import 'leader_tools_screen.dart';
import 'my_progress_screen.dart';
import 'edit_profile_screen.dart';
import 'guardian_consent_screen.dart';
import 'notification_preferences_screen.dart';
import '../widgets/verify_account_banner.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.onExitSession,
    this.onOpenDrawer,
  });

  final Future<void> Function() onExitSession;
  final VoidCallback? onOpenDrawer;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<Map<String, dynamic>>? _profileFuture;
  bool _exiting = false;

  bool get _signedIn =>
      ApiConfig.client.authToken != null &&
      ApiConfig.client.authToken!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _profileFuture = _signedIn ? _loadMe() : null;
  }

  Future<Map<String, dynamic>> _loadMe() async {
    final response = await ApiConfig.client.get('/me');
    AccountService.updateFrom(response);
    return response;
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _openSignedInOnly(Widget screen) {
    if (!_signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to use this feature.')),
      );
      return;
    }
    _open(screen);
  }

  Future<void> _openEditProfile() async {
    if (!_signedIn) {
      _openSignedInOnly(const EditProfileScreen());
      return;
    }

    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const EditProfileScreen()),
    );
    if (changed == true && mounted) {
      await _refresh();
    }
  }

  Future<void> _refresh() async {
    if (!_signedIn) return;
    setState(() => _profileFuture = _loadMe());
    await _profileFuture;
  }

  Future<void> _exitSession() async {
    if (_exiting) return;
    setState(() => _exiting = true);
    try {
      await widget.onExitSession();
    } finally {
      if (mounted) setState(() => _exiting = false);
    }
  }

  Future<void> _chooseLanguage() async {
    final strings = AppStrings.of(context);
    final current = AppLocaleController.instance.value.languageCode;
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: RadioGroup<String>(
          groupValue: current,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(strings.text('language')),
              ),
              RadioListTile<String>(
                value: 'en',
                title: Text(strings.text('english')),
              ),
              RadioListTile<String>(
                value: 'lg',
                title: Text(strings.text('luganda')),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );

    if (selected == null || !mounted) return;
    AppLocaleController.instance.setLocale(Locale(selected));
    if (!mounted) return;
    final updatedStrings = AppStrings.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(updatedStrings.text('language_updated'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    Future<void> openGuardian() async {
      if (!_signedIn) {
        _openSignedInOnly(const GuardianConsentScreen());
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const GuardianConsentScreen()),
      );
      if (mounted) await _refresh();
    }

    return ValueListenableBuilder<AccountInfo?>(
      valueListenable: AccountService.current,
      builder: (context, account, _) => _buildScaffold(context, strings, account, openGuardian),
    );
  }

  Widget _buildScaffold(
    BuildContext context,
    AppStrings strings,
    AccountInfo? account,
    Future<void> Function() openGuardian,
  ) {
    return YouthScreenScaffold(
      title: strings.text('profile'),
      subtitle: 'Manage your account, preferences and participation.',
      leading: widget.onOpenDrawer == null
          ? null
          : IconButton(
              tooltip: 'Open menu',
              onPressed: widget.onOpenDrawer,
              icon: const Icon(Icons.menu_rounded),
            ),
      child: RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            _buildProfileCard(context),
            const SizedBox(height: 20),
            const VerifyAccountBanner(),
            const YouthSectionTitle('Account'),
            YouthListGroup(
              children: [
                YouthListRow(
                  icon: Icons.edit_outlined,
                  title: 'Edit profile',
                  subtitle: 'Name, photo, parish and contact details',
                  onTap: _openEditProfile,
                ),
                YouthListRow(
                  icon: Icons.insights_outlined,
                  title: 'My progress',
                  subtitle: 'Profile, courses, certificates and involvement',
                  onTap: () => _openSignedInOnly(const MyProgressScreen()),
                ),
                YouthListRow(
                  icon: Icons.workspace_premium_outlined,
                  title: strings.text('certificates'),
                  subtitle: 'Certificates from courses and events',
                  onTap: () => _openSignedInOnly(const CertificatesScreen()),
                ),
                // Staff accounts without a youth profile have no guardian to add.
                if (account?.hasYouthProfile ?? true)
                  YouthListRow(
                    icon: Icons.family_restroom_outlined,
                    title: 'Guardian consent',
                    subtitle: 'For members under 18',
                    onTap: openGuardian,
                  ),
              ],
            ),
            if (_signedIn && (account?.hasLeaderTools ?? false)) ...[
              const SizedBox(height: 20),
              const YouthSectionTitle('Leader tools'),
              YouthListGroup(
                children: [
                  if (account!.canViewYouthProgress)
                    YouthListRow(
                      icon: Icons.groups_2_outlined,
                      title: 'Youth progress',
                      subtitle: 'Follow the young people in your churches',
                      onTap: () => _open(const LeaderToolsScreen()),
                    ),
                  if (account.adminUrl != null)
                    YouthListRow(
                      icon: Icons.admin_panel_settings_outlined,
                      title: 'Open full admin',
                      subtitle: 'Content, events, courses, approvals and settings',
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textMuted),
                      onTap: () => openExternalUrl(context, account.adminUrl!),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            const YouthSectionTitle('Preferences'),
            YouthListGroup(
              children: [
                YouthListRow(
                  icon: Icons.notifications_outlined,
                  title: strings.text('notification_preferences'),
                  onTap: () => _openSignedInOnly(const NotificationPreferencesScreen()),
                ),
                YouthListRow(
                  icon: Icons.fingerprint_rounded,
                  title: 'Fingerprint login',
                  onTap: () => _openSignedInOnly(const BiometricSettingsScreen()),
                ),
                YouthListRow(
                  icon: Icons.language_outlined,
                  title: strings.text('language'),
                  onTap: _chooseLanguage,
                ),
                YouthListRow(
                  icon: Icons.accessibility_new_outlined,
                  title: strings.text('accessibility'),
                  onTap: () => _open(const AccessibilityScreen()),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const YouthSectionTitle('Privacy'),
            YouthListGroup(
              children: [
                YouthListRow(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privacy Policy',
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textMuted),
                  onTap: () => openPrivacyPolicy(context),
                ),
                if (_signedIn)
                  YouthListRow(
                    icon: Icons.delete_forever_outlined,
                    title: 'Delete account',
                    destructive: true,
                    onTap: _exiting ? null : _confirmDeleteAccount,
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _exiting ? null : _exitSession,
                icon: _exiting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(_signedIn ? Icons.logout_rounded : Icons.login_rounded),
                label: Text(
                  _exiting
                      ? 'Please wait...'
                      : _signedIn
                          ? strings.text('sign_out')
                          : strings.text('sign_in_create'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (deleted != true || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your account has been deleted.')),
    );
    await _exitSession();
  }

  Widget _buildProfileCard(BuildContext context) {
    if (!_signedIn) {
      return Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primaryLight,
                foregroundColor: AppColors.primary,
                child: Icon(Icons.person_outline, size: 30),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Guest',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Sign in to view and update your profile.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FutureBuilder<Map<String, dynamic>>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: SizedBox(
              height: 150,
              child: YouthLoading(label: 'Loading profile…'),
            ),
          );
        }

        if (snapshot.hasError) {
          final message = snapshot.error is ApiException
              ? (snapshot.error as ApiException).message
              : 'Your profile could not be loaded.';
          return Card(
            child: SizedBox(
              height: 220,
              child: YouthErrorState(message: message, onRetry: _refresh),
            ),
          );
        }

        final response = snapshot.data ?? const <String, dynamic>{};
        final user = response['user'] is Map
            ? Map<String, dynamic>.from(response['user'] as Map)
            : <String, dynamic>{};
        final youthProfile = response['youth_profile'] is Map
            ? Map<String, dynamic>.from(response['youth_profile'] as Map)
            : <String, dynamic>{};

        final profilePhoto = BrandingService.resolveUrl(
          '${youthProfile['profile_photo'] ?? ''}',
        );

        return FutureBuilder<BrandingData>(
          future: BrandingService.load(),
          builder: (context, brandSnapshot) {
            final fallbackLogo = brandSnapshot.data?.logoUrl;
            final avatarUrl = profilePhoto ?? fallbackLogo;

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AppColors.primaryLight,
                      backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
                      child: avatarUrl == null
                          ? Text(
                              _initials('${user['name'] ?? 'Youth Member'}'),
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${user['name'] ?? 'Youth Member'}',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit profile',
                                onPressed: _openEditProfile,
                                icon: const Icon(Icons.edit_outlined),
                              ),
                            ],
                          ),
                          if (user['email'] != null)
                            Text(
                              '${user['email']}',
                              style: const TextStyle(color: AppColors.textSecondary),
                            ),
                          if ('${youthProfile['school_institution'] ?? ''}'.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              '${youthProfile['school_institution']}',
                              style: const TextStyle(color: AppColors.textSecondary),
                            ),
                          ],
                          if (youthProfile['age_category'] != null) ...[
                            const SizedBox(height: 8),
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                '${youthProfile['age_category']}'.replaceAll('_', ' '),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .toList();
    if (parts.isEmpty) return 'Y';
    return parts.map((part) => part[0].toUpperCase()).join();
  }
}

/// Asks for the password and deletes the account. Pops `true` on success.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your password to continue.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiConfig.client.delete('/me', {'password': _password.text});
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Your account could not be deleted. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: Colors.red.shade700),
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This permanently deletes your profile, photo, registrations, '
              'course progress and certificates. It cannot be undone.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: _obscure,
              enabled: !_busy,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _delete(),
              decoration: InputDecoration(
                labelText: 'Confirm your password',
                errorText: _error,
                errorMaxLines: 3,
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _delete,
          style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Delete account'),
        ),
      ],
    );
  }
}
