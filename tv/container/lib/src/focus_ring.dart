import 'package:flutter/material.dart';

/// Draws a bright ring around the focused button, above everything, in every game and menu alike. From the sofa it must
/// be clear at once where OK would press; Flutter's own focus tint is too faint for that.
class FocusRing extends StatefulWidget {
  const FocusRing({super.key, required this.child});
  final Widget child;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  final ValueNotifier<Rect?> _rect = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_afterFrame);
    _follow();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_afterFrame);
    _rect.dispose();
    super.dispose();
  }

  void _afterFrame() => WidgetsBinding.instance.ensureVisualUpdate();

  /// Looks again after every frame that is drawn anyway, so the ring stays on a button that moves or scrolls.
  void _follow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _rect.value = _focused();
      _follow();
    });
  }

  /// The focused button, or null when the focus is on something that is not one (a game's play area, a page).
  Rect? _focused() {
    final f = FocusManager.instance.primaryFocus;
    final c = f?.context;
    if (f == null || f is FocusScopeNode || c == null || !c.mounted) {
      return null;
    }
    final box = c.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final r = f.rect;
    final screen = MediaQuery.sizeOf(context);
    if (r.isEmpty || !r.isFinite) return null;
    // The key listener of a game stands around its buttons and play area: no ring around that.
    if (f.descendants.isNotEmpty) return null;
    if (r.width * r.height > screen.width * screen.height * 0.5) return null;
    return r;
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            key: const Key('tv.focus.ring'),
            painter: _RingPainter(_rect),
          ),
        ),
      ),
    ],
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.rect) : super(repaint: rect);
  final ValueNotifier<Rect?> rect;

  @override
  void paint(Canvas canvas, Size size) {
    final r = rect.value;
    if (r == null) return;
    final shape = RRect.fromRectAndRadius(
      r.inflate(5),
      Radius.circular((r.shortestSide / 2).clamp(8, 20)),
    );
    final p = Paint()..style = PaintingStyle.stroke;
    // Dark under light: the ring shows on a bright and on a dark game.
    canvas.drawRRect(
      shape,
      p
        ..strokeWidth = 8
        ..color = const Color(0xCC000000),
    );
    canvas.drawRRect(
      shape,
      p
        ..strokeWidth = 4
        ..color = const Color(0xFFFFE14D),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.rect != rect;
}
