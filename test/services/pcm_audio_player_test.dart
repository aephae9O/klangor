import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klangor/services/pcm_audio_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_pcm_sound/methods');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<Uint8List> feeds;
  late Completer<void>? setupGate;
  late StreamController<Uint8List> audio;
  late PcmAudioPlayer player;

  Future<void> settle([int ms = 30]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Future<void> send(int value, int count) async {
    for (var i = 0; i < count; i++) {
      audio.add(Uint8List(4800)..fillRange(0, 4800, value));
    }
    await settle();
  }

  Set<int> fedValues() => feeds.expand((f) => f).toSet();

  setUp(() async {
    feeds = [];
    setupGate = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'setup') await setupGate?.future;
      if (call.method == 'feed') {
        feeds.add(Uint8List.fromList((call.arguments as Map)['buffer'] as Uint8List));
      }
      return true;
    });
    audio = StreamController<Uint8List>.broadcast();
    player = PcmAudioPlayer();
    await player.initialize();
    await player.connectToStream(audio.stream);
    await send(1, 10);
    expect(player.isPlaying, isTrue);
    expect(feeds, isNotEmpty);
  });

  tearDown(() async {
    await player.dispose();
    await audio.close();
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> skip() async {
    await player.pause(isUserInitiated: false, discardIncoming: true);
    await settle();
    feeds.clear();
  }

  test('drops the old track after a skip, then plays the new one', () async {
    await skip();
    await send(1, 40);
    expect(player.isPaused, isTrue);
    expect(feeds, isEmpty);

    player.endSkipDiscard();
    await player.play();
    await send(2, 10);
    expect(fedValues(), {2});
  });

  test('new audio before stream/start still auto-recovers', () async {
    await skip();
    player.endSkipDiscard();
    await send(2, 10);
    expect(player.isPlaying, isTrue);
    expect(fedValues(), {2});
  });

  test('keeps audio that arrives while play() is setting up', () async {
    await skip();
    setupGate = Completer<void>();
    final playing = player.play();
    await send(2, 10);
    setupGate!.complete();
    await playing;
    await send(3, 8);
    expect(feeds.first.first, 2);
    expect(fedValues(), {2, 3});
  });

  test('waits for a reserve, but short streams still play', () async {
    await skip();
    await player.play();
    await send(2, 3);
    expect(feeds, isEmpty);
    await settle(350);
    expect(feeds.single.length, 3 * 4800);
  });

  test('user pause stays paused when leftover audio arrives', () async {
    await player.pause();
    await settle();
    feeds.clear();
    await send(1, 10);
    expect(player.isPaused, isTrue);
    expect(feeds, isEmpty);
  });
}
