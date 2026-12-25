/// What differs between the Craft apps. Each app sets [craftVariant] once, before the first use
/// (in `main` and in its tests).
library;

import 'package:game_core/engine/engine.dart';

class CraftVariant {
  const CraftVariant({
    required this.games,
    required this.saveVersion,
    this.shareNicknameDefault = false,
  });

  /// The app's minigames.
  final MiniGameRegistry games;

  /// The save format this app writes. An app never lowers it, and raising it stops an older build
  /// from opening the newer save.
  final int saveVersion;

  /// Whether the child's nickname is on by default when sharing a report.
  final bool shareNicknameDefault;
}

late CraftVariant craftVariant;
