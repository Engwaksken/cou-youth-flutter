import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// The church's birthday greeting, opened from the push notification or the
/// notifications list.
class BirthdayScreen extends StatelessWidget {
  const BirthdayScreen({super.key, required this.title, required this.message});

  final String title;
  final String message;

  /// Shows the greeting as a full-screen card.
  static Future<void> open(
    NavigatorState navigator, {
    required String title,
    required String message,
  }) {
    return navigator.push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => BirthdayScreen(title: title, message: message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: Stack(
        children: [
          const Positioned.fill(child: _Confetti()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: reduceMotion ? 1 : 0.85, end: 1),
                  duration: Duration(milliseconds: reduceMotion ? 0 : 500),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 30,
                          offset: Offset(0, 16),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.cake_rounded,
                            size: 44,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              height: 1.15,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 16,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.favorite_rounded),
                            label: const Text('Thank you!'),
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
    );
  }
}

/// A light scatter of coloured dots behind the card (static, so it respects
/// reduced-motion settings and costs nothing to draw).
class _Confetti extends StatelessWidget {
  const _Confetti();

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ConfettiPainter());
}

class _ConfettiPainter extends CustomPainter {
  static const _colors = [
    Color(0xFFFFC83D),
    Color(0xFFFF6B4A),
    Color(0xFF6EE7B7),
    Color(0xFF93C5FD),
    Color(0xFFF9A8D4),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // A fixed pattern (no randomness) so it looks the same on every frame.
    for (var i = 0; i < 46; i++) {
      final x = ((i * 73) % 100) / 100 * size.width;
      final y = ((i * 37 + 11) % 100) / 100 * size.height;
      final paint = Paint()..color = _colors[i % _colors.length].withValues(alpha: .8);
      if (i.isEven) {
        canvas.drawCircle(Offset(x, y), 3.0 + (i % 4), paint);
      } else {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(i * .6);
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -2, 12, 4), const Radius.circular(2)),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
