import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app/app_navigator.dart';
import 'app/auth_gate.dart';
import 'app/main_navigation_screen.dart';
import 'core/accessibility/accessibility_controller.dart';
import 'core/api/api_endpoint.dart';
import 'core/localization/app_locale_controller.dart';
import 'core/localization/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'services/branding_service.dart';
import 'widgets/connectivity_gate.dart';
import 'widgets/youth_decorated_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Edge-to-edge on every Android version (Android 15+ enforces it): the app
  // draws behind transparent system bars and pads its content for them.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  await ApiEndpoint.init();
  await BrandingService.restore();
  BrandingService.paletteVersion.addListener(_redrawWithNewColours);
  runApp(const CouYouthApp());
  // Also picks up an API address change made in Admin > Settings.
  unawaited(BrandingService.load());
}

/// The admin changed the brand colours: rebuild every open screen, since many
/// read [AppColors] directly rather than through the theme.
void _redrawWithNewColours() {
  void mark(Element element) {
    element.markNeedsBuild();
    element.visitChildren(mark);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mark);
}

class CouYouthApp extends StatelessWidget {
  const CouYouthApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AccessibilitySettings>(
      valueListenable: AccessibilityController.instance,
      builder: (context, accessibility, _) {
        return ValueListenableBuilder<Locale>(
          valueListenable: AppLocaleController.instance,
          builder: (context, _, _) => ValueListenableBuilder<BrandingData>(
            valueListenable: BrandingService.current,
            builder: (context, _, _) {
              return MaterialApp(
                navigatorKey: appNavigatorKey,
                scaffoldMessengerKey: appMessengerKey,
                debugShowCheckedModeBanner: false,
                // The app's own name (see BrandingData.appName).
                title: BrandingService.current.value.appName,
                theme: buildYouthTheme(accessibility),
                locale: const Locale('en'),
                supportedLocales: const [Locale('en')],
                localizationsDelegates: const [
                  AppStrings.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                builder: (context, child) {
                  if (child == null) return const SizedBox.shrink();

                  final mediaQuery = MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(accessibility.textScale),
                    disableAnimations: accessibility.reduceMotion,
                  );

                  Widget result = YouthDecoratedBackground(
                    child: MediaQuery(data: mediaQuery, child: child),
                  );

                  if (accessibility.grayscale) {
                    result = ColorFiltered(
                      colorFilter: const ColorFilter.matrix(<double>[
                        0.2126,
                        0.7152,
                        0.0722,
                        0,
                        0,
                        0.2126,
                        0.7152,
                        0.0722,
                        0,
                        0,
                        0.2126,
                        0.7152,
                        0.0722,
                        0,
                        0,
                        0,
                        0,
                        0,
                        1,
                        0,
                      ]),
                      child: result,
                    );
                  }

                  return result;
                },
                home: const ConnectivityGate(
                  child: AuthGate(authenticatedBuilder: _buildMainNavigation),
                ),
              );
            },
          ),
        );
      },
    );
  }

  static Widget _buildMainNavigation(
    BuildContext context,
    Future<void> Function() exitSession,
  ) {
    return MainNavigationScreen(onExitSession: exitSession);
  }
}
