import 'dart:ui' as ui;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'debug_logger.dart';
import 'settings_service.dart';

/// Owns the persistent player ID this app install registers with at Music
/// Assistant.
class DeviceIdService {
  // The ID in use right now (also read by SettingsService.getBuiltinPlayerId)
  static const String _keyLocalPlayerId = 'local_player_id';
  // One ID per MA user, so switching accounts and back reuses the same player
  static const String _keyPlayerIdForUserPrefix = 'local_player_id_for_';
  static final _logger = DebugLogger();

  /// Detect if device is a tablet based on screen size
  /// Uses the standard 600dp threshold (shortest side >= 600 = tablet)
  static bool get isTablet {
    try {
      final view = ui.PlatformDispatcher.instance.views.first;
      final size = view.physicalSize / view.devicePixelRatio;
      return size.shortestSide >= 600;
    } catch (e) {
      _logger.log('Failed to detect device type: $e');
      return false; // Default to phone if detection fails
    }
  }

  /// Get the player ID of this app install, creating it on first use.
  /// Format: klangor_{username}_{random}
  ///
  /// The ID is generated once per MA user and then kept for good, because
  /// Music Assistant treats a changed ID as a new player (empty queue, default
  /// settings, stale entry left behind). It must not be derived from anything
  /// that can change: up to 4.1.9 it ended in Android's Build.ID, which changes
  /// with OS updates and is identical on all devices running the same build.
  /// An ID stored by those versions is kept as it is.
  static Future<String> getOrCreateDevicePlayerId() async {
    final prefs = await SharedPreferences.getInstance();
    final username = (await SettingsService.getUsername() ?? '').toLowerCase();
    final activeId = prefs.getString(_keyLocalPlayerId);

    // Username not known (yet): no reason to give up the ID we have.
    if (username.isEmpty && activeId != null) return activeId;

    final userKey = '$_keyPlayerIdForUserPrefix$username';
    var playerId = prefs.getString(userKey);
    if (playerId != null) {
      _logger.log('Using existing player ID: $playerId');
    } else {
      final idPrefix = username.isEmpty ? 'klangor_' : 'klangor_${username}_';
      if (activeId != null && activeId.toLowerCase().startsWith(idPrefix)) {
        playerId = activeId;
        _logger.log('Keeping player ID from earlier version: $playerId');
      } else {
        playerId = '$idPrefix${const Uuid().v4().substring(0, 8)}';
        _logger.log('Generated new player ID: $playerId');
      }
      await prefs.setString(userKey, playerId);
    }

    if (activeId != playerId) {
      await prefs.setString(_keyLocalPlayerId, playerId);
    }
    return playerId;
  }
}
