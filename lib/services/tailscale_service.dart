import 'dart:io';

import 'package:klangor_tailscale/klangor_tailscale.dart';

import 'debug_logger.dart';

/// Turns Tailscale on when the server can only be reached through it.
///
/// Decided by what the server's name resolves to on the current network: a
/// Tailscale address means the VPN is needed, a LAN address (local DNS at
/// home) means it isn't. Never turns Tailscale off.
class TailscaleService {
  static final _logger = DebugLogger();

  static bool isTailscaleAddress(InternetAddress address) {
    final b = address.rawAddress;
    return b.length == 4 && b[0] == 100 && (b[1] & 0xC0) == 64;
  }

  static Future<bool> needsTailscale(
    String serverUrl, {
    Future<List<InternetAddress>> Function(String host) lookup =
        InternetAddress.lookup,
  }) async {
    final url = serverUrl.contains('://') ? serverUrl : 'https://$serverUrl';
    final host = Uri.parse(url).host;
    if (host.isEmpty) return false;
    // Only resolvable while Tailscale is already on
    if (host.endsWith('.ts.net')) return true;
    final addresses = await lookup(host).timeout(const Duration(seconds: 5));
    return addresses.any(isTailscaleAddress);
  }

  /// Call before connecting. Never throws: the connection attempt that
  /// follows reports the real error.
  static Future<void> ensureForServer(String serverUrl) async {
    if (!Platform.isAndroid) return;
    try {
      if (!await needsTailscale(serverUrl)) return;
      final result = await KlangorTailscale.ensureConnected();
      if (result != 'already_on') {
        _logger.log('🔒 Tailscale needed for server: $result');
      }
    } catch (e) {
      _logger.log('🔒 Tailscale check failed: $e');
    }
  }
}
