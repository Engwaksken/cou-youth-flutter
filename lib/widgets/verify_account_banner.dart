import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../screens/verify_account_screen.dart';
import '../services/account_service.dart';

/// Opens the verify screen and confirms when it worked.
Future<void> openVerifyAccount(BuildContext context) async {
  final verified = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => const VerifyAccountScreen()),
  );
  if (verified == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your account is verified.')),
    );
  }
}

/// Shown to signed-in members who have not verified their email or phone yet.
/// Hides itself for everyone else.
class VerifyAccountBanner extends StatelessWidget {
  const VerifyAccountBanner({super.key, this.padding = const EdgeInsets.only(bottom: 16)});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AccountService.verification, AccountService.current]),
      builder: (context, _) {
        if (!AccountService.needsVerification) return const SizedBox.shrink();
        return Padding(
          padding: padding,
          child: Material(
            color: AppColors.warning.withValues(alpha: 0.08),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: AppColors.warning.withValues(alpha: 0.35)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => openVerifyAccount(context),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                child: Row(
                  children: [
                    const Icon(Icons.mark_email_unread_outlined, color: AppColors.warning),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Verify your account',
                            style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Confirm your email or phone to join events and groups, give, and send prayer requests.',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => openVerifyAccount(context),
                      child: const Text('Verify'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
