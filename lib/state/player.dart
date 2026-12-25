import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the video player on this phone is doing. Only the player writes to it.
class PlayerStatus {
  final Duration? duration;

  /// Null until measured. Negative means this phone is behind.
  final int? driftMs;
  final bool inSync;

  /// Paused on this phone only, while the party plays on.
  final bool pausedHere;

  /// This phone can't play the current video.
  final bool failed;
  const PlayerStatus({this.duration, this.driftMs, this.inSync = false, this.pausedHere = false, this.failed = false});

  PlayerStatus copyWith({Duration? duration, int? driftMs, bool? inSync, bool? pausedHere, bool? failed}) => PlayerStatus(
    duration: duration ?? this.duration,
    driftMs: driftMs ?? this.driftMs,
    inSync: inSync ?? this.inSync,
    pausedHere: pausedHere ?? this.pausedHere,
    failed: failed ?? this.failed,
  );
}

class PlayerNotifier extends Notifier<PlayerStatus> {
  /// Set by the player. Starts it again after a local pause.
  void Function()? resume;

  @override
  PlayerStatus build() => const PlayerStatus();
  void set(PlayerStatus next) => state = next;
}

final playerProvider = NotifierProvider<PlayerNotifier, PlayerStatus>(PlayerNotifier.new);
