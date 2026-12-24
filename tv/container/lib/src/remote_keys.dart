import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:game_core/kit/kit.dart';

/// Turns the keys of a TV remote (and a game controller) into the two keys the games know: OK is Enter, Back is
/// Escape. The arrows are arrows already.
///
/// Back always means one step back: the game or screen gets Escape first (a game opens its pause menu); when nobody
/// uses it the top page closes; on the first page the app closes.
class RemoteKeys with WidgetsBindingObserver {
  RemoteKeys(this.navigator, {this.onExit = SystemNavigator.pop});

  final GlobalKey<NavigatorState> navigator;

  /// Back on the first page.
  final Future<void> Function() onExit;

  static final Set<LogicalKeyboardKey> okKeys = {
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.gameButtonA,
    LogicalKeyboardKey.numpadEnter,
  };

  /// Play/pause pauses, which is what Back does in a game.
  static final Set<LogicalKeyboardKey> backKeys = {
    LogicalKeyboardKey.goBack,
    LogicalKeyboardKey.browserBack,
    LogicalKeyboardKey.gameButtonB,
    LogicalKeyboardKey.gameButtonStart,
    LogicalKeyboardKey.mediaPlayPause,
    LogicalKeyboardKey.mediaPlay,
    LogicalKeyboardKey.mediaPause,
    LogicalKeyboardKey.contextMenu,
  };

  void attach() {
    RemoteControl.on = true;
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
    WidgetsBinding.instance.addObserver(this);
  }

  void detach() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    WidgetsBinding.instance.removeObserver(this);
  }

  /// Android can also send Back as a "pop route" call instead of a key. One press sends one of the two, never both: the
  /// key is always used up in [_onKey].
  @override
  Future<bool> didPopRoute() async {
    back();
    return true;
  }

  KeyEventResult _onKey(KeyEvent event) {
    final k = event.logicalKey;
    if (okKeys.contains(k)) {
      _send(event, PhysicalKeyboardKey.enter, LogicalKeyboardKey.enter);
      return KeyEventResult.handled;
    }
    if (backKeys.contains(k)) {
      if (event is KeyDownEvent) back(timeStamp: event.timeStamp);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      back(timeStamp: event.timeStamp);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// One press of Back.
  void back({Duration timeStamp = Duration.zero}) {
    const p = PhysicalKeyboardKey.escape, l = LogicalKeyboardKey.escape;
    final used = _dispatch(
      KeyDownEvent(physicalKey: p, logicalKey: l, timeStamp: timeStamp),
    );
    _dispatch(KeyUpEvent(physicalKey: p, logicalKey: l, timeStamp: timeStamp));
    if (used) return;
    final nav = navigator.currentState;
    if (nav == null) return;
    if (nav.canPop()) {
      nav.maybePop();
    } else {
      onExit();
    }
  }

  void _send(KeyEvent e, PhysicalKeyboardKey p, LogicalKeyboardKey l) {
    _dispatch(switch (e) {
      KeyUpEvent() => KeyUpEvent(
        physicalKey: p,
        logicalKey: l,
        timeStamp: e.timeStamp,
      ),
      KeyRepeatEvent() => KeyRepeatEvent(
        physicalKey: p,
        logicalKey: l,
        timeStamp: e.timeStamp,
      ),
      _ => KeyDownEvent(physicalKey: p, logicalKey: l, timeStamp: e.timeStamp),
    });
  }

  /// Gives [e] to the focused widget and then to the ones around it, as Flutter does with a real key. True when used.
  static bool _dispatch(KeyEvent e) {
    final f = FocusManager.instance.primaryFocus;
    if (f == null) return false;
    for (final n in [f, ...f.ancestors]) {
      switch (n.onKeyEvent?.call(n, e)) {
        case KeyEventResult.handled:
          return true;
        case KeyEventResult.skipRemainingHandlers:
          return false;
        case KeyEventResult.ignored || null:
      }
    }
    return false;
  }
}
