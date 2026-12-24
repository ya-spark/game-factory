import 'package:flutter/material.dart';
import 'package:game_core/engine/engine.dart';

/// What one TV app is: its name, colour and games. Everything else is shared.
class TvAppConfig {
  const TvAppConfig({
    required this.title,
    required this.seed,
    required this.games,
    this.years,
    this.version = '',
  });

  final String title;
  final Color seed;

  /// The games in the order of the menu. One game alone makes an app that is that game.
  final MiniGameRegistry games;

  /// First and last school year of a learning (Craft) app; null for an app of plain games.
  final ({int first, int last})? years;
  final String version;

  bool get isLearning => years != null;
}

/// "Foundation" or "Year 4".
String yearName(int year) => year == 0 ? 'Foundation' : 'Year $year';

String subjectName(String id) => id.isEmpty
    ? id
    : id[0].toUpperCase() + id.substring(1).replaceAll('_', ' ');
