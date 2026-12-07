import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/localization/app_strings.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/external_links.dart';
import '../services/auth_service.dart';
import '../widgets/brand_header.dart';
import '../widgets/date_of_birth_dropdowns.dart';
import '../services/account_service.dart';
import 'verify_account_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.authService,
    required this.onRegistered,
  });

  final AuthService authService;
  final VoidCallback onRegistered;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _school = TextEditingController();
  final _guardianName = TextEditingController();
  final _guardianRelationship = TextEditingController();
  final _guardianPhone = TextEditingController();
  final _guardianEmail = TextEditingController();

  DateTime? _dateOfBirth;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _guardianConfirmed = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _email,
      _password,
      _school,
      _guardianName,
      _guardianRelationship,
      _guardianPhone,
      _guardianEmail,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  int? get _age {
    final dob = _dateOfBirth;
    if (dob == null) return null;
    final now = DateTime.now();
    var years = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      years--;
    }
    return years;
  }

  bool get _showGuardianFields {
    final age = _age;
    return age != null && age >= 13 && age <= 17;
  }

  bool _strongPassword(String value) {
    return value.length >= 8 &&
        RegExp(r'[A-Z]').hasMatch(value) &&
        RegExp(r'[a-z]').hasMatch(value) &&
        RegExp(r'[0-9]').hasMatch(value);
  }

  String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  Future<void> _submit() async {
    final strings = AppStrings.of(context);

    if (!_formKey.currentState!.validate()) return;
    if (_dateOfBirth == null) {
      setState(() => _error = strings.text('select_birth_error'));
      return;
    }

    final age = _age;
    if (age == null || age < 13 || age > 35) {
      setState(() => _error = strings.text('age_range'));
      return;
    }

    if (_showGuardianFields && !_guardianConfirmed) {
      setState(() => _error = strings.text('guardian_confirmation_required'));
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final response = await widget.authService.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        dateOfBirth: _formatDate(_dateOfBirth!),
        schoolInstitution: _school.text,
        guardianName: _showGuardianFields ? _guardianName.text : null,
        guardianRelationship:
            _showGuardianFields ? _guardianRelationship.text : null,
        guardianPhone: _showGuardianFields ? _guardianPhone.text : null,
        guardianEmail: _showGuardianFields ? _guardianEmail.text : null,
        guardianConfirmed: _showGuardianFields && _guardianConfirmed,
      );

      await _offerVerification(response);
      if (mounted) widget.onRegistered();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = strings.text('registration_failed'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The platform emails a code at sign-up: open the screen to enter it.
  Future<void> _offerVerification(Map<String, dynamic> response) async {
    final data = response['data'] is Map ? response['data'] as Map : const {};
    final verification =
        data['verification'] is Map ? data['verification'] as Map : const {};
    if (verification['verification_required'] != true || !mounted) return;

    final channel = verification['code_channel'] == 'phone' ? 'phone' : 'email';
    AccountService.verification.value = VerificationStatus(
      verified: false,
      defaultChannel: channel,
      email: _email.text.trim(),
    );
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VerifyAccountScreen(
          initialChannel: channel,
          codeAlreadySent: verification['email_code_sent'] == true ||
              verification['phone_code_sent'] == true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                  const Expanded(
                    child: Text(
                      'Create Youth Account',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoft,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Form(
                      key: _formKey,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(18, 22, 18, 32),
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const BrandHeader(compact: true),
                          ),
                          const SizedBox(height: 18),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    strings.text('join_youth_community'),
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    strings.text('registration_intro'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Youth accounts are available for ages 12–35. Guardian consent details are required for ages 12–17.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  if (_error != null) ...[
                                    Semantics(
                                      liveRegion: true,
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .errorContainer,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(_error!),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  TextFormField(
                                    controller: _name,
                                    autofillHints: const [AutofillHints.name],
                                    decoration: InputDecoration(
                                      labelText: strings.text('full_name'),
                                      prefixIcon: const Icon(Icons.person_outline),
                                    ),
                                    validator: (value) =>
                                        (value ?? '').trim().isEmpty
                                            ? strings.text('enter_full_name')
                                            : null,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _email,
                                    keyboardType: TextInputType.emailAddress,
                                    autofillHints: const [AutofillHints.email],
                                    decoration: InputDecoration(
                                      labelText: strings.text('email_address'),
                                      prefixIcon: const Icon(Icons.email_outlined),
                                    ),
                                    validator: (value) {
                                      final text = (value ?? '').trim();
                                      if (text.isEmpty) {
                                        return strings.text('enter_email');
                                      }
                                      if (!text.contains('@') ||
                                          !text.contains('.')) {
                                        return strings.text('valid_email');
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _password,
                                    obscureText: _obscurePassword,
                                    autofillHints: const [AutofillHints.newPassword],
                                    decoration: InputDecoration(
                                      labelText: strings.text('password'),
                                      helperText:
                                          '8+ characters, uppercase, lowercase and a number',
                                      prefixIcon: const Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                        tooltip: _obscurePassword
                                            ? strings.text('show_password')
                                            : strings.text('hide_password'),
                                        onPressed: () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        ),
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                      ),
                                    ),
                                    validator: (value) =>
                                        _strongPassword(value ?? '')
                                            ? null
                                            : 'Use at least 8 characters with uppercase, lowercase and a number.',
                                  ),
                                  const SizedBox(height: 12),
                                  DateOfBirthDropdowns(
                                    label: strings.text('date_of_birth'),
                                    enabled: !_busy,
                                    onChanged: (value) => setState(() {
                                      _dateOfBirth = value;
                                      _guardianConfirmed = false;
                                    }),
                                  ),
                                  if (_age != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Age: $_age',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _school,
                                    decoration: InputDecoration(
                                      labelText: strings.text('school_optional'),
                                      prefixIcon: const Icon(Icons.school_outlined),
                                    ),
                                  ),
                                  if (_showGuardianFields) ...[
                                    const SizedBox(height: 20),
                                    Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryLight,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        strings.text('guardian_consent'),
                                        style: TextStyle(
                                          color: AppColors.primaryDark,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _guardianName,
                                      decoration: InputDecoration(
                                        labelText: strings.text('guardian_name'),
                                        prefixIcon: const Icon(
                                          Icons.supervisor_account_outlined,
                                        ),
                                      ),
                                      validator: (value) => _showGuardianFields &&
                                              (value ?? '').trim().isEmpty
                                          ? strings.text('enter_guardian_name')
                                          : null,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _guardianRelationship,
                                      decoration: InputDecoration(
                                        labelText:
                                            strings.text('guardian_relationship'),
                                        prefixIcon: const Icon(
                                          Icons.family_restroom_outlined,
                                        ),
                                      ),
                                      validator: (value) => _showGuardianFields &&
                                              (value ?? '').trim().isEmpty
                                          ? strings.text('enter_relationship')
                                          : null,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _guardianPhone,
                                      keyboardType: TextInputType.phone,
                                      decoration: InputDecoration(
                                        labelText: strings.text('guardian_phone'),
                                        prefixIcon: const Icon(Icons.phone_outlined),
                                      ),
                                      validator: (value) => _showGuardianFields &&
                                              (value ?? '').trim().isEmpty
                                          ? strings.text('enter_guardian_phone')
                                          : null,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _guardianEmail,
                                      keyboardType: TextInputType.emailAddress,
                                      decoration: InputDecoration(
                                        labelText:
                                            strings.text('guardian_email_optional'),
                                        prefixIcon: const Icon(Icons.email_outlined),
                                      ),
                                      validator: (value) {
                                        final email = (value ?? '').trim();
                                        if (email.isNotEmpty &&
                                            (!email.contains('@') ||
                                                !email.contains('.'))) {
                                          return 'Enter a valid guardian email address.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 6),
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: _guardianConfirmed,
                                      activeColor: AppColors.primary,
                                      onChanged: _busy
                                          ? null
                                          : (value) => setState(
                                                () => _guardianConfirmed =
                                                    value ?? false,
                                              ),
                                      title: Text(
                                        strings.text('guardian_confirmation'),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 22),
                                  SizedBox(
                                    height: 50,
                                    child: FilledButton.icon(
                                      onPressed: _busy ? null : _submit,
                                      icon: _busy
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Icon(Icons.person_add_alt_1),
                                      label: Text(
                                        _busy
                                            ? strings.text('creating_account')
                                            : strings.text('create_account'),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      const Text(
                                        'By creating an account you agree to our',
                                        style: TextStyle(color: AppColors.textSecondary),
                                      ),
                                      TextButton(
                                        onPressed: () => openPrivacyPolicy(context),
                                        child: const Text('Privacy Policy'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
