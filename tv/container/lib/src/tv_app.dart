import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:game_core/host/game_host.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/profile/profile_store.dart';
import '../core/services.dart';
import 'focus_ring.dart';
import 'remote_keys.dart';
import 'tv_config.dart';
import 'tv_content.dart';
import 'tv_host.dart';
import 'tv_screens.dart';
import 'tv_speech.dart';

/// The `main` of every TV app.
Future<void> runTvApp(TvAppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final prefs = await SharedPreferences.getInstance();
  runApp(
    TvApp(
      config: config,
      services: Services(
        profile: ProfileStore(prefs),
        speech: DeviceTvSpeech(),
      ),
    ),
  );
}

class TvApp extends StatefulWidget {
  const TvApp({
    super.key,
    required this.config,
    required this.services,
    this.content,
    this.onExit = SystemNavigator.pop,
  });

  final TvAppConfig config;
  final Services services;

  /// The bundled questions; tests pass their own.
  final TvContent? content;

  /// Back on the first page.
  final Future<void> Function() onExit;

  /// The edge some TVs cut off.
  static const overscan = EdgeInsets.symmetric(horizontal: 24, vertical: 14);

  @override
  State<TvApp> createState() => _TvAppState();
}

class _TvAppState extends State<TvApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final _keys = RemoteKeys(_navigator, onExit: () => widget.onExit());
  late final _content = widget.content ?? TvContent();

  @override
  void initState() {
    super.initState();
    _keys.attach();
  }

  @override
  void dispose() {
    _keys.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ServicesScope(
    services: widget.services,
    child: GameHostScope(
      host: const TvGameHost(),
      child: MaterialApp(
        navigatorKey: _navigator,
        title: widget.config.title,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: widget.config.seed,
            brightness: Brightness.dark,
          ),
        ),
        builder: (context, child) => WithProfile(
          builder: (context, p) {
            final m = MediaQuery.of(context);
            return MediaQuery(
              data: m.copyWith(
                padding: TvApp.overscan,
                viewPadding: TvApp.overscan,
                disableAnimations: m.disableAnimations || p.data.reduceMotion,
                textScaler: m.textScaler.clamp(maxScaleFactor: 1.15),
              ),
              child: FocusRing(child: child!),
            );
          },
        ),
        home: TvHome(config: widget.config, content: _content),
      ),
    ),
  );
}
