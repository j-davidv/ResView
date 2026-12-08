import 'dart:io';

import 'package:flutter/services.dart';

/// Android's validated network state; null means the platform cannot tell us.
/// A service error alone is never evidence that the phone is offline.
class InternetAccess {
  static const _channel = MethodChannel('org.resview/connectivity');
  static Future<bool?> check() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<bool>('hasInternetAccess');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
