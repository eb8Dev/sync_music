import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sync_music/core/socket_api.dart';

void main() {
  test('asking for the connection while it is opening says hello once', () async {
    // The real server drops anyone who says hello twice.
    final hellos = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      socket.listen((frame) async {
        if (!'$frame'.startsWith('40')) return;
        hellos.add('$frame');
        await Future<void>.delayed(const Duration(milliseconds: 300));
        socket.add('40${jsonEncode({'sid': 'b'})}');
      });
      socket.add('0${jsonEncode({'sid': 'a', 'upgrades': <String>[], 'pingInterval': 25000, 'pingTimeout': 20000, 'maxPayload': 16384})}');
    });
    final api = IoSocketApi('http://127.0.0.1:${server.port}')..connect();
    while (hellos.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await api.ready(timeout: const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(hellos, hasLength(1));
    await server.close(force: true);
  });
}
