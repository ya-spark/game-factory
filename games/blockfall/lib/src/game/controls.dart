import 'package:game_core/kit/layout/controls_help.dart';

/// How Block Fall is played on each kind of device (shown by the Controls button).
const List<ControlHelp> blockfallControls = [
  ControlHelp(
    'Move',
    remote: 'Left / Right',
    keys: '← → or A D',
    touch: 'Drag sideways',
  ),
  ControlHelp('Rotate', remote: 'Up', keys: '↑ or W', touch: 'Tap the board'),
  ControlHelp(
    'Fall faster',
    remote: 'Down (hold)',
    keys: '↓ or S (hold)',
    touch: 'Drag down',
  ),
  ControlHelp('Drop', remote: 'Select', keys: 'Enter', touch: 'Flick down'),
  ControlHelp(
    'Hold a piece',
    remote: 'Back, then Hold piece',
    keys: 'Q',
    touch: 'Tap the HOLD box',
  ),
  ControlHelp(
    'Power-ups',
    remote: 'Back, then choose one',
    keys: '1, 2, 3',
    touch: 'Tap a power-up',
  ),
  ControlHelp(
    'Pause',
    remote: 'Back or Play/Pause',
    keys: 'Space or Esc',
    touch: 'The pause button',
  ),
];
