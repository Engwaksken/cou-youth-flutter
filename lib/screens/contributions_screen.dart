import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/donation_checkout_service.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';
import 'donation_checkout_screen.dart';

/// Membership contributions the member owes, with what is paid and left,
/// and a Pay button for each.
class ContributionsScreen extends StatefulWidget {
  const ContributionsScreen({super.key, this.service});

  /// For tests.
  final DonationCheckoutService? service;

  @override
  State<ContributionsScreen> createState() => _ContributionsScreenState();
}

class _ContributionsScreenState extends State<ContributionsScreen> {
  late final DonationCheckoutService _service =
      widget.service ?? DonationCheckoutService();

  List<Map<String, dynamic>> _fees = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fees = await _service.contributions();
      if (!mounted) return;
      setState(() {
        _fees = fees;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Your contributions could not be loaded. Please try again.';
        _loading = false;
      });
    }
  }

  Future<void> _pay(Map<String, dynamic> fee) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DonationCheckoutScreen(contribution: fee),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return YouthScreenScaffold(
      title: 'Contributions',
      subtitle: 'Pay your membership contributions.',
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: _loading
          ? const YouthLoading(label: 'Loading contributions…')
          : _error != null
          ? YouthErrorState(
              title: 'Could not load contributions',
              message: _error!,
              onRetry: _load,
            )
          : _fees.isEmpty
          ? const YouthEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Nothing to pay',
              message:
                  'When your church sets a membership contribution, it shows here and you can pay it online.',
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                itemCount: _fees.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) =>
                    ContributionCard(fee: _fees[index], onPay: _pay),
              ),
            ),
    );
  }
}

class ContributionCard extends StatelessWidget {
  const ContributionCard({super.key, required this.fee, required this.onPay});

  final Map<String, dynamic> fee;
  final ValueChanged<Map<String, dynamic>> onPay;

  static double _num(dynamic value) => double.tryParse('${value ?? ''}') ?? 0;

  static String money(num value) {
    final digits = value.round().toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  @override
  Widget build(BuildContext context) {
    final currency = '${fee['currency'] ?? 'UGX'}';
    final amount = _num(fee['amount']);
    final paid = _num(fee['paid']);
    final remaining = _num(fee['remaining']);
    final isPaid = fee['is_paid'] == true;
    final overdue = fee['is_overdue'] == true;
    final organisation = '${fee['organisation'] ?? ''}'.trim();
    final due = '${fee['due_date'] ?? ''}'.trim();
    final progress = amount > 0 ? (paid / amount).clamp(0.0, 1.0) : 0.0;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${fee['name'] ?? 'Contribution'}, ${fee['year'] ?? ''}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                _Chip(
                  label: isPaid ? 'Paid' : (overdue ? 'Overdue' : 'Due'),
                  color: isPaid
                      ? AppColors.success
                      : (overdue
                            ? Theme.of(context).colorScheme.error
                            : AppColors.warning),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                organisation.isEmpty ? 'All members' : organisation,
                if (due.isNotEmpty) 'Due $due',
              ].join(' · '),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: AppColors.primaryFaint,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$currency ${money(paid)} of ${money(amount)} paid',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
            if (!isPaid) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => onPay(fee),
                  icon: const Icon(Icons.lock_outline_rounded),
                  label: Text('Pay $currency ${money(remaining)}'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}
