/// Estimates the server's clock from ping round trips. The quickest round trip has the least
/// guesswork in it, so its offset wins until it gets old.
class ServerClock {
  ServerClock([int Function()? localNow]) : _local = localNow ?? (() => DateTime.now().millisecondsSinceEpoch);

  final int Function() _local;
  final List<({int rtt, int offset, int at})> _samples = [];
  int _offset = 0;

  int get now => _local() + _offset;
  int get localNow => _local();
  bool get isSettled => _samples.length >= 3;

  void addSample({required int sentAt, required int serverTime}) {
    final receivedAt = _local();
    final rtt = receivedAt - sentAt;
    if (rtt < 0 || rtt > 10000) return;
    _samples.add((rtt: rtt, offset: serverTime + rtt ~/ 2 - receivedAt, at: receivedAt));
    _samples.removeWhere((s) => receivedAt - s.at > 120000);
    if (_samples.length > 12) _samples.removeAt(0);
    _offset = _samples.reduce((a, b) => a.rtt <= b.rtt ? a : b).offset;
  }

  /// Rough offset from any server message, used only until the first ping returns.
  void seed(int serverTime) {
    if (_samples.isEmpty) _offset = serverTime - _local();
  }

  /// After a reconnect the network path may differ, so start measuring again.
  void reset() => _samples.clear();
}
