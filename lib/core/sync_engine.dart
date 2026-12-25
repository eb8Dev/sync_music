/// Decides when a player has drifted enough to be worth a seek.
///
/// A seek costs a short rebuffer, which leaves the player late again. The engine learns that cost
/// and aims ahead by it, so it usually lands in one jump.
class SyncEngine {
  static const toleranceMs = 350;
  static const cooldownMs = 4000;

  int _leadMs = 250;
  int _lastSeekAt = -cooldownMs;
  bool _measuring = false;
  int _misses = 0;
  int? driftMs;

  int get leadMs => _leadMs;
  bool get inSync => driftMs != null && driftMs!.abs() <= toleranceMs;

  /// Call when the song changes or playback restarts.
  void reset() {
    _lastSeekAt = -cooldownMs;
    _measuring = false;
    _misses = 0;
    driftMs = null;
  }

  /// Returns where to seek to in ms, or null to leave the player alone.
  int? check({required int targetMs, required int actualMs, required int now}) {
    final drift = actualMs - targetMs; // negative means we're behind
    driftMs = drift;
    // Give the last seek time to settle. Wait longer if seeks aren't helping (an ad, a bad network).
    final wait = cooldownMs * (1 << _misses.clamp(0, 3));
    if (now - _lastSeekAt < wait) return null;
    if (_measuring) {
      _measuring = false;
      if (drift.abs() < 3000) {
        _leadMs = (_leadMs - drift * 0.7).round().clamp(0, 2500);
      }
    }
    if (drift.abs() <= toleranceMs) {
      _misses = 0;
      return null;
    }
    _misses++;
    _measuring = true;
    _lastSeekAt = now;
    return targetMs + _leadMs;
  }
}
