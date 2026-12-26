import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sync_music/services/analytics_service.dart';
import 'fake_socket.dart';

void main() {
  List<Map<String, dynamic>> events(FakeSocket s) => [
    for (final m in s.sent.where((s) => s.event == 'TRACK')) ...((m.data! as Map)['events'] as List).cast<Map<String, dynamic>>(),
  ];

  test('events wait on the phone while offline, even if the app is closed, and are sent once', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final offline = FakeSocket()..connected = false;
    Analytics(prefs: prefs, socket: offline, userId: 'secret-id', app: 'android 2.2.0+23')
      ..log('app_opened', {'first': true})
      ..log('tab_opened', {'tab': 'chat'});
    await Future<void>.delayed(Duration.zero);
    expect(offline.sent, isEmpty);
    expect(prefs.getStringList('events'), hasLength(2));

    // The app starts again. The server is busy at first.
    final socket = FakeSocket()..answer = (_, _) => {'ok': false, 'code': 'RATE_LIMITED', 'message': 'Slow down'};
    final next = Analytics(prefs: prefs, socket: socket, userId: 'secret-id', app: 'android 2.2.0+23');
    await next.flush();
    expect(prefs.getStringList('events'), hasLength(2));
    socket
      ..sent.clear()
      ..answer = null
      ..push('connect');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(events(socket).map((e) => e['name']), ['app_opened', 'tab_opened']);
    expect(events(socket).first['ago'], greaterThanOrEqualTo(0));
    expect(jsonEncode(socket.sent.first.data), contains('android 2.2.0+23'));
    expect(prefs.getStringList('events'), isEmpty);
    await next.flush();
    expect(events(socket), hasLength(2));
  });

  test('a big pile goes out in small batches', () async {
    SharedPreferences.setMockInitialValues({});
    final socket = FakeSocket()..connected = false;
    final a = Analytics(prefs: await SharedPreferences.getInstance(), socket: socket, userId: 'secret-id');
    for (var i = 0; i < 120; i++) {
      a.log('n', {'i': i});
    }
    socket.connected = true;
    await a.flush();
    expect(socket.sent, hasLength(3));
    expect({for (final e in events(socket)) (e['props'] as Map)['i']}, hasLength(120));
  });
}
