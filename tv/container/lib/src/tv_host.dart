import 'package:flutter/widgets.dart';
import 'package:game_core/host/game_host.dart';

import '../core/services.dart';
import 'tv_speech.dart';

/// What the shared games ask of the TV app: the voice, the settings and the coins. No ads, no leaderboards, no
/// sharing: those stay at the "nothing" answers of [GameHost], and a second chance is free.
class TvGameHost extends GameHost {
  const TvGameHost();

  @override
  GameReadAloud? readAloud(BuildContext context) {
    final s = ServicesScope.of(context);
    return s.profile.data.voiceOn ? _ReadAloud(s.speech) : null;
  }

  @override
  bool autoRead(BuildContext context) {
    final d = ServicesScope.of(context).profile.data;
    return d.voiceOn && d.readAloud;
  }

  @override
  bool reduceMotion(BuildContext context) =>
      ServicesScope.of(context).profile.data.reduceMotion;

  @override
  Widget banner(BuildContext context, GameBannerSlot slot) =>
      const SizedBox.shrink();

  @override
  bool youngerLevel(BuildContext context) =>
      (ServicesScope.of(context).profile.data.year ?? 12) <= 2;

  @override
  Future<void> addCoins(BuildContext context, int n) =>
      ServicesScope.of(context).profile.addCoins(n);
}

class _ReadAloud implements GameReadAloud {
  const _ReadAloud(this._speech);
  final TvSpeech _speech;

  @override
  Future<void> read(String text, {String? audioRef}) => _speech.speak(text);

  @override
  Future<void> stop() => _speech.stop();
}
