import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:klangor/services/tailscale_service.dart';

void main() {
  Future<bool> needs(String url, String resolvesTo) =>
      TailscaleService.needsTailscale(url,
          lookup: (_) async => [InternetAddress(resolvesTo)]);

  test('needed when the name resolves to a Tailscale address', () async {
    expect(await needs('https://music.example.com', '100.64.0.1'), isTrue);
    expect(await needs('music.example.com', '100.127.255.254'), isTrue);
  });

  test('not needed for LAN or public addresses', () async {
    for (final ip in ['192.168.1.5', '100.63.0.1', '100.128.0.1', '8.8.8.8']) {
      expect(await needs('https://music.example.com', ip), isFalse, reason: ip);
    }
  });

  test('ts.net names need it without a lookup', () async {
    expect(
        await TailscaleService.needsTailscale('http://music.tail1.ts.net:8095',
            lookup: (_) => throw const SocketException('no DNS')),
        isTrue);
  });
}
