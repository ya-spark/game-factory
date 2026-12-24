import 'package:game_core/kit/layout/controls_help.dart';

/// How Block Puzzle is played on each kind of device (shown by the Controls button).
const List<ControlHelp> blockPuzzleControls = [
  ControlHelp(
    'Choose a piece',
    remote: 'Arrows, then Select',
    keys: '1, 2, 3',
    touch: 'Press a piece',
  ),
  ControlHelp(
    'Move it',
    remote: 'Arrows',
    keys: 'Arrows or W A S D',
    touch: 'Drag it onto the board',
  ),
  ControlHelp('Place it', remote: 'Select', keys: 'Enter', touch: 'Let go'),
  ControlHelp('Put it down', remote: 'Back'),
  ControlHelp(
    'Boosts',
    remote: 'Back with no piece in hand',
    keys: '4 to 8',
    touch: 'Tap a boost',
  ),
  ControlHelp(
    'Pause',
    remote: 'Back with no piece in hand',
    keys: 'Space or Esc',
    touch: 'The back button',
  ),
];
