import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../screens/contributions_screen.dart';
import '../../screens/donation_checkout_screen.dart';
import '../config/app_config.dart';

/// Opens a web page in the system browser, with a snackbar if it fails.
Future<void> openExternalUrl(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final opened = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);

  if (!opened) {
    messenger?.showSnackBar(SnackBar(content: Text('Could not open $url')));
  }
}

/// Opens a web page inside the app (Chrome Custom Tab / Safari view), falling
/// back to the system browser.
Future<void> openInAppBrowser(BuildContext context, String url) async {
  final opened = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.inAppBrowserView,
  ).catchError((_) => false);
  if (!opened && context.mounted) await openExternalUrl(context, url);
}

Future<void> openPrivacyPolicy(BuildContext context) =>
    openExternalUrl(context, AppConfig.privacyPolicyUrl);

/// Whether donations open the website instead of the in-app checkout.
///
/// Apple only lets approved nonprofits take donations inside an app (and then with
/// Apple Pay), so on iPhone the Donate button opens the website's donate page in
/// the browser. Android keeps the in-app mobile money checkout.
bool get donateOnWebsite => defaultTargetPlatform == TargetPlatform.iOS;

/// Opens donations the way the current platform allows (see [donateOnWebsite]).
Future<void> openDonate(BuildContext context) async {
  if (donateOnWebsite) {
    await openExternalUrl(context, AppConfig.donateUrl);
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const DonationCheckoutScreen()),
  );
}

/// Opens membership contributions: the in-app list on Android, the website's
/// contributions page on iPhone (same rule as [openDonate]).
Future<void> openContributions(BuildContext context) async {
  if (donateOnWebsite) {
    await openExternalUrl(context, AppConfig.contributionsUrl);
    return;
  }
  await Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const ContributionsScreen()));
}
