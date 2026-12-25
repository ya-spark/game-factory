import 'package:flutter/material.dart';

import 'shell_types.dart';

/// The home screen: title and hero, stat chips, Play (with Resume or New game), the menu grid,
/// the round icon buttons at the top right, the tip of the day and the banner.
class PhoneHomePage extends StatefulWidget {
  const PhoneHomePage({
    super.key,
    required this.listenable,
    required this.background,
    required this.layout,
    required this.hero,
    required this.title,
    required this.chips,
    required this.playButton,
    required this.grid,
    required this.iconButtons,
    required this.maybeShowTip,
    required this.onResumed,
    required this.hasSavedGame,
    required this.discardSavedGame,
    required this.openPlay,
    this.banner,
    this.bannerInBottomBar = false,
    this.chipRunSpacing = 8,
    this.tipOnResume = true,
  });

  /// The profile: the page rebuilds when it changes.
  final Listenable listenable;
  final Wrap1 background;

  /// Hero height and gap for the available height.
  final (double, double) Function(double available) layout;
  final Widget Function(double height) hero;
  final WidgetBuilder title;
  final List<Widget> Function() chips;
  final Widget Function(VoidCallback onPlay) playButton;
  final Widget Function() grid;
  final List<Widget> Function(BuildContext context) iconButtons;

  /// Shows the tip of the day if it is due; [isHomeOnTop] says whether Home is still the page on top.
  final Future<void> Function(BuildContext context, bool Function() isHomeOnTop)
  maybeShowTip;
  final VoidCallback onResumed;
  final bool Function() hasSavedGame;
  final Future<void> Function() discardSavedGame;
  final VoidCallback openPlay;

  /// The banner, under the menu or in the bottom bar. Null for no banner.
  final Widget? Function()? banner;
  final bool bannerInBottomBar;
  final double chipRunSpacing;
  final bool tipOnResume;

  static const resumeDialogKey = Key('home.resume.dialog');
  static const resumeGameKey = Key('home.resume.resume');
  static const resumeNewGameKey = Key('home.resume.new');

  @override
  State<PhoneHomePage> createState() => _PhoneHomePageState();
}

class _PhoneHomePageState extends State<PhoneHomePage>
    with WidgetsBindingObserver {
  bool _tipBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _tip());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.onResumed();
      if (widget.tipOnResume) _tip();
    }
  }

  bool _isOnTop() => mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  /// Never queued: when something blocks the tip, the next Home visit tries again.
  Future<void> _tip() async {
    if (_tipBusy || !mounted) return;
    _tipBusy = true;
    try {
      await widget.maybeShowTip(context, _isOnTop);
    } finally {
      _tipBusy = false;
    }
  }

  /// Play: with an unfinished game saved, ask Resume or New game first.
  Future<void> _play() async {
    if (widget.hasSavedGame()) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: PhoneHomePage.resumeDialogKey,
          title: const Text('Unfinished game'),
          content: const Text('Resume it, or start a new game?'),
          actions: [
            TextButton(
              key: PhoneHomePage.resumeNewGameKey,
              onPressed: () => Navigator.pop(ctx, 'new'),
              child: const Text('New game'),
            ),
            FilledButton(
              key: PhoneHomePage.resumeGameKey,
              onPressed: () => Navigator.pop(ctx, 'resume'),
              child: const Text('Resume'),
            ),
          ],
        ),
      );
      if (choice == null) return;
      if (choice == 'new') await widget.discardSavedGame();
    }
    if (mounted) widget.openPlay();
  }

  @override
  Widget build(BuildContext context) {
    final bottomBanner = widget.bannerInBottomBar
        ? widget.banner?.call()
        : null;
    return Scaffold(
      bottomNavigationBar: bottomBanner == null
          ? null
          : SafeArea(child: bottomBanner),
      body: ListenableBuilder(
        listenable: widget.listenable,
        builder: (context, _) => widget.background(
          Stack(
            children: [
              SafeArea(
                child: Column(
                  children: [
                    Expanded(child: _menu(context)),
                    if (!widget.bannerInBottomBar) ?widget.banner?.call(),
                  ],
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: widget.iconButtons(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final (heroH, gap) = widget.layout(box.maxHeight);
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: gap,
            children: [
              widget.hero(heroH),
              widget.title(context),
              Wrap(
                spacing: 8,
                runSpacing: widget.chipRunSpacing,
                alignment: WrapAlignment.center,
                children: widget.chips(),
              ),
              const SizedBox(height: 8),
              widget.playButton(_play),
              widget.grid(),
            ],
          ),
        ),
      );
    },
  );
}
