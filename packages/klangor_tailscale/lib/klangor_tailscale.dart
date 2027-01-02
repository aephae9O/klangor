import 'package:flutter/services.dart';

class KlangorTailscale {
  static const _channel = MethodChannel('com.klangor.app/tailscale');

  /// Turns Tailscale on if it is off and waits until it is up.
  /// Returns `already_on`, `turned_on`, `timeout` or `not_installed`.
  static Future<String?> ensureConnected() =>
      _channel.invokeMethod<String>('ensureConnected');
}
