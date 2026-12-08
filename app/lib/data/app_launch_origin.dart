import 'package:flutter/services.dart';

/// Reports whether Android is restoring the task selected from Recents.
class AppLaunchOrigin {
  static const _channel = MethodChannel('org.resview/launch');

  static Future<bool> wasOpenedFromHistory() async {
    try {
      return await _channel.invokeMethod<bool>('wasOpenedFromHistory') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
