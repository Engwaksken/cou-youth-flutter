import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/external_links.dart';

/// Merchant code and bank account a member pays to (a "manual" payment method),
/// from the gateway's `payment_details`. The member pays first, then sends the
/// transaction ID; an admin confirms it.
class ManualPaymentDetails extends StatelessWidget {
  const ManualPaymentDetails({super.key, required this.details});

  /// `{merchant: {network, code, name, ussd}, bank: {bank, account_name,
  /// account_number, branch, swift}, instructions}`; any part may be missing.
  final Map<String, dynamic> details;

  Map<String, dynamic> _part(String key) {
    final raw = details[key];
    return raw is Map ? Map<String, dynamic>.from(raw) : const {};
  }

  @override
  Widget build(BuildContext context) {
    final merchant = _part('merchant');
    final bank = _part('bank');
    final instructions = '${details['instructions'] ?? ''}'.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Pay using these details first, then enter the transaction ID below.',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (merchant.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Heading(
              icon: Icons.phone_android_rounded,
              text: _text(merchant['network']) ?? 'Mobile Money merchant',
            ),
            _Row('Merchant code', _text(merchant['code']), copy: true),
            _Row('Merchant name', _text(merchant['name'])),
            if (_text(merchant['ussd']) != null)
              _Row(
                'Dial',
                _text(merchant['ussd']),
                onTap: () => openExternalUrl(
                  context,
                  Uri(
                    scheme: 'tel',
                    path: _text(merchant['ussd'])!.replaceAll(' ', ''),
                  ).toString(),
                ),
              ),
          ],
          if (bank.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Heading(
              icon: Icons.account_balance_outlined,
              text: _text(bank['bank']) ?? 'Bank transfer',
            ),
            _Row('Account name', _text(bank['account_name'])),
            _Row('Account number', _text(bank['account_number']), copy: true),
            _Row('Branch', _text(bank['branch'])),
            _Row('SWIFT / BIC', _text(bank['swift'])),
          ],
          if (instructions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              instructions,
              style: const TextStyle(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String? _text(dynamic value) {
    final text = '${value ?? ''}'.trim();
    return text.isEmpty || text == 'null' ? null : text;
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.copy = false, this.onTap});

  final String label;
  final String? value;
  final bool copy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    if (value == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ),
          Expanded(
            child: onTap != null
                ? InkWell(
                    onTap: onTap,
                    child: Text(
                      value,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  )
                : SelectableText(
                    value,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: copy ? 15 : 14,
                      letterSpacing: copy ? .5 : 0,
                      color: AppColors.textPrimary,
                    ),
                  ),
          ),
          if (copy)
            IconButton(
              tooltip: 'Copy $label',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: value));
                if (context.mounted) {
                  ScaffoldMessenger.maybeOf(
                    context,
                  )?.showSnackBar(SnackBar(content: Text('$label copied')));
                }
              },
            ),
        ],
      ),
    );
  }
}
