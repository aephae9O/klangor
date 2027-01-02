import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klangor/services/auth/auth_manager.dart';
import 'package:klangor/services/music_assistant_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpServer server;
  late MusicAssistantAPI api;
  var connections = 0;
  var answering = true;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (_) async => null);
    connections = 0;
    answering = true;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.transform(WebSocketTransformer()).listen((socket) {
      connections++;
      socket.add(jsonEncode({'server_version': '2.5.0', 'schema_version': 27}));
      socket.listen((message) {
        final id = (jsonDecode(message as String) as Map)['message_id'];
        if (answering) socket.add(jsonEncode({'message_id': id, 'result': {}}));
      });
    });
    api = MusicAssistantAPI('http://127.0.0.1:${server.port}', AuthManager());
    await api.connect();
  });

  tearDown(() async {
    api.dispose();
    await server.close(force: true);
  });

  Future<bool> check() => api.checkConnection(
      timeout: const Duration(milliseconds: 300),
      reconnectDelay: Duration.zero);

  test('keeps a connection that still answers', () async {
    expect(await check(), isTrue);
    expect(connections, 1);
    expect(api.currentConnectionState, MAConnectionState.connected);
  });

  test('replaces a connection that silently died', () async {
    answering = false;
    expect(await check(), isFalse);
    answering = true;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(connections, 2);
    expect(await check(), isTrue);
    // The old socket closing must not tear down the new connection
    await Future<void>.delayed(const Duration(seconds: 4));
    expect(connections, 2);
    expect(api.currentConnectionState, MAConnectionState.connected);
  });
}
