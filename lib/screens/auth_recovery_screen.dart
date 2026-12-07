import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/auth_recovery_service.dart';
import '../widgets/brand_header.dart';

class AuthRecoveryScreen extends StatefulWidget {
  const AuthRecoveryScreen({super.key, required this.onSignedIn, this.service});

  final VoidCallback onSignedIn;

  /// Stands in for the real service in tests.
  final AuthRecoveryService? service;

  @override
  State<AuthRecoveryScreen> createState() => _AuthRecoveryScreenState();
}

class _AuthRecoveryScreenState extends State<AuthRecoveryScreen> {
  late final AuthRecoveryService _service = widget.service ?? AuthRecoveryService();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _passwordConfirmation = TextEditingController();

  bool _otpMode = false;
  bool _codeSent = false;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;
  String? _message;
  String? _error;
  // Problems with one field, shown under that field.
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _passwordConfirmation.dispose();
    super.dispose();
  }

  bool _validEmail(String value) {
    final email = value.trim();
    return email.contains('@') && email.contains('.');
  }

  bool _strongPassword(String value) {
    return value.length >= 8 &&
        RegExp(r'[A-Z]').hasMatch(value) &&
        RegExp(r'[a-z]').hasMatch(value) &&
        RegExp(r'[0-9]').hasMatch(value);
  }

  Future<void> _requestCode() async {
    if (!_validEmail(_email.text)) {
      setState(() {
        _fieldErrors = {'email': 'Enter a valid email address.'};
        _error = null;
        _message = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _message = null;
      _fieldErrors = const {};
    });

    try {
      if (_otpMode) {
        await _service.requestOtp(_email.text);
      } else {
        await _service.requestPasswordReset(_email.text);
      }

      if (mounted) {
        setState(() {
          _codeSent = true;
          _message = _otpMode
              ? 'A sign-in code has been sent to ${_email.text.trim()}.'
              : 'A password reset code has been sent to ${_email.text.trim()}.';
        });
      }
    } on ApiException catch (e) {
      // No account with this email: say so under the field, and send nothing.
      final emailError = _firstError(e.data, 'email');
      if (mounted) {
        setState(() {
          if (emailError != null) {
            _fieldErrors = {'email': emailError};
          } else {
            _error = e.message;
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'The request could not be completed. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    final problems = <String, String>{
      if (!RegExp(r'^\d{6}$').hasMatch(code))
        'code': 'Enter the six-digit verification code.',
      if (!_otpMode && !_strongPassword(_password.text))
        'password':
            'Use at least 8 characters with uppercase, lowercase and a number.',
      if (!_otpMode &&
          _passwordConfirmation.text.isNotEmpty &&
          _password.text != _passwordConfirmation.text)
        'password_confirmation': 'The passwords do not match.',
      if (!_otpMode && _passwordConfirmation.text.isEmpty)
        'password_confirmation': 'Type the new password again.',
    };
    if (problems.isNotEmpty) {
      setState(() {
        _fieldErrors = problems;
        _error = null;
        _message = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _message = null;
      _fieldErrors = const {};
    });

    try {
      if (_otpMode) {
        await _service.verifyOtp(_email.text, code);
        if (mounted) widget.onSignedIn();
      } else {
        await _service.resetPassword(_email.text, code, _password.text);
        if (mounted) {
          setState(() {
            _message =
                'Password updated. Return to login and use your new password.';
            _codeSent = false;
            _code.clear();
            _password.clear();
            _passwordConfirmation.clear();
          });
        }
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Verification failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The first validation message the server gave for [field], if any.
  static String? _firstError(Map<String, dynamic>? data, String field) {
    final errors = data?['errors'];
    if (errors is! Map) return null;
    final messages = errors[field];
    if (messages is List && messages.isNotEmpty) return '${messages.first}';
    if (messages is String && messages.isNotEmpty) return messages;
    return null;
  }

  void _clearFieldError(String field) {
    if (!_fieldErrors.containsKey(field)) return;
    setState(() => _fieldErrors = {..._fieldErrors}..remove(field));
  }

  void _switchMode(bool otpMode) {
    setState(() {
      _otpMode = otpMode;
      _codeSent = false;
      _code.clear();
      _password.clear();
      _passwordConfirmation.clear();
      _error = null;
      _message = null;
      _fieldErrors = const {};
    });
  }

  @override
  Widget build(BuildContext context) {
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
                  Expanded(
                    child: Text(
                      _otpMode ? 'Sign in with code' : 'Forgot password',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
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
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 30),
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
                                SegmentedButton<bool>(
                                  segments: const [
                                    ButtonSegment<bool>(
                                      value: false,
                                      icon: Icon(Icons.lock_reset_outlined),
                                      label: Text('Reset password'),
                                    ),
                                    ButtonSegment<bool>(
                                      value: true,
                                      icon: Icon(Icons.password_outlined),
                                      label: Text('OTP sign in'),
                                    ),
                                  ],
                                  selected: {_otpMode},
                                  onSelectionChanged: _busy
                                      ? null
                                      : (selection) =>
                                          _switchMode(selection.first),
                                ),
                                const SizedBox(height: 22),
                                Text(
                                  _otpMode
                                      ? 'Sign in with a one-time code'
                                      : 'Reset your password',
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
                                  _otpMode
                                      ? 'Request a secure one-time sign-in code sent to your registered email address.'
                                      : 'Enter your registered email. We will send a six-digit code so you can choose a new password.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                if (_error != null) ...[
                                  _StatusBox(text: _error!, error: true),
                                  const SizedBox(height: 12),
                                ],
                                if (_message != null) ...[
                                  _StatusBox(text: _message!),
                                  const SizedBox(height: 12),
                                ],
                                TextField(
                                  controller: _email,
                                  enabled: !_codeSent,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.email],
                                  onChanged: (_) => _clearFieldError('email'),
                                  decoration: InputDecoration(
                                    labelText: 'Email address',
                                    prefixIcon: const Icon(Icons.email_outlined),
                                    errorText: _fieldErrors['email'],
                                  ),
                                ),
                                if (_codeSent) ...[
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _code,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    autofillHints: const [AutofillHints.oneTimeCode],
                                    onChanged: (_) => _clearFieldError('code'),
                                    decoration: InputDecoration(
                                      labelText: 'Six-digit verification code',
                                      prefixIcon: const Icon(Icons.pin_outlined),
                                      counterText: '',
                                      errorText: _fieldErrors['code'],
                                    ),
                                  ),
                                  if (!_otpMode) ...[
                                    const SizedBox(height: 12),
                                    TextField(
                                      controller: _password,
                                      obscureText: _obscurePassword,
                                      autofillHints: const [AutofillHints.newPassword],
                                      onChanged: (_) =>
                                          _clearFieldError('password'),
                                      decoration: InputDecoration(
                                        labelText: 'New password',
                                        errorText: _fieldErrors['password'],
                                        errorMaxLines: 2,
                                        helperText:
                                            '8+ characters, uppercase, lowercase and a number',
                                        prefixIcon: const Icon(Icons.lock_outline),
                                        suffixIcon: IconButton(
                                          tooltip: _obscurePassword
                                              ? 'Show password'
                                              : 'Hide password',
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
                                    ),
                                    const SizedBox(height: 12),
                                    TextField(
                                      controller: _passwordConfirmation,
                                      obscureText: _obscureConfirmation,
                                      autofillHints: const [AutofillHints.newPassword],
                                      onChanged: (_) => _clearFieldError(
                                        'password_confirmation',
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'Confirm new password',
                                        errorText: _fieldErrors[
                                            'password_confirmation'],
                                        prefixIcon: const Icon(Icons.lock_outline),
                                        suffixIcon: IconButton(
                                          tooltip: _obscureConfirmation
                                              ? 'Show password'
                                              : 'Hide password',
                                          onPressed: () => setState(
                                            () => _obscureConfirmation =
                                                !_obscureConfirmation,
                                          ),
                                          icon: Icon(
                                            _obscureConfirmation
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                                const SizedBox(height: 20),
                                SizedBox(
                                  height: 50,
                                  child: FilledButton.icon(
                                    onPressed: _busy
                                        ? null
                                        : (_codeSent ? _verify : _requestCode),
                                    icon: _busy
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Icon(
                                            _codeSent
                                                ? Icons.verified_outlined
                                                : Icons.send_outlined,
                                          ),
                                    label: Text(
                                      _busy
                                          ? 'Please wait...'
                                          : _codeSent
                                              ? (_otpMode
                                                  ? 'Verify and sign in'
                                                  : 'Update password')
                                              : 'Send code',
                                    ),
                                  ),
                                ),
                                if (_codeSent)
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () {
                                            setState(() {
                                              _codeSent = false;
                                              _code.clear();
                                              _password.clear();
                                              _passwordConfirmation.clear();
                                            });
                                          },
                                    child: const Text(
                                      'Use a different email address',
                                    ),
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
          ],
        ),
      ),
    );
  }
}

class _StatusBox extends StatelessWidget {
  const _StatusBox({required this.text, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: error ? scheme.errorContainer : AppColors.primaryLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: error ? scheme.error : AppColors.primary,
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: error ? scheme.onErrorContainer : AppColors.primaryDark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
