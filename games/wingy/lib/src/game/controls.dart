import 'package:game_core/kit/layout/controls_help.dart';

/// How Wingy is played on each kind of device (shown by the Controls button).
const List<ControlHelp> wingyControls = [
  ControlHelp('Flap', remote: 'Select or Up', keys: 'Enter or ↑', touch: 'Tap'),
  ControlHelp(
    'Dash (when charged)',
    remote: 'Down',
    keys: '↓',
    touch: 'The dash button',
  ),
  ControlHelp(
    'Pause',
    remote: 'Back or Play/Pause',
    keys: 'Space or Esc',
    touch: 'The pause button',
  ),
];
