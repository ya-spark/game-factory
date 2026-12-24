import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads text aloud with the TV's own voice. Many TVs have none: then nothing is said and nothing breaks.
abstract class TvSpeech {
  const TvSpeech();
  Future<void> speak(String text);
  Future<void> stop();
}

class NoTvSpeech extends TvSpeech {
  const NoTvSpeech();
  @override
  Future<void> speak(String text) async {}
  @override
  Future<void> stop() async {}
}

class DeviceTvSpeech extends TvSpeech {
  DeviceTvSpeech({this.locale = 'en-AU'});
  final String locale;
  final FlutterTts _tts = FlutterTts();
  late final Future<bool> _ready = _init();

  Future<bool> _init() async {
    try {
      final langs = await _tts.getLanguages;
      if (langs is! List || langs.isEmpty) return false;
      if (langs.contains(locale)) await _tts.setLanguage(locale);
      return true;
    } on Object catch (e) {
      debugPrint('No voice on this TV: $e');
      return false;
    }
  }

  @override
  Future<void> speak(String text) async {
    if (text.trim().isEmpty || !await _ready) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } on Object catch (e) {
      debugPrint('Reading aloud failed: $e');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } on Object {
      // nothing to stop
    }
  }
}
