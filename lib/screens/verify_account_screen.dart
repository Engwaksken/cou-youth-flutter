import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/account_service.dart';
import '../services/account_verification_service.dart';

/// Lets a signed-in member verify their account with a six-digit code sent to
/// their email address or by SMS. Pops with `true` once verified, or `false`
/// when they choose to do it later.
class VerifyAccountScreen extends StatefulWidget {
  const VerifyAccountScreen({
    super.key,
    this.service,
    this.initialChannel,
    this.codeAlreadySent = false,
  });

  final AccountVerificationService? service;

  /// "email" or "phone". Defaults to the platform's preferred method.
  final String? initialChannel;

  /// True straight after sign-up, when the platform has already sent a code.
  final bool codeAlreadySent;

  @override
  State<VerifyAccountScreen> createState() => _VerifyAccountScreenState();
}

class _VerifyAccountScreenState extends State<VerifyAccountScreen> {
  late final AccountVerificationService _service =
      widget.service ?? AccountVerificationService();
  final _code = TextEditingController();
  final _phone = TextEditingController();

  late List<String> _channels;
  late String _channel;
  bool _codeSent = false;
  bool _sending = false;
  bool _verifying = false;
  String? _sentTo;
  String? _message;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  VerificationStatus? get _status => AccountService.verification.value;

  @override
  void initState() {
    super.initState();
    final status = _status;
    _channels = (status?.channels ?? const ['email', 'phone'])
        .where((c) => c == 'email' || c == 'phone')
        .toList();
    if (_channels.isEmpty) _channels = const ['email', 'phone'];
    final wanted = widget.initialChannel ?? status?.defaultChannel ?? 'email';
    _channel = _channels.contains(wanted) ? wanted : _channels.first;
    _phone.text = status?.phone ?? '';
    if (widget.codeAlreadySent) {
      _codeSent = true;
      _sentTo = _channel == 'email' ? status?.email : status?.phone;
      _message = _sentTo == null
          ? 'We sent you a 6-digit code. Enter it below.'
          : 'We sent a 6-digit code to $_sentTo. Enter it below.';
    }
  }

  @override
  void dispose() {
    _code.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _switchChannel(String channel) {
    setState(() {
      _channel = channel;
      _codeSent = false;
      _sentTo = null;
      _code.clear();
      _message = null;
      _error = null;
      _fieldErrors = const {};
    });
  }

  Future<void> _send() async {
    final phone = _phone.text.trim();
    if (_channel == 'phone' && phone.replaceAll(RegExp(r'\D'), '').length < 9) {
      setState(() {
        _fieldErrors = {'phone': 'Enter your mobile number, e.g. 0772 123456.'};
        _error = null;
        _message = null;
      });
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
      _message = null;
      _fieldErrors = const {};
    });

    try {
      if (_channel == 'email') {
        await _service.sendEmailCode();
        _sentTo = _status?.email;
      } else {
        _sentTo = await _service.sendPhoneCode(phone);
        _phone.text = _sentTo!;
      }
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _code.clear();
        _message = _sentTo == null
            ? 'Code sent. Enter it below.'
            : 'We sent a 6-digit code to $_sentTo. Enter it below.';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _showServerError(e));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'The code could not be sent. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() {
        _fieldErrors = {'code': 'Enter the 6-digit code.'};
        _error = null;
      });
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
      _fieldErrors = const {};
    });

    try {
      if (_channel == 'email') {
        await _service.verifyEmail(code);
      } else {
        await _service.verifyPhone(_sentTo ?? _phone.text, code);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _showServerError(e));
    } catch (_) {
      if (mounted) setState(() => _error = 'The code could not be checked. Try again.');
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  /// Puts a field's error under that field, and anything else in the message box.
  void _showServerError(ApiException e) {
    _message = null;
    final errors = e.data?['errors'];
    if (errors is Map) {
      final fields = <String, String>{};
      for (final key in ['code', 'phone']) {
        final value = errors[key];
        if (value is List && value.isNotEmpty) fields[key] = '${value.first}';
      }
      if (fields.isNotEmpty) {
        _fieldErrors = fields;
        _error = null;
        return;
      }
    }
    _error = e.message;
  }

  @override
  Widget build(BuildContext context) {
    final busy = _sending || _verifying;
    final email = _status?.email;

    return Scaffold(
      appBar: AppBar(title: const Text('Verify your account')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(Icons.mark_email_read_outlined, size: 40, color: AppColors.primary),
                      const SizedBox(height: 10),
                      Text(
                        'Confirm your email or phone',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Verify your account to join events and groups, give, and send prayer requests.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary, height: 1.4),
                      ),
                      const SizedBox(height: 18),
                      if (_channels.length > 1) ...[
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'email', icon: Icon(Icons.email_outlined), label: Text('Email')),
                            ButtonSegment(value: 'phone', icon: Icon(Icons.sms_outlined), label: Text('Phone (SMS)')),
                          ],
                          selected: {_channel},
                          onSelectionChanged: busy ? null : (s) => _switchChannel(s.first),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_error != null) ...[
                        _MessageBox(text: _error!, error: true),
                        const SizedBox(height: 12),
                      ] else if (_message != null) ...[
                        _MessageBox(text: _message!),
                        const SizedBox(height: 12),
                      ],
                      if (_channel == 'email')
                        Text(
                          email == null
                              ? 'We will email you a 6-digit code.'
                              : 'We will email a 6-digit code to $email.',
                          style: const TextStyle(color: AppColors.textSecondary),
                        )
                      else
                        TextField(
                          controller: _phone,
                          enabled: !busy,
                          keyboardType: TextInputType.phone,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          onChanged: (_) {
                            if (_fieldErrors.containsKey('phone')) {
                              setState(() => _fieldErrors = const {});
                            }
                          },
                          decoration: InputDecoration(
                            labelText: 'Mobile number',
                            hintText: 'e.g. 0772 123456',
                            prefixIcon: const Icon(Icons.phone_iphone_outlined),
                            errorText: _fieldErrors['phone'],
                          ),
                        ),
                      if (_codeSent) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _code,
                          enabled: !busy,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          autofillHints: const [AutofillHints.oneTimeCode],
                          onChanged: (_) {
                            if (_fieldErrors.containsKey('code')) {
                              setState(() => _fieldErrors = const {});
                            }
                          },
                          onSubmitted: (_) => _verify(),
                          decoration: InputDecoration(
                            labelText: '6-digit code',
                            prefixIcon: const Icon(Icons.pin_outlined),
                            counterText: '',
                            errorText: _fieldErrors['code'],
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: busy ? null : _verify,
                            icon: _verifying
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.verified_outlined),
                            label: Text(_verifying ? 'Checking…' : 'Verify'),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: busy ? null : _send,
                          child: Text(_sending ? 'Sending…' : "Didn't get it? Send a new code"),
                        ),
                      ] else ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: busy ? null : _send,
                            icon: _sending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.send_outlined),
                            label: Text(_sending ? 'Sending…' : 'Send code'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: busy ? null : () => Navigator.of(context).pop(false),
                        child: const Text("I'll do this later"),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.text, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? AppColors.error : AppColors.success;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          border: Border.all(color: color.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: TextStyle(color: color, height: 1.35))),
          ],
        ),
      ),
    );
  }
}
