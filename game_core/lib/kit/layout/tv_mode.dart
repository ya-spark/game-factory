import 'package:flutter/widgets.dart';

import '../remote/remote_control.dart';

/// Marks everything below as shown on a television: played with a remote (arrows, Select, Back and Play/Pause), seen
/// from a sofa, landscape, laid out at 960x540. A TV container puts it above its app; a game asks [TvMode.of] to
/// choose its TV layout. No letters or touch can be relied on. A container that sets [RemoteControl.on] is on a TV too.
class TvMode extends InheritedWidget {
  const TvMode({super.key, required super.child});

  static bool of(BuildContext context) =>
      RemoteControl.on ||
      context.getInheritedWidgetOfExactType<TvMode>() != null;

  @override
  bool updateShouldNotify(TvMode old) => false;
}
