import 'package:flutter/material.dart';
import 'package:game_core/kit/keys/keys.dart';

/// One choice of a [TvMenu].
class TvItem {
  const TvItem({
    required this.key,
    required this.label,
    required this.onSelect,
    this.detail,
  });
  final Key key;
  final String label;
  final String? detail;
  final VoidCallback onSelect;
}

/// A title and a list or grid of big buttons: arrows move, Select presses, Back calls [onBack].
class TvMenu extends StatefulWidget {
  const TvMenu({
    super.key,
    required this.title,
    required this.items,
    required this.onBack,
    this.columns = 1,
    this.header,
    this.footer,
    this.background = const Color(0xFF1B1446),
  });

  final String title;
  final List<TvItem> items;
  final VoidCallback onBack;
  final int columns;
  final Widget? header;
  final String? footer;
  final Color background;

  @override
  State<TvMenu> createState() => _TvMenuState();
}

class _TvMenuState extends State<TvMenu> {
  int _selected = 0;
  final Map<int, GlobalKey> _spots = {};

  void _move(int to) {
    if (to < 0 || to >= widget.items.length) return;
    setState(() => _selected = to);
    final spot = _spots[to]?.currentContext;
    if (spot != null) {
      Scrollable.ensureVisible(
        spot,
        alignment: 0.5,
        duration: const Duration(milliseconds: 120),
      );
    }
  }

  void _onKey(GameInput i) {
    final n = widget.items.length;
    switch (i.action) {
      case GameAction.left:
        _move(_selected - 1);
      case GameAction.right:
        _move(_selected + 1);
      case GameAction.up:
        _move(_selected - widget.columns);
      case GameAction.down:
        // From the row above a short last row, land on its last button.
        final below = _selected + widget.columns;
        final lastRow = (n - 1) ~/ widget.columns;
        _move(
          below < n || _selected ~/ widget.columns == lastRow ? below : n - 1,
        );
      case GameAction.action:
        if (!i.repeat) widget.items[_selected].onSelect();
      case GameAction.exit:
        if (!i.repeat) widget.onBack();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.columns == 1 ? 360.0 : 860.0 / widget.columns;
    return Scaffold(
      backgroundColor: widget.background,
      body: GameKeyboard(
        onInput: _onKey,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 27),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: [
                Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: widget.columns == 1 ? 56 : 40,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                if (widget.header != null) widget.header!,
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (var i = 0; i < widget.items.length; i++)
                      KeyedSubtree(
                        key: _spots.putIfAbsent(i, GlobalKey.new),
                        child: TvButton(
                          key: widget.items[i].key,
                          label: widget.items[i].label,
                          detail: widget.items[i].detail,
                          width: width - 12,
                          selected: i == _selected,
                          onPressed: widget.items[i].onSelect,
                        ),
                      ),
                  ],
                ),
                if (widget.footer != null)
                  Text(
                    widget.footer!,
                    style: const TextStyle(fontSize: 16, color: Colors.white70),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TvButton extends StatelessWidget {
  const TvButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.detail,
    this.width = 348,
  });
  final String label;
  final String? detail;
  final bool selected;
  final VoidCallback onPressed;
  final double width;

  @override
  Widget build(BuildContext context) {
    final color = selected ? const Color(0xFF1B1446) : Colors.white;
    return GestureDetector(
      onTap: onPressed,
      child: Semantics(
        button: true,
        selected: selected,
        child: Container(
          width: width,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFD9C6FF) : const Color(0x33FFFFFF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? Colors.white : Colors.transparent,
              width: 4,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              if (detail != null)
                Text(
                  detail!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: color),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
