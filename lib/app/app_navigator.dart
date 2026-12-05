import 'package:flutter/material.dart';

/// App-wide handles so code outside the widget tree (push notifications)
/// can open screens and show messages.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
