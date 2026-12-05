import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api/api_config.dart';
import '../core/api/api_endpoint.dart';
import '../core/theme/app_colors.dart';

/// Name, tagline, colours and images set in Admin > Settings on the platform.
class BrandingData {
  const BrandingData({
    required this.name,
    required this.shortName,
    this.appName = defaultAppName,
    required this.tagline,
    required this.primaryColor,
    required this.secondaryColor,
    this.accentColor,
    this.backgroundColor,
    this.logoUrl,
    this.faviconUrl,
    this.appIconUrl,
    this.supportEmail,
  });

  final String name;
  final String shortName;

  /// What the app calls itself (title bar, login, start screen, task switcher).
  /// The platform may send `app_name`; otherwise [defaultAppName].
  final String appName;
  final String tagline;

  static const defaultAppName = 'COU Youth App';
  final String primaryColor;
  final String secondaryColor;

  /// Accent and page background from Admin > Settings > Appearance (`#RRGGBB`).
  final String? accentColor;
  final String? backgroundColor;
  final String? logoUrl;
  final String? faviconUrl;

  /// The image the platform picked as the app icon (favicon, or the logo when the
  /// favicon is too small). `tool/sync_brand_assets.dart` builds launcher icons from it.
  final String? appIconUrl;
  final String? supportEmail;

  static const fallback = BrandingData(
    name: 'Church of Uganda Youth Platform',
    shortName: 'COU Youth App',
    tagline:
        'Connecting Young People. Growing Disciples. Transforming Nations.',
    primaryColor: '#4B2E83',
    secondaryColor: '#204F78',
  );

  /// Reads the `data` object of `/branding`. Missing values use [fallback].
  factory BrandingData.fromJson(Map<String, dynamic> data) {
    return BrandingData(
      name: _text(data['name']) ?? fallback.name,
      shortName: _text(data['short_name']) ?? fallback.shortName,
      appName: _text(data['app_name']) ?? defaultAppName,
      tagline: _text(data['tagline']) ?? fallback.tagline,
      primaryColor: _text(data['primary_color']) ?? fallback.primaryColor,
      secondaryColor: _text(data['secondary_color']) ?? fallback.secondaryColor,
      accentColor: _text(data['accent_color']),
      backgroundColor: _text(data['background_color']),
      logoUrl: BrandingService.resolveUrl(_text(data['logo_url'])),
      faviconUrl: BrandingService.resolveUrl(_text(data['favicon_url'])),
      appIconUrl: BrandingService.resolveUrl(_text(data['app_icon_url'])),
      supportEmail: _text(data['support_email']),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'short_name': shortName,
    'app_name': appName,
    'tagline': tagline,
    'primary_color': primaryColor,
    'secondary_color': secondaryColor,
    'accent_color': accentColor,
    'background_color': backgroundColor,
    'logo_url': logoUrl,
    'favicon_url': faviconUrl,
    'app_icon_url': appIconUrl,
    'support_email': supportEmail,
  };

  /// The app's colours for this branding (see [AppColors]).
  AppPalette get palette => AppPalette.fromHex(
    primary: primaryColor,
    secondary: secondaryColor,
    accent: accentColor,
    background: backgroundColor,
  );

  static String? _text(dynamic value) {
    final text = '${value ?? ''}'.trim();
    return text.isEmpty || text == 'null' ? null : text;
  }
}

class BrandingService {
  BrandingService._();

  static const _prefsKey = 'branding.last';

  /// The branding to show right now. Starts as the last copy saved on this device
  /// (see [restore]) and updates when `/branding` answers, so names shown in the
  /// app follow Admin > Settings.
  static final ValueNotifier<BrandingData> current =
      ValueNotifier<BrandingData>(BrandingData.fallback);

  static Future<BrandingData>? _cached;

  static Future<BrandingData> load() {
    return _cached ??= _fetch();
  }

  static void clearCache() {
    _cached = null;
  }

  /// Shows the last saved branding straight away on start, before the network.
  static Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        _show(BrandingData.fromJson(Map<String, dynamic>.from(decoded)));
      }
    } catch (_) {
      // Keep the built-in branding.
    }
  }

  static String? resolveUrl(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;

    final uri = Uri.tryParse(text);
    if (uri != null && uri.hasScheme) return text;

    final origin = ApiEndpoint.siteOrigin;
    return text.startsWith('/') ? '$origin$text' : '$origin/storage/$text';
  }

  static Future<BrandingData> _fetch() async {
    try {
      final response = await ApiConfig.client.get('/branding');
      final raw = response['data'];
      if (raw is! Map) return current.value;

      final data = Map<String, dynamic>.from(raw);

      // The admin may have moved the API. Switch in the background; the next request
      // uses the new address once it is confirmed to answer.
      final remoteApi = data.containsKey('api_base_url')
          ? '${data['api_base_url'] ?? ''}'
          : null;
      if (remoteApi != null) unawaited(ApiEndpoint.applyRemote(remoteApi));

      final brand = BrandingData.fromJson(data);
      _show(brand);
      unawaited(_save(brand));
      return brand;
    } catch (_) {
      // Allow a later retry instead of keeping a failed result for the session.
      _cached = null;
      return current.value;
    }
  }

  /// Shows [brand] and switches the app to its colours. Colours are applied
  /// before listeners run, so the rebuild they trigger already uses them.
  static void _show(BrandingData brand) {
    final coloursChanged = AppColors.apply(brand.palette);
    current.value = brand;
    if (coloursChanged) paletteVersion.value++;
  }

  /// Counts colour changes, so the app can redraw screens that are already open.
  static final ValueNotifier<int> paletteVersion = ValueNotifier<int>(0);

  static Future<void> _save(BrandingData brand) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(brand.toJson()));
    } catch (_) {}
  }
}
