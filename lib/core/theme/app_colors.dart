import 'package:flutter/material.dart';

/// The colours the app is drawn with.
///
/// The brand colours (main, second, accent and page background) come from
/// Admin > Settings > Appearance on the platform, through `/branding`, so the
/// app matches the website. Lighter and darker shades are worked out from them.
/// Text and status colours stay fixed so they always stay readable.
abstract final class AppColors {
  static AppPalette _palette = AppPalette.fallback;

  static AppPalette get palette => _palette;

  /// Switches to [palette]. Returns whether anything changed.
  static bool apply(AppPalette palette) {
    if (palette == _palette) return false;
    _palette = palette;
    return true;
  }

  static Color get primary => _palette.primary;
  static Color get primaryDark => _palette.primaryDark;
  static Color get primaryLight => _palette.primaryLight;
  static Color get primaryFaint => _palette.primaryFaint;

  static Color get secondary => _palette.secondary;
  static Color get secondaryLight => _palette.secondaryLight;

  /// Badges, streaks and highlights (the website's accent colour).
  static Color get accent => _palette.accent;
  static Color get accentLight => _palette.accentLight;

  static const white = Color(0xFFFFFFFF);

  // Brand-tinted page background. Cards stay pure white so hierarchy is clear.
  static Color get background => _palette.background;
  static const surface = Color(0xFFFFFFFF);
  static Color get surfaceSoft => _palette.background;
  static Color get surfaceMuted => _palette.surfaceMuted;

  static const textPrimary = Color(0xFF182230);
  static const textSecondary = Color(0xFF4B5565);
  static const textMuted = Color(0xFF6B7280);

  static Color get border => _palette.border;
  static Color get borderStrong => _palette.borderStrong;

  static const success = Color(0xFF15803D);
  static const warning = Color(0xFFB45309);
  static const error = Color(0xFFB42318);
  static const info = Color(0xFF0369A1);
}

/// One set of brand colours with the shades derived from them.
@immutable
class AppPalette {
  AppPalette({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.background,
  }) : primaryDark = _mix(primary, const Color(0xFF000000), .3),
       primaryLight = _mix(const Color(0xFFFFFFFF), primary, .09),
       primaryFaint = _mix(const Color(0xFFFFFFFF), primary, .045),
       secondaryLight = _mix(const Color(0xFFFFFFFF), secondary, .1),
       accentLight = _mix(const Color(0xFFFFFFFF), accent, .18),
       surfaceMuted = _mix(background, primary, .07),
       border = _mix(const Color(0xFFFFFFFF), primary, .17),
       borderStrong = _mix(const Color(0xFFFFFFFF), primary, .3);

  /// The app's own colours, used until the platform has answered once.
  static final fallback = AppPalette(
    primary: const Color(0xFF4B2E83),
    secondary: const Color(0xFF204F78),
    accent: const Color(0xFFFFC23D),
    background: const Color(0xFFF5F1FA),
  );

  /// Builds a palette from `#RRGGBB` values; anything missing or invalid keeps
  /// the [fallback] colour. A dark page background is ignored, because the
  /// app's text is dark.
  factory AppPalette.fromHex({
    String? primary,
    String? secondary,
    String? accent,
    String? background,
  }) {
    final page = parseHex(background);
    return AppPalette(
      primary: parseHex(primary) ?? fallback.primary,
      secondary: parseHex(secondary) ?? fallback.secondary,
      accent: parseHex(accent) ?? fallback.accent,
      background: page != null && page.computeLuminance() > .6
          ? page
          : fallback.background,
    );
  }

  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color primaryFaint;
  final Color secondary;
  final Color secondaryLight;
  final Color accent;
  final Color accentLight;
  final Color background;
  final Color surfaceMuted;
  final Color border;
  final Color borderStrong;

  static Color? parseHex(String? value) {
    final hex = (value ?? '').trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
    return Color(int.parse('FF$hex', radix: 16));
  }

  static Color _mix(Color from, Color to, double amount) =>
      Color.lerp(from, to, amount)!;

  @override
  bool operator ==(Object other) =>
      other is AppPalette &&
      other.primary == primary &&
      other.secondary == secondary &&
      other.accent == accent &&
      other.background == background;

  @override
  int get hashCode => Object.hash(primary, secondary, accent, background);
}
