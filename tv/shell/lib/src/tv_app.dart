import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:game_core/kit/layout/tv_mode.dart';

/// A TV reports 1920x1080 at scale 1, which makes phone-sized text tiny from a sofa. Everything is laid out at 960x540
/// and drawn larger; shapes and text stay sharp.
const Size tvLayoutSize = Size(960, 540);

/// The app every TV container runs: dark theme, TV scaling and [TvMode] above the games.
class TvApp extends StatelessWidget {
  const TvApp({
    super.key,
    required this.title,
    required this.home,
    this.seed = const Color(0xFFB896FF),
    this.routes = const {},
  });

  final String title;
  final Widget home;
  final Color seed;
  final Map<String, WidgetBuilder> routes;

  @override
  Widget build(BuildContext context) => TvMode(
    child: MaterialApp(
      title: title,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),
      // Android TV sends the Select button as its own key; the games know it as Enter.
      shortcuts: {
        ...WidgetsApp.defaultShortcuts,
        const SingleActivator(LogicalKeyboardKey.select):
            const ActivateIntent(),
      },
      builder: (context, child) => TvScale(child: child!),
      routes: routes,
      home: home,
    ),
  );
}

class TvScale extends StatelessWidget {
  const TvScale({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black,
    child: FittedBox(
      child: SizedBox.fromSize(
        size: tvLayoutSize,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(size: tvLayoutSize),
          child: child,
        ),
      ),
    ),
  );
}
