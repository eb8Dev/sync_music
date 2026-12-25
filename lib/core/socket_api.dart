import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;

/// What the server said no to, in words fit for the screen.
class CommandException implements Exception {
  final String code, message;
  const CommandException(this.code, this.message);
  @override
  String toString() => message;
}

/// The one place that talks to the socket. Everything else sees commands and events.
abstract class SocketApi {
  bool get isConnected;
  void connect();
  void on(String event, void Function(dynamic) handler);

  /// Sends a command and waits for the server's yes or no.
  Future<Map<String, dynamic>> send(String event, [Object? data]);

  /// Completes once connected. The free server can take most of a minute to wake up.
  Future<void> ready({Duration timeout = const Duration(seconds: 75)});
}

class IoSocketApi implements SocketApi {
  IoSocketApi(String url)
    : _socket = io.io(
        url,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .enableReconnection()
            .setReconnectionAttempts(double.infinity)
            .setReconnectionDelay(800)
            .setReconnectionDelayMax(8000)
            .setTimeout(60000)
            .build(),
      );

  final io.Socket _socket;

  @override
  bool get isConnected => _socket.connected;
  @override
  void connect() {
    // Connecting again while the first try is opening says hello twice, and the server hangs up.
    if (!_socket.active) _socket.connect();
  }

  @override
  void on(String event, void Function(dynamic) handler) => _socket.on(event, handler);

  @override
  Future<void> ready({Duration timeout = const Duration(seconds: 75)}) async {
    if (_socket.connected) return;
    final done = Completer<void>();
    void onConnect(dynamic _) {
      if (!done.isCompleted) done.complete();
    }

    _socket.on('connect', onConnect);
    connect();
    try {
      await done.future.timeout(
        timeout,
        onTimeout: () => throw const CommandException('OFFLINE', "Can't reach the party server. Check your internet and try again."),
      );
    } finally {
      _socket.off('connect', onConnect);
    }
  }

  @override
  Future<Map<String, dynamic>> send(String event, [Object? data]) async {
    if (!_socket.connected) {
      throw const CommandException('OFFLINE', "You're offline. Hang on.");
    }
    final done = Completer<Map<String, dynamic>>();
    _socket.emitWithAck(
      event,
      data ?? const <String, dynamic>{},
      ack: ([dynamic reply]) {
        if (done.isCompleted) return;
        done.complete(reply is Map ? Map<String, dynamic>.from(reply) : const {});
      },
    );
    final reply = await done.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => throw const CommandException('TIMEOUT', 'That took too long. Try again.'),
    );
    if (reply['ok'] == false) {
      throw CommandException('${reply['code']}', '${reply['message']}');
    }
    return reply;
  }
}
