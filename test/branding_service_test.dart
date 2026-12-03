import 'dart:convert';

import 'package:cou_youth_mobile/services/branding_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reads names, tagline and icons from /branding data', () {
    final brand = BrandingData.fromJson({
      'name': 'Kampala Youth Network',
      'short_name': 'KYN',
      'tagline': 'Growing together.',
      'logo_url': 'https://example.org/brand-logo?v=1',
      'favicon_url': 'https://example.org/favicon?v=2',
      'app_icon_url': 'https://example.org/app-icon?v=2',
    });

    expect(brand.name, 'Kampala Youth Network');
    expect(brand.shortName, 'KYN');
    expect(brand.tagline, 'Growing together.');
    expect(brand.faviconUrl, 'https://example.org/favicon?v=2');
    expect(brand.appIconUrl, 'https://example.org/app-icon?v=2');
  });

  test('missing values fall back to the built-in branding', () {
    final brand = BrandingData.fromJson({'name': '', 'short_name': null});

    expect(brand.name, BrandingData.fallback.name);
    expect(brand.shortName, BrandingData.fallback.shortName);
    expect(brand.appName, 'COU Youth App');
    expect(brand.appIconUrl, isNull);
  });

  test(
    'restore shows the last saved branding before the network answers',
    () async {
      SharedPreferences.setMockInitialValues({
        'branding.last': jsonEncode({
          'name': 'Kampala Youth Network',
          'short_name': 'KYN',
        }),
      });

      await BrandingService.restore();

      expect(BrandingService.current.value.name, 'Kampala Youth Network');
      expect(BrandingService.current.value.shortName, 'KYN');
    },
  );
}
