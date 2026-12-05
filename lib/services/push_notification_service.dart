import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/app_navigator.dart';
import '../screens/birthday_screen.dart';
import '../screens/notifications_screen.dart';
import 'device_registration_service.dart';

class PushNotificationService {
  PushNotificationService({DeviceRegistrationService? devices})
    : _devices = devices ?? DeviceRegistrationService();

  final DeviceRegistrationService _devices;

  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  String? _registeredToken;
  bool _started = false;

  bool get isStarted => _started;

  Future<void> start() async {
    if (_started || kIsWeb) return;

    final platform = _platformName();
    if (platform == null) return;

    try {
      await Firebase.initializeApp();

      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return;
      }

      // register()/onRegistered hand out a Firebase Installation ID for FCM's
      // direct-send API. The platform sends pushes to FCM registration tokens,
      // so keep using the token API until the server moves to direct-send.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null && token.trim().isNotEmpty) {
        await _registerToken(platform, token);
      }

      // ignore: deprecated_member_use
      _tokenSubscription = messaging.onTokenRefresh.listen((token) async {
        try {
          await _registerToken(platform, token);
        } catch (error, stackTrace) {
          debugPrint('Push token refresh registration failed: $error');
          debugPrintStack(stackTrace: stackTrace);
        }
      });

      // While the app is open the system shows no banner, so show one here.
      _foregroundSubscription = FirebaseMessaging.onMessage.listen(_showInApp);

      // Tapping a push opens the matching screen: from the background...
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(_open);

      // ...or when the tap launched the app from closed.
      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _open(initial));
      }

      _started = true;
    } catch (error, stackTrace) {
      // Firebase configuration is intentionally optional during development.
      // The app should remain usable until google-services / iOS Firebase
      // configuration has been added to the project.
      debugPrint('Push notifications are not configured: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> stop() async {
    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    _tokenSubscription = null;
    _foregroundSubscription = null;
    _openedSubscription = null;

    final token = _registeredToken;
    if (token != null && token.trim().isNotEmpty) {
      try {
        await _devices.unregister(token);
      } catch (error) {
        debugPrint('Push token unregister failed: $error');
      }
    }

    _registeredToken = null;
    _started = false;
  }

  static bool _isBirthday(RemoteMessage message) =>
      message.data['type'] == 'birthday';

  void _showInApp(RemoteMessage message) {
    final title = message.notification?.title ?? 'New notification';

    // A birthday greeting deserves the full card straight away.
    if (_isBirthday(message)) {
      _open(message);
      return;
    }

    appMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 6),
          action: SnackBarAction(label: 'View', onPressed: () => _open(message)),
        ),
      );
  }

  void _open(RemoteMessage message) {
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) return;

    if (_isBirthday(message)) {
      BirthdayScreen.open(
        navigator,
        title: message.notification?.title ?? 'Happy birthday!',
        message: message.notification?.body ?? '',
      );
      return;
    }

    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
  }

  Future<void> _registerToken(String platform, String token) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty || cleanToken == _registeredToken) return;

    await _devices.register(
      platform: platform,
      pushToken: cleanToken,
      deviceName: 'COU Youth Flutter',
    );

    _registeredToken = cleanToken;
  }

  String? _platformName() {
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => null,
    };
  }
}
