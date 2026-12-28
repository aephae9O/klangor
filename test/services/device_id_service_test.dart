import 'package:flutter_test/flutter_test.dart';
import 'package:klangor/services/device_id_service.dart';
import 'package:klangor/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // One store for all tests: SettingsService caches the SharedPreferences
  // instance, so replacing the mock per test would leave it on the old one.
  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  Future<void> start(Map<String, Object> stored, {String? user}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    for (final e in stored.entries) {
      await prefs.setString(e.key, e.value as String);
    }
    await SettingsService.setUsername(user);
  }

  Future<String> id() => DeviceIdService.getOrCreateDevicePlayerId();

  test('keeps the build-number based ID of earlier versions', () async {
    await start({'local_player_id': 'klangor_harald_CP2A.260'}, user: 'harald');
    expect(await id(), 'klangor_harald_CP2A.260');
    expect(await id(), 'klangor_harald_CP2A.260');
  });

  test('generates a random ID once on a fresh install', () async {
    await start({}, user: 'harald');
    final first = await id();
    expect(first, matches(RegExp(r'^klangor_harald_[0-9a-f]{8}$')));
    expect(await id(), first);
    expect((await SettingsService.getBuiltinPlayerId()).toString(), first);

    await start({}, user: 'harald');
    expect(await id(), isNot(first));
  });

  test('uses a separate ID per user and returns to the old one', () async {
    await start({'local_player_id': 'klangor_harald_CP2A.260'}, user: 'harald');
    await id();

    await SettingsService.setUsername('anna');
    expect(await id(), startsWith('klangor_anna_'));

    await SettingsService.setUsername('Harald');
    expect(await id(), 'klangor_harald_CP2A.260');
    expect((await SettingsService.getBuiltinPlayerId()).toString(), 'klangor_harald_CP2A.260');
  });

  test('keeps the current ID while the username is unknown', () async {
    await start({'local_player_id': 'klangor_harald_CP2A.260'});
    expect(await id(), 'klangor_harald_CP2A.260');
  });
}
