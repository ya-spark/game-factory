import 'package:flutter/material.dart';
import 'package:game_core/kit/kit.dart';

/// The picture of a game or subject; its first letter when there is none.
class TvArt extends StatelessWidget {
  const TvArt(this.id, {super.key, required this.label});
  final String id;
  final String label;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: Image.asset(
      'assets/art/$id.png',
      package: 'tv_container',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (context, _, _) => ColoredBox(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Center(
          child: Text(
            label.isEmpty ? '?' : label[0],
            style: Theme.of(context).textTheme.displaySmall,
          ),
        ),
      ),
    ),
  );
}

/// A page of the TV menus: a title line, then the content. Everything keeps away from the edges, which some TVs cut
/// off (the app adds that border to the safe area).
class TvPage extends StatelessWidget {
  const TvPage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.child,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(c.primary.withValues(alpha: 0.28), c.surface),
              c.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: RemoteButtons(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 6),
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (subtitle != null)
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: c.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      ...actions,
                    ],
                  ),
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A big button of the menus. It grows a little while it has the focus.
class TvTile extends StatefulWidget {
  const TvTile({
    super.key,
    required this.label,
    required this.onPress,
    this.art,
    this.icon,
    this.note,
    this.progress,
    this.compact = false,
  });

  final String label;
  final VoidCallback onPress;

  /// The id of a picture ([TvArt]).
  final String? art;
  final IconData? icon;
  final String? note;

  /// 0 to 1: a thin bar along the bottom.
  final double? progress;

  /// Picture beside the text instead of above it.
  final bool compact;

  @override
  State<TvTile> createState() => _TvTileState();
}

class _TvTileState extends State<TvTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final w = widget;
    final picture = w.art != null
        ? AspectRatio(aspectRatio: 1, child: TvArt(w.art!, label: w.label))
        : w.icon != null
        ? Icon(w.icon, size: w.compact ? 30 : 64, color: c.primary)
        : null;
    final label = Text(
      w.label,
      maxLines: w.compact ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: w.compact ? TextAlign.start : TextAlign.center,
      style:
          (w.compact ? theme.textTheme.titleMedium : theme.textTheme.titleLarge)
              ?.copyWith(fontWeight: FontWeight.w700),
    );
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: w.compact
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        // A long name under a picture gets smaller, not cut.
        w.compact ? label : FittedBox(fit: BoxFit.scaleDown, child: label),
        if (w.note != null)
          Text(
            w.note!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: c.onSurfaceVariant,
            ),
          ),
      ],
    );
    return AnimatedScale(
      scale: _focused ? 1.04 : 1,
      duration: reduceMotionOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 120),
      child: Material(
        color: _focused ? c.primaryContainer : c.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: w.onPress,
          onFocusChange: (f) => setState(() => _focused = f),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: w.compact
                    ? Row(
                        spacing: 14,
                        children: [
                          ?picture,
                          Expanded(child: text),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 8,
                        children: [
                          if (picture != null) Expanded(child: picture),
                          text,
                        ],
                      ),
              ),
              if (w.progress != null)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: LinearProgressIndicator(
                    value: w.progress,
                    minHeight: 5,
                    backgroundColor: Colors.transparent,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tiles in rows; the page scrolls to the focused one.
class TvGrid extends StatelessWidget {
  const TvGrid({
    super.key,
    required this.children,
    this.columns = 5,
    this.height = 190,
  });

  final List<Widget> children;
  final int columns;
  final double height;

  // Not a lazy grid: the arrows can only reach tiles that exist.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 16.0, side = 24.0;
      final w = (box.maxWidth - 2 * side - gap * (columns - 1)) / columns;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(side, 10, side, 24),
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final c in children)
              SizedBox(width: w, height: height, child: c),
          ],
        ),
      );
    },
  );
}

/// A round-cornered button for the title line.
class TvAction extends StatelessWidget {
  const TvAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPress,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPress,
    icon: Icon(icon),
    label: Text(label),
    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
  );
}
