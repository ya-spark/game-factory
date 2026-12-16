import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// One filled shape of a flat vector picture (path data uses M L H V C Z only).
class SvgShape {
  const SvgShape(
    this.d,
    this.color, {
    this.rot,
    this.rx,
    this.ry,
    this.evenOdd = false,
    this.grad,
  });
  final String d;
  final int color;
  final double? rot;
  final double? rx;
  final double? ry;
  final bool evenOdd;
  final SvgGrad? grad;
}

class SvgGrad {
  const SvgGrad(this.x1, this.y1, this.x2, this.y2, this.colors, this.stops);
  final double x1, y1, x2, y2;
  final List<int> colors;
  final List<double> stops;
}

/// A picture: its size and its shapes, drawn in order. Parsed once, then cached.
class SvgDoc {
  const SvgDoc(this.w, this.h, this.shapes);
  final double w, h;
  final List<SvgShape> shapes;
}

final Map<String, List<Path>> _cache = {};

Path _parse(String d, bool evenOdd) {
  final p = Path()
    ..fillType = evenOdd ? PathFillType.evenOdd : PathFillType.nonZero;
  final tok = RegExp(r'[MLHVCZ]|-?\d*\.?\d+').allMatches(d).map((m) => m[0]!);
  final it = tok.iterator;
  double n() {
    it.moveNext();
    return double.parse(it.current);
  }

  var x = 0.0, y = 0.0;
  String? cmd;
  while (true) {
    if (!it.moveNext()) break;
    final t = it.current;
    if (RegExp(r'[MLHVCZ]').hasMatch(t)) {
      cmd = t;
      if (cmd == 'Z') {
        p.close();
        continue;
      }
      it.moveNext();
    }
    final v = double.parse(it.current);
    switch (cmd) {
      case 'M':
        x = v;
        y = n();
        p.moveTo(x, y);
        cmd = 'L';
      case 'L':
        x = v;
        y = n();
        p.lineTo(x, y);
      case 'H':
        x = v;
        p.lineTo(x, y);
      case 'V':
        y = v;
        p.lineTo(x, y);
      case 'C':
        final x1 = v, y1 = n(), x2 = n(), y2 = n();
        x = n();
        y = n();
        p.cubicTo(x1, y1, x2, y2, x, y);
    }
  }
  return p;
}

/// Draws an [SvgDoc] scaled into the box, keeping its proportions ([cover] fills the box and crops).
class SvgPainter extends CustomPainter {
  SvgPainter(this.name, this.doc, {this.cover = false, this.alpha = 1});
  final String name;
  final SvgDoc doc;
  final bool cover;
  final double alpha;

  @override
  void paint(Canvas c, Size s) {
    final k = cover
        ? (s.width / doc.w > s.height / doc.h
              ? s.width / doc.w
              : s.height / doc.h)
        : (s.width / doc.w < s.height / doc.h
              ? s.width / doc.w
              : s.height / doc.h);
    c.save();
    if (cover) c.clipRect(Offset.zero & s);
    c.translate((s.width - doc.w * k) / 2, (s.height - doc.h * k) / 2);
    c.scale(k);
    final paths = _cache.putIfAbsent(
      name,
      () => [for (final sh in doc.shapes) _parse(sh.d, sh.evenOdd)],
    );
    final paint = Paint()..isAntiAlias = true;
    for (var i = 0; i < doc.shapes.length; i++) {
      final sh = doc.shapes[i];
      paint.shader = null;
      paint.color = Color(sh.color).withValues(alpha: alpha);
      final g = sh.grad;
      if (g != null) {
        paint.shader = _line(g);
      }
      if (sh.rot != null) {
        c.save();
        c.translate(sh.rx!, sh.ry!);
        c.rotate(sh.rot! * 3.141592653589793 / 180);
        c.translate(-sh.rx!, -sh.ry!);
        c.drawPath(paths[i], paint);
        c.restore();
      } else {
        c.drawPath(paths[i], paint);
      }
    }
    c.restore();
  }

  ui.Shader _line(SvgGrad g) => ui.Gradient.linear(
    Offset(g.x1, g.y1),
    Offset(g.x2, g.y2),
    [for (final v in g.colors) Color(v)],
    g.stops,
  );

  @override
  bool shouldRepaint(SvgPainter o) =>
      o.name != name || o.cover != cover || o.alpha != alpha;
}

/// A widget for one named picture of [sortSvg].
class SvgArt extends StatelessWidget {
  const SvgArt(this.name, this.doc, {super.key, this.cover = false});
  final String name;
  final SvgDoc doc;
  final bool cover;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: SvgPainter(name, doc, cover: cover),
    size: Size.infinite,
  );
}
