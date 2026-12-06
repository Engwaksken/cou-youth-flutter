import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// The popup shown after a payment starts: it waits while the member approves
/// the Mobile Money prompt with their PIN (or finishes a card / bank payment),
/// then shows whether the payment went through, with the receipt details.
///
/// [check] returns the donation as the API sends it; its `summary` holds the
/// title and message to show. Older servers without `summary` still work.
class PaymentStatusDialog extends StatefulWidget {
  const PaymentStatusDialog({
    super.key,
    required this.donationId,
    required this.check,
    this.initial,
    this.isContribution = false,
    this.checkout = false,
    this.interval = const Duration(seconds: 4),
    this.timeout = const Duration(minutes: 3),
  });

  final int donationId;
  final Future<Map<String, dynamic>> Function(int donationId) check;

  /// The donation as returned when the payment started.
  final Map<String, dynamic>? initial;
  final bool isContribution;

  /// True when the payment is finished on the provider's page (card / bank).
  final bool checkout;
  final Duration interval;
  final Duration timeout;

  /// Shows the popup; resolves to the last donation seen, and whether the
  /// member asked to try again.
  static Future<PaymentStatusResult?> show(
    BuildContext context, {
    required int donationId,
    required Future<Map<String, dynamic>> Function(int donationId) check,
    Map<String, dynamic>? initial,
    bool isContribution = false,
    bool checkout = false,
  }) {
    return showDialog<PaymentStatusResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PaymentStatusDialog(
        donationId: donationId,
        check: check,
        initial: initial,
        isContribution: isContribution,
        checkout: checkout,
      ),
    );
  }

  @override
  State<PaymentStatusDialog> createState() => _PaymentStatusDialogState();
}

class PaymentStatusResult {
  const PaymentStatusResult({required this.donation, this.retry = false});

  final Map<String, dynamic> donation;
  final bool retry;

  String get status => '${donation['status'] ?? 'pending'}'.toLowerCase();
}

enum _State { pending, awaiting, success, failed, slow }

class _PaymentStatusDialogState extends State<PaymentStatusDialog> {
  late Map<String, dynamic> _donation = Map<String, dynamic>.from(
    widget.initial ?? const {},
  );
  Timer? _timer;
  Duration _waited = Duration.zero;
  int _errors = 0;
  bool _slow = false;

  static const _paid = {'successful', 'paid', 'completed', 'test_successful'};
  static const _failed = {'failed', 'cancelled', 'canceled'};

  @override
  void initState() {
    super.initState();
    if (_state == _State.pending) _poll();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _status => '${_donation['status'] ?? 'pending'}'.toLowerCase();

  Map<String, dynamic> get _summary {
    final raw = _donation['summary'];
    return raw is Map ? Map<String, dynamic>.from(raw) : const {};
  }

  _State get _state {
    if (_paid.contains(_status)) return _State.success;
    if (_failed.contains(_status)) return _State.failed;
    // Merchant code / bank transfer sent: waits for an admin, so stop asking.
    if (_summary['state'] == 'awaiting') return _State.awaiting;
    return _slow ? _State.slow : _State.pending;
  }

  Future<void> _poll() async {
    try {
      final latest = await widget.check(widget.donationId);
      if (!mounted) return;
      _errors = 0;
      if (latest.isNotEmpty) setState(() => _donation = latest);
    } catch (_) {
      _errors++;
    }
    if (!mounted || _state != _State.pending) return;
    if (_waited >= widget.timeout || _errors > 5) {
      setState(() => _slow = true);
      return;
    }
    _waited += widget.interval;
    _timer = Timer(widget.interval, _poll);
  }

  void _close({bool retry = false}) {
    _timer?.cancel();
    Navigator.of(
      context,
    ).pop(PaymentStatusResult(donation: _donation, retry: retry));
  }

  String _text(String key, String fallback) {
    final value = '${_summary[key] ?? ''}'.trim();
    return value.isEmpty ? fallback : value;
  }

  String get _title {
    switch (_state) {
      case _State.success:
        return _text(
          'title',
          _status == 'test_successful'
              ? 'Test payment successful'
              : widget.isContribution
              ? 'Contribution received'
              : 'Thank you for your gift!',
        );
      case _State.failed:
        return _text(
          'title',
          _status == 'failed' ? 'Payment not completed' : 'Payment cancelled',
        );
      case _State.awaiting:
        return _text('title', 'Payment sent for confirmation');
      case _State.slow:
        return 'Still waiting for confirmation';
      case _State.pending:
        return _text(
          'title',
          widget.checkout ? 'Finish your payment' : 'Check your phone',
        );
    }
  }

  String get _message {
    switch (_state) {
      case _State.success:
        return _text('message', 'Your payment has been confirmed.');
      case _State.failed:
        return _text(
          'message',
          'The payment was not approved. No money was taken. You can try again.',
        );
      case _State.awaiting:
        return _text(
          'message',
          'Thank you! We received your transaction ID. We will confirm your '
              'payment and email your receipt.',
        );
      case _State.slow:
        return 'We have not heard back from the payment provider yet. If you '
            'approved the payment, it will show in your history shortly and '
            'your receipt will be emailed to you. You can close this safely.';
      case _State.pending:
        return _text(
          'message',
          widget.checkout
              ? 'Complete the payment on the page that opened (card or bank '
                    'details). This updates by itself when it is done.'
              : 'A payment prompt has been sent to your phone. Enter your '
                    'Mobile Money PIN to approve it.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final theme = Theme.of(context);
    final amount = '${_summary['amount'] ?? ''}'.trim();
    final showSteps =
        state == _State.pending &&
        !widget.checkout &&
        (_summary['prompt'] ?? true) == true;

    final (Color tint, Widget icon) = switch (state) {
      _State.success => (
        const Color(0xFFECFDF3),
        const Icon(Icons.check_rounded, size: 40, color: AppColors.success),
      ),
      _State.failed => (
        const Color(0xFFFEF3F2),
        const Icon(Icons.close_rounded, size: 40, color: AppColors.error),
      ),
      _State.awaiting => (
        AppColors.primaryFaint,
        Icon(Icons.send_rounded, size: 32, color: AppColors.primary),
      ),
      _State.slow => (
        AppColors.primaryFaint,
        Icon(Icons.hourglass_top_rounded, size: 34, color: AppColors.primary),
      ),
      _State.pending => (
        AppColors.primaryFaint,
        SizedBox(
          width: 34,
          height: 34,
          child: CircularProgressIndicator(
            strokeWidth: 3.5,
            color: AppColors.primary,
          ),
        ),
      ),
    };

    final rows = <(String, String)>[
      if (state == _State.success) ...[
        (
          'Receipt',
          '${_summary['receipt_number'] ?? _donation['receipt_number'] ?? ''}',
        ),
        ('Paid with', '${_summary['method'] ?? ''}'),
        ('Emailed to', '${_summary['emailed_to'] ?? ''}'),
      ],
      if (state == _State.awaiting) ...[
        ('Transaction ID', '${_summary['payer_reference'] ?? ''}'),
        ('Paid with', '${_summary['method'] ?? ''}'),
        ('Status', 'Awaiting confirmation'),
      ],
    ].where((row) => row.$2.trim().isNotEmpty && row.$2 != 'null').toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: AlertDialog(
        contentPadding: const EdgeInsets.fromLTRB(22, 26, 22, 8),
        content: SingleChildScrollView(
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Container(
                    key: ValueKey(state),
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: tint,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: icon,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (amount.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    amount,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  _message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (showSteps) ...[
                  const SizedBox(height: 14),
                  _box(
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Step(
                          1,
                          'Unlock your phone and look for the Mobile Money prompt.',
                        ),
                        _Step(
                          2,
                          'Check the amount, then enter your PIN to approve.',
                        ),
                        _Step(3, 'Keep this open: it updates by itself.'),
                      ],
                    ),
                  ),
                ],
                if (rows.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _box(
                    Column(
                      children: [
                        for (final row in rows)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 86,
                                  child: Text(
                                    row.$1,
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: SelectableText(
                                    row.$2,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          if (state == _State.failed)
            FilledButton.icon(
              onPressed: () => _close(retry: true),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          if (state == _State.success || state == _State.awaiting)
            FilledButton(onPressed: _close, child: const Text('Done'))
          else
            OutlinedButton(onPressed: _close, child: const Text('Close')),
        ],
      ),
    );
  }

  Widget _box(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE5E7EB)),
    ),
    child: child,
  );
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$number. ',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
        ),
      ],
    ),
  );
}
