/// Blockfall: a game. A container shows the game screen and provides a [BlockfallServices] above it
/// with [BlockfallServicesScope]. Spec: `docs/SPEC.md`.
library;

export 'src/game/controls.dart';
export 'src/core/audio/blockfall_audio.dart';

export 'package:game_core/kit/audio/audio.dart' hide ambienceTracks;

export 'src/core/clock.dart';
export 'src/core/retention/achievements.dart';
export 'src/core/retention/daily_challenges.dart';
export 'src/core/retention/daily_reward.dart';
export 'src/core/retention/streaks.dart';
export 'src/core/save/save_data.dart';
export 'src/core/tips/tip_service.dart';
export 'src/game/flame/blockfall_flame_game.dart';
export 'src/game/flame/blockfall_layout.dart';
export 'src/game/flame/gem_painter.dart';
export 'src/game/flame/touch_controls.dart';
export 'src/game/rules/active_piece.dart';
export 'src/game/rules/bag.dart';
export 'src/game/rules/blockfall_game.dart';
export 'src/game/rules/events.dart';
export 'src/game/rules/fit.dart';
export 'src/game/rules/gravity.dart';
export 'src/game/rules/piece_type.dart';
export 'src/game/rules/powerups.dart';
export 'src/game/rules/scoring.dart';
export 'src/game/rules/theme_rotation.dart';
export 'src/game/rules/well.dart';
export 'src/game/themes/block_theme.dart';
export 'src/game/themes/special_overlay.dart';
export 'src/game/tips.dart';
export 'src/host/ad_service.dart';
export 'src/host/profile_store.dart';
export 'src/host/routes.dart';
export 'src/host/services.dart';
export 'src/ui/game_over_panel.dart';
export 'src/ui/game_screen.dart';
export 'src/ui/home_hero.dart';
export 'src/ui/hud_widgets.dart';
export 'src/ui/share_card.dart';
export 'src/ui/test_ids.dart';
export 'src/ui/theme_fade.dart';
export 'src/ui/tip_card.dart';
export 'src/ui/widgets.dart';
export 'src/game/rules/blockfall_versus.dart';
export 'src/ui/versus_screen.dart';
