import 'package:cou_youth_mobile/core/theme/app_colors.dart';
import 'package:cou_youth_mobile/services/branding_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AppColors.apply(AppPalette.fallback));

  test('the app takes its colours from Admin > Settings > Appearance', () {
    final brand = BrandingData.fromJson({
      'primary_color': '#0A7D4F',
      'secondary_color': '#123456',
      'accent_color': '#F25C05',
      'background_color': '#F4F8F6',
    });

    expect(AppColors.apply(brand.palette), isTrue);
    expect(AppColors.primary, const Color(0xFF0A7D4F));
    expect(AppColors.secondary, const Color(0xFF123456));
    expect(AppColors.accent, const Color(0xFFF25C05));
    expect(AppColors.background, const Color(0xFFF4F8F6));

    // Shades follow the main colour: a light tint and a darker shade of green.
    expect(AppColors.primaryLight.computeLuminance(), greaterThan(.85));
    expect(AppColors.primaryDark.computeLuminance(),
        lessThan(AppColors.primary.computeLuminance()));
    expect(AppColors.primaryLight.g, greaterThan(AppColors.primaryLight.r));

    // Text colours never change, so text stays readable.
    expect(AppColors.textPrimary, const Color(0xFF182230));

    // The same colours again are not a change.
    expect(AppColors.apply(brand.palette), isFalse);
  });

  test('missing, invalid or dark values keep the app colours', () {
    final palette = AppPalette.fromHex(
      primary: 'purple',
      background: '#101010', // too dark for the app's dark text
    );

    expect(palette.primary, AppPalette.fallback.primary);
    expect(palette.accent, AppPalette.fallback.accent);
    expect(palette.background, AppPalette.fallback.background);
  });

  test('saved branding keeps the accent and background colours', () {
    final brand = BrandingData.fromJson({
      'accent_color': '#F25C05',
      'background_color': '#F4F8F6',
    });
    final restored = BrandingData.fromJson(brand.toJson());

    expect(restored.accentColor, '#F25C05');
    expect(restored.backgroundColor, '#F4F8F6');
  });
}
