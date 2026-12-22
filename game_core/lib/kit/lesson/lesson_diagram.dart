// ignore_for_file: curly_braces_in_flow_control_structures
/// Flat lesson diagrams drawn in code (no image files, no living beings). One widget picks the
/// painter by `kind`; bad data draws nothing. Data rules: `engine/content/lesson_validator.dart`.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/content/lesson.dart';
import '../../engine/content/lesson_validator.dart' show lessonPrimeFactors;

/// The five colour roles of a diagram, taken from the theme so light and dark both work.
class LessonInk {
  const LessonInk({
    required this.ink,
    required this.fill,
    required this.accent,
    required this.highlight,
    required this.guide,
  });
  final Color ink;
  final Color fill;
  final Color accent;
  final Color highlight;
  final Color guide;

  factory LessonInk.of(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return LessonInk(
      ink: s.onSurface,
      fill: s.surfaceContainerHighest,
      accent: s.primary,
      highlight: s.tertiary,
      guide: s.outline,
    );
  }
}

/// Draws one [LessonDiagram]. Fills the space it is given; the caller sets the height.
class LessonDiagramView extends StatelessWidget {
  const LessonDiagramView(this.diagram, {super.key, this.minLabel = 12});
  final LessonDiagram diagram;
  final double minLabel;

  @override
  Widget build(BuildContext context) {
    final ink = LessonInk.of(context);
    return Semantics(
      image: true,
      label: diagram.alt,
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: LessonDiagramPainter(
            diagram.kind,
            diagram.data,
            ink,
            minLabel,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class LessonDiagramPainter extends CustomPainter {
  LessonDiagramPainter(this.kind, this.data, this.ink, [this.minLabel = 12]);
  final String kind;
  final Map<String, dynamic> data;
  final LessonInk ink;
  final double minLabel;

  /// True when the last paint threw (bad data): nothing is drawn then.
  bool failed = false;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 40) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    try {
      final p = _P(canvas, size, ink, minLabel);
      switch (kind) {
        case 'number_line':
          _numberLine(p, data);
        case 'fraction_bar':
          _fractionBar(p, data);
        case 'grid_array':
          _gridArray(p, data);
        case 'shape_dims':
          _shapeDims(p, data);
        case 'angle':
          _angle(p, data);
        case 'bar_chart':
          _barChart(p, data);
        case 'ratio_blocks':
          _ratioBlocks(p, data);
        case 'fraction_circle':
          _fractionCircle(p, data);
        case 'pie_chart':
          _pieChart(p, data);
        case 'dot_plot':
          _dotPlot(p, data);
        case 'balance':
          _balance(p, data);
        case 'tile_pattern':
          _tilePattern(p, data);
        case 'factor_tree':
          _factorTree(p, data);
        case 'coord_plane':
          _coordPlane(p, data);
        case 'coins_notes':
          _coinsNotes(p, data);
        case 'price_compare':
          _priceCompare(p, data);
        case 'spinner_dice':
          _spinnerDice(p, data);
        case 'probability_bar':
          _probabilityBar(p, data);
        case 'clock_face':
          _clockFace(p, data);
        case 'rate_table':
          _rateTable(p, data);
        case 'data_table':
          _dataTable(p, data);
      }
    } catch (_) {
      failed = true;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LessonDiagramPainter old) =>
      old.kind != kind ||
      old.data != data ||
      old.ink.accent != ink.accent ||
      old.ink.ink != ink.ink;
}

class _P {
  _P(this.c, this.size, this.ink, this.minLabel);
  final Canvas c;
  final Size size;
  final LessonInk ink;
  final double minLabel;

  double get w => size.width;
  double get h => size.height;

  Paint fill(Color col) => Paint()..color = col;
  Paint line(Color col, double wd) => Paint()
    ..color = col
    ..style = PaintingStyle.stroke
    ..strokeWidth = wd
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  double get fs => math.max(minLabel, math.min(16, w / 22));

  /// Text anchored at [at]: ax, ay in 0..1 say which point of the text box sits on [at].
  Size text(
    String s,
    Offset at, {
    double ax = .5,
    double ay = .5,
    Color? color,
    double? size,
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: color ?? ink.ink,
          fontSize: size ?? fs,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: w);
    tp.paint(c, Offset(at.dx - tp.width * ax, at.dy - tp.height * ay));
    return tp.size;
  }

  void dashed(Offset a, Offset b, Paint p, {double dash = 6, double gap = 4}) {
    final len = (b - a).distance;
    if (len == 0) return;
    final d = (b - a) / len;
    for (double t = 0; t < len; t += dash + gap) {
      c.drawLine(a + d * t, a + d * math.min(t + dash, len), p);
    }
  }

  /// Diagonal (or crossed) lines inside any [path], for a part that is shaded: a pattern as well as a colour.
  void hatchPath(
    Path path,
    Color col, {
    bool back = false,
    bool cross = false,
  }) {
    final r = path.getBounds();
    c.save();
    c.clipPath(path);
    final pn = line(col, 1.5);
    for (double x = r.left - r.height; x < r.right + r.height; x += 7) {
      if (!back || cross)
        c.drawLine(Offset(x, r.bottom), Offset(x + r.height, r.top), pn);
      if (back || cross)
        c.drawLine(Offset(x, r.top), Offset(x + r.height, r.bottom), pn);
    }
    c.restore();
  }

  /// Fill colour for the i-th part of a chart: the palette cycles, and every part is also labelled.
  Color part(int i) => [
    ink.accent.withValues(alpha: .8),
    ink.highlight.withValues(alpha: .8),
    ink.guide.withValues(alpha: .55),
    ink.accent.withValues(alpha: .4),
    ink.highlight.withValues(alpha: .4),
    ink.fill,
  ][i % 6];

  /// The pattern that goes with [part]: diagonal, the other diagonal, crossed, or none.
  void partPattern(Path path, int i) {
    final col = ink.ink.withValues(alpha: .16);
    switch (i % 4) {
      case 0:
        hatchPath(path, col);
      case 1:
        hatchPath(path, col, back: true);
      case 2:
        hatchPath(path, col, cross: true);
    }
  }

  void hatch(Rect r, Color col) {
    c.save();
    c.clipRect(r);
    final p = line(col, 1.5);
    for (double x = r.left - r.height; x < r.right; x += 7) {
      c.drawLine(Offset(x, r.bottom), Offset(x + r.height, r.top), p);
    }
    c.restore();
  }
}

num _n(Object? o) => o is num ? o : throw const FormatException('number');
String _s(Object? o) => o == null ? '' : '$o';
String _fmt(num n) {
  final t = n.toDouble();
  final s = t == t.roundToDouble() ? t.round().toString() : t.toString();
  return s.replaceFirst('-', '−');
}

void _numberLine(_P p, Map d) {
  final mn = _n(d['min']).toDouble(),
      mx = _n(d['max']).toDouble(),
      st = _n(d['step']).toDouble();
  if (mn >= mx || st <= 0) return;
  const pad = 28.0;
  final y = p.h * .62;
  double x(num v) => pad + (v - mn) / (mx - mn) * (p.w - 2 * pad);
  p.c.drawLine(
    Offset(pad - 10, y),
    Offset(p.w - pad + 10, y),
    p.line(p.ink.ink, 2.5),
  );
  final count = ((mx - mn) / st).round();
  final stride = math.max(1, ((p.fs * 2.4) / ((p.w - 2 * pad) / count)).ceil());
  // Labels count away from zero, so 0 is always one of them and never squeezed against a neighbour.
  final zeroIdx = (mn <= 0 && mx >= 0) ? ((0 - mn) / st).round() : 0;
  for (var i = 0; i <= count; i++) {
    final v = mn + i * st;
    final isZero = v.abs() < 1e-9;
    p.c.drawLine(
      Offset(x(v), y - (isZero ? 9 : 6)),
      Offset(x(v), y + (isZero ? 9 : 6)),
      p.line(p.ink.ink, isZero ? 3 : 1.5),
    );
    if ((i - zeroIdx) % stride == 0 || isZero) {
      p.text(
        _fmt(double.parse(v.toStringAsFixed(6))),
        Offset(x(v), y + 14),
        ay: 0,
        bold: isZero,
      );
    }
  }
  for (final j in (d['jumps'] as List?) ?? const []) {
    final a = x(_n(j['from'])), b = x(_n(j['to']));
    final lift = math.min(p.h * .34, 70.0);
    final path = Path()
      ..moveTo(a, y - 8)
      ..quadraticBezierTo((a + b) / 2, y - 8 - lift * 1.6, b, y - 8);
    p.c.drawPath(path, p.line(p.ink.highlight, 3));
    final dir = b > a ? 1.0 : -1.0;
    p.c.drawPath(
      Path()
        ..moveTo(b, y - 8)
        ..lineTo(b - dir * 9 - 2, y - 18)
        ..lineTo(b - dir * 9 + 4, y - 4)
        ..close(),
      p.fill(p.ink.highlight),
    );
    final lbl = _s(j['label']);
    if (lbl.isNotEmpty) {
      p.text(
        lbl,
        Offset((a + b) / 2, y - 8 - lift * .8 - 6),
        ay: 1,
        color: p.ink.highlight,
        bold: true,
      );
    }
  }
  for (final pt in (d['points'] as List?) ?? const []) {
    final v = pt is Map ? _n(pt['at']) : _n(pt);
    p.c.drawCircle(Offset(x(v), y), 8, p.fill(p.ink.accent));
    p.c.drawCircle(Offset(x(v), y), 8, p.line(p.ink.ink, 2));
    final lbl = pt is Map && pt['label'] != null ? _s(pt['label']) : _fmt(v);
    p.text(lbl, Offset(x(v), y - 16), ay: 1, color: p.ink.accent, bold: true);
  }
}

void _fractionBar(_P p, Map d) {
  final parts = _n(d['parts']).toInt(), shaded = _n(d['shaded']).toInt();
  if (parts < 2 || parts > 20 || shaded < 0 || shaded > parts) return;
  final bw = p.w - 40;
  final bh = math.min(p.h * .4, 76.0);
  final left = 20.0, top = (p.h - bh) / 2 - (d['label'] != null ? 10 : 0);
  final cw = bw / parts;
  for (var i = 0; i < parts; i++) {
    final r = Rect.fromLTWH(left + i * cw, top, cw, bh);
    p.c.drawRect(
      r,
      p.fill(i < shaded ? p.ink.accent.withValues(alpha: .85) : p.ink.fill),
    );
    if (i < shaded) p.hatch(r.deflate(1), p.ink.ink.withValues(alpha: .16));
    p.c.drawRect(r, p.line(p.ink.ink, 2));
  }
  final lbl = _s(d['label']);
  if (lbl.isNotEmpty) {
    p.text(lbl, Offset(p.w / 2, top + bh + 12), ay: 0, bold: true);
  }
}

void _gridArray(_P p, Map d) {
  final rows = _n(d['rows']).toInt(),
      cols = _n(d['cols']).toInt(),
      shaded = _n(d['shaded']).toInt();
  if (rows < 1 ||
      cols < 1 ||
      rows > 20 ||
      cols > 20 ||
      shaded < 0 ||
      shaded > rows * cols) {
    return;
  }
  final labels = d['labels'] as Map? ?? const {};
  final padL = labels['rows'] != null ? p.fs * 5.2 : 12.0;
  final padT = labels['cols'] != null ? p.fs * 1.8 : 10.0;
  final cell = math.min((p.w - padL - 12) / cols, (p.h - padT - 10) / rows);
  if (cell < 3) return;
  final gw = cell * cols, gh = cell * rows;
  final left = padL + (p.w - padL - 12 - gw) / 2,
      top = padT + (p.h - padT - 10 - gh) / 2;
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      final on = r * cols + c < shaded;
      final rc = Rect.fromLTWH(left + c * cell, top + r * cell, cell, cell);
      p.c.drawRect(
        rc,
        p.fill(on ? p.ink.accent.withValues(alpha: .85) : p.ink.fill),
      );
      if (on && cell > 9) {
        p.hatch(rc.deflate(.5), p.ink.ink.withValues(alpha: .14));
      }
      p.c.drawRect(rc, p.line(p.ink.guide, 1));
    }
  }
  p.c.drawRect(Rect.fromLTWH(left, top, gw, gh), p.line(p.ink.ink, 2));
  if (labels['cols'] != null) {
    p.text(
      _s(labels['cols']),
      Offset(left + gw / 2, top - 6),
      ay: 1,
      bold: true,
    );
  }
  if (labels['rows'] != null) {
    p.text(
      _s(labels['rows']),
      Offset(left - 8, top + gh / 2),
      ax: 1,
      bold: true,
    );
  }
}

void _shapeDims(_P p, Map d) {
  final shape = _s(d['shape']);
  final sides = (d['sides'] as List)
      .map((e) => e is num ? _fmt(e) : '$e')
      .toList();
  final sidesN = (d['sides'] as List)
      .map((e) => e is num ? e.toDouble() : null)
      .toList();
  final hRaw = d['height'];
  final area = d['showArea'] == true, peri = d['showPerimeter'] == true;
  final a = sidesN.isNotEmpty ? sidesN[0] : null;
  final b = sidesN.length > 1
      ? sidesN[1]
      : (hRaw is num ? hRaw.toDouble() : null);
  // Pick a box that keeps the proportions of the numbers when they are numbers.
  final maxW = p.w * .62, maxH = p.h * .5;
  double bw = maxW, bh = maxH;
  final wide = a ?? 3.0,
      tall =
          (shape == 'rectangle' ? b : (hRaw is num ? hRaw.toDouble() : b)) ??
          2.0;
  final ratio = wide / tall;
  if (maxW / maxH > ratio) {
    bw = maxH * ratio;
    bh = maxH;
  } else {
    bh = maxW / ratio;
    bw = maxW;
  }
  bw = bw.clamp(60.0, maxW);
  bh = bh.clamp(40.0, maxH);
  final left = (p.w - bw) / 2, top = (p.h - bh) / 2 - 6;
  final body = Path();
  Offset apex = Offset(left + bw / 2, top);
  switch (shape) {
    case 'rectangle':
      body.addRect(Rect.fromLTWH(left, top, bw, bh));
    case 'triangle':
      apex = Offset(left + bw * .62, top);
      body
        ..moveTo(left, top + bh)
        ..lineTo(left + bw, top + bh)
        ..lineTo(apex.dx, apex.dy)
        ..close();
    case 'parallelogram':
      final sk = bw * .22;
      body
        ..moveTo(left, top + bh)
        ..lineTo(left + bw - sk, top + bh)
        ..lineTo(left + bw, top)
        ..lineTo(left + sk, top)
        ..close();
      apex = Offset(left + sk, top);
    default:
      return;
  }
  p.c.drawPath(
    body,
    p.fill(area ? p.ink.accent.withValues(alpha: .35) : p.ink.fill),
  );
  p.c.drawPath(
    body,
    p.line(peri ? p.ink.highlight : p.ink.ink, peri ? 5 : 2.5),
  );
  // side labels: first side on the bottom, second on the right (or the slant)
  if (sides.isNotEmpty) {
    p.text(sides[0], Offset(left + bw / 2, top + bh + 10), ay: 0, bold: true);
  }
  if (sides.length > 1 && shape == 'rectangle') {
    p.text(sides[1], Offset(left + bw + 10, top + bh / 2), ax: 0, bold: true);
  }
  if (sides.length > 1 && shape == 'parallelogram') {
    p.text(
      sides[1],
      Offset(left + bw - bw * .11 + 8, top + bh / 2),
      ax: 0,
      bold: true,
    );
  }
  if (sides.length > 2 && shape == 'rectangle') {
    p.text(sides[2], Offset(left + bw / 2, top - 8), ay: 1, bold: true);
  }
  if (sides.length > 3 && shape == 'rectangle') {
    p.text(sides[3], Offset(left - 10, top + bh / 2), ax: 1, bold: true);
  }
  if (hRaw != null && shape != 'rectangle') {
    final hx = apex.dx;
    p.dashed(Offset(hx, top), Offset(hx, top + bh), p.line(p.ink.ink, 2));
    final sq = Path()
      ..moveTo(hx, top + bh - 10)
      ..lineTo(hx + (shape == 'triangle' ? 10 : 10), top + bh - 10)
      ..lineTo(hx + 10, top + bh);
    p.c.drawPath(sq, p.line(p.ink.ink, 1.5));
    p.text(
      hRaw is num ? _fmt(hRaw) : _s(hRaw),
      Offset(hx - 8, top + bh / 2),
      ax: 1,
      bold: true,
    );
  }
  if (area) {
    final text = (a != null && b != null)
        ? (shape == 'triangle'
              ? 'Area = ${_fmt(a)} × ${_fmt(b)} ÷ 2'
              : 'Area = ${_fmt(a)} × ${_fmt(b)}')
        : 'Area';
    p.text(
      text,
      Offset(p.w / 2, math.min(p.h - 6, top + bh + p.fs * 3.4)),
      ay: 1,
      color: p.ink.accent,
      bold: true,
    );
  }
  if (peri && !area) {
    p.text(
      'Perimeter: distance around',
      Offset(p.w / 2, math.min(p.h - 6, top + bh + p.fs * 3.4)),
      ay: 1,
      color: p.ink.ink,
      bold: true,
    );
  }
}

void _angle(_P p, Map d) {
  final angles = (d['angles'] as List).map((e) => _n(e).toDouble()).toList();
  final style = _s(d['labelStyle'] ?? 'degrees');
  final unknown = d['unknown'] == null ? -1 : _n(d['unknown']).toInt();
  String lab(int i, double a) {
    if (i == unknown) return '?';
    if (style == 'none') return '';
    if (style == 'letters') return String.fromCharCode(97 + i);
    return '${_fmt(a)}°';
  }

  if (d['triangle'] == true) {
    if (angles.length != 3) return;
    // Triangle with the first angle at the bottom left and the second at the bottom right.
    double rad(double deg) => deg * math.pi / 180;
    final A = rad(angles[0]), B = rad(angles[1]), C = rad(angles[2]);
    final base = 1.0;
    final sideB = base * math.sin(B) / math.sin(C); // from A to the apex
    var ax = 0.0, ay = 0.0, bx = base, by = 0.0;
    var cx = sideB * math.cos(A), cy = sideB * math.sin(A);
    final minX = math.min(ax, math.min(bx, cx)),
        maxX = math.max(ax, math.max(bx, cx));
    final sc = math.min((p.w - 70) / (maxX - minX), (p.h - 60) / cy);
    Offset pt(double x, double y) => Offset(
      35 + (x - minX) * sc + ((p.w - 70) - (maxX - minX) * sc) / 2,
      p.h - 28 - y * sc - ((p.h - 60) - cy * sc) / 2,
    );
    final pa = pt(ax, ay), pb = pt(bx, by), pc = pt(cx, cy);
    final path = Path()
      ..moveTo(pa.dx, pa.dy)
      ..lineTo(pb.dx, pb.dy)
      ..lineTo(pc.dx, pc.dy)
      ..close();
    p.c.drawPath(path, p.fill(p.ink.fill));
    p.c.drawPath(path, p.line(p.ink.ink, 2.5));
    void arc(Offset v, Offset t1, Offset t2, int i, double deg) {
      final a1 = (t1 - v).direction, a2 = (t2 - v).direction;
      var sweep = a2 - a1;
      while (sweep > math.pi) {
        sweep -= 2 * math.pi;
      }
      while (sweep < -math.pi) {
        sweep += 2 * math.pi;
      }
      const r = 26.0;
      p.c.drawArc(
        Rect.fromCircle(center: v, radius: r),
        a1,
        sweep,
        false,
        p.line(i == unknown ? p.ink.highlight : p.ink.accent, 3),
      );
      final mid = a1 + sweep / 2;
      final tpos = v + Offset(math.cos(mid), math.sin(mid)) * (r + p.fs * 1.5);
      p.text(
        lab(i, deg),
        tpos,
        color: i == unknown ? p.ink.highlight : p.ink.ink,
        bold: true,
      );
    }

    arc(pa, pb, pc, 0, angles[0]);
    arc(pb, pc, pa, 1, angles[1]);
    arc(pc, pa, pb, 2, angles[2]);
    return;
  }
  // Rays from one point, turning anticlockwise from the right-hand ray.
  final total = angles.fold<double>(0, (a, b) => a + b);
  final straight = (total - 180).abs() < .01;
  final full = (total - 360).abs() < .01;
  final r = math.min(p.w * .36, p.h * .62);
  final o = Offset(p.w / 2, straight ? p.h * .78 : (full ? p.h / 2 : p.h * .8));
  final origin = (!straight && !full && total < 200)
      ? Offset(p.w / 2 - r * .45, p.h * .8)
      : o;
  var cum = 0.0;
  Offset tip(double deg) =>
      origin +
      Offset(math.cos(-deg * math.pi / 180), math.sin(-deg * math.pi / 180)) *
          r;
  if (straight) {
    p.c.drawLine(
      origin - Offset(r, 0),
      origin + Offset(r, 0),
      p.line(p.ink.ink, 2.5),
    );
  }
  final rays = <double>[0, for (final a in angles) cum += a];
  for (final deg in rays) {
    p.c.drawLine(origin, tip(deg), p.line(p.ink.ink, 2.5));
  }
  cum = 0;
  for (var i = 0; i < angles.length; i++) {
    final start = cum;
    cum += angles[i];
    final ar = 22.0 + 12.0 * (i % 2);
    p.c.drawArc(
      Rect.fromCircle(center: origin, radius: ar + 8),
      -cum * math.pi / 180,
      angles[i] * math.pi / 180,
      false,
      p.line(i == unknown ? p.ink.highlight : p.ink.accent, 3),
    );
    if ((angles[i] - 90).abs() < .01 && angles.length == 1) {
      final sq = Path()
        ..moveTo(origin.dx + 20, origin.dy)
        ..lineTo(origin.dx + 20, origin.dy - 20)
        ..lineTo(origin.dx, origin.dy - 20);
      p.c.drawPath(sq, p.line(p.ink.ink, 2));
    }
    final mid = -(start + angles[i] / 2) * math.pi / 180;
    final lr = ar + 8 + p.fs * 1.6 + (angles[i] < 40 ? 10 : 0);
    p.text(
      lab(i, angles[i]),
      origin + Offset(math.cos(mid), math.sin(mid)) * lr,
      color: i == unknown ? p.ink.highlight : p.ink.ink,
      bold: true,
    );
  }
}

void _barChart(_P p, Map d) {
  final cats = (d['categories'] as List).map(_s).toList();
  final vals = (d['values'] as List).map((e) => _n(e).toDouble()).toList();
  if (cats.length < 2 || cats.length != vals.length) return;
  final maxV = vals.reduce(math.max);
  if (maxV <= 0) return;
  final unit = _s(d['unit']);
  final axis = _s(d['axisLabel']);
  final left = 40.0,
      right = 14.0,
      top = 20.0,
      bottom = 24 + p.fs * (axis.isEmpty ? 1 : 2.4);
  final gh = p.h - top - bottom, gw = p.w - left - right;
  if (gh < 20) return;
  final step = _niceStep(maxV);
  final axisTop = (maxV / step).ceil() * step;
  for (double v = 0; v <= axisTop + 1e-9; v += step) {
    final y = top + gh - v / axisTop * gh;
    p.c.drawLine(
      Offset(left, y),
      Offset(p.w - right, y),
      p.line(p.ink.guide.withValues(alpha: v == 0 ? 1 : .35), v == 0 ? 2.5 : 1),
    );
    p.text(_fmt(v), Offset(left - 6, y), ax: 1);
  }
  final bw = gw / cats.length;
  for (var i = 0; i < cats.length; i++) {
    final bh = vals[i] / axisTop * gh;
    final r = Rect.fromLTWH(
      left + i * bw + bw * .18,
      top + gh - bh,
      bw * .64,
      bh,
    );
    if (bh > 0) {
      p.c.drawRect(r, p.fill(p.ink.accent.withValues(alpha: .85)));
      p.c.drawRect(r, p.line(p.ink.ink, 1.5));
      p.text(
        '${_fmt(vals[i])}$unit',
        Offset(r.center.dx, r.top - 3),
        ay: 1,
        bold: true,
      );
    }
    p.text(cats[i], Offset(r.center.dx, top + gh + 6), ay: 0);
  }
  if (axis.isNotEmpty) {
    p.text(axis, Offset(left + gw / 2, p.h - 4), ay: 1, bold: true);
  }
}

double _niceStep(double maxV) {
  final raw = maxV / 5;
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  for (final m in [1, 2, 5, 10]) {
    if (m * mag >= raw) return m * mag;
  }
  return mag * 10;
}

void _ratioBlocks(_P p, Map d) {
  final rows = (d['rows'] as List).cast<Map>();
  if (rows.isEmpty || rows.length > 3) return;
  final counts = [for (final r in rows) _n(r['count']).toInt()];
  final maxC = counts.reduce(math.max);
  final labW = p.fs * 5.5;
  final gap = 4.0;
  final avail = p.w - labW - 20;
  final block = math.min(
    math.min((avail - gap * (maxC - 1)) / maxC, (p.h - 40) / rows.length - gap),
    54.0,
  );
  if (block < 6) return;
  final totalH = rows.length * (block + gap + 4);
  final top = (p.h - totalH) / 2;
  final cols = [p.ink.accent, p.ink.highlight, p.ink.guide];
  for (var i = 0; i < rows.length; i++) {
    final y = top + i * (block + gap + 4);
    p.text(
      _s(rows[i]['label']),
      Offset(labW, y + block / 2),
      ax: 1,
      bold: true,
    );
    for (var k = 0; k < counts[i]; k++) {
      final r = Rect.fromLTWH(labW + 10 + k * (block + gap), y, block, block);
      p.c.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(4)),
        p.fill(cols[i].withValues(alpha: .85)),
      );
      p.c.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(4)),
        p.line(p.ink.ink, 1.5),
      );
      if (i == 1 && block > 14) {
        p.hatch(r.deflate(2), p.ink.ink.withValues(alpha: .18));
      }
    }
    p.text(
      '${counts[i]}',
      Offset(labW + 10 + counts[i] * (block + gap) + 4, y + block / 2),
      ax: 0,
      bold: true,
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Waves 2 and 3. Every painter draws nothing (or throws, which the caller catches) on bad data.

Path _slice(Offset c, double r, double start, double sweep) => Path()
  ..moveTo(c.dx, c.dy)
  ..arcTo(Rect.fromCircle(center: c, radius: r), start, sweep, false)
  ..close();

void _fractionCircle(_P p, Map d) {
  final parts = _n(d['parts']).toInt(), shaded = _n(d['shaded']).toInt();
  if (parts < 2 || parts > 12 || shaded < 0 || shaded > parts) return;
  final lbl = _s(d['label']);
  final r = math.min(
    p.w * .4,
    (p.h - (lbl.isEmpty ? 24 : 24 + p.fs * 1.6)) / 2,
  );
  if (r < 14) return;
  final c = Offset(p.w / 2, 12 + r);
  final a = 2 * math.pi / parts;
  for (var i = 0; i < parts; i++) {
    final path = _slice(c, r, -math.pi / 2 + i * a, a);
    p.c.drawPath(
      path,
      p.fill(i < shaded ? p.ink.accent.withValues(alpha: .85) : p.ink.fill),
    );
    if (i < shaded) p.hatchPath(path, p.ink.ink.withValues(alpha: .16));
    p.c.drawPath(path, p.line(p.ink.ink, 2));
  }
  if (lbl.isNotEmpty) {
    p.text(lbl, Offset(p.w / 2, c.dy + r + 8), ay: 0, bold: true);
  }
}

void _pieChart(_P p, Map d) {
  final slices = (d['slices'] as List).cast<Map>();
  if (slices.length < 2 || slices.length > 6) return;
  final vals = [for (final s in slices) _n(s['value']).toDouble()];
  if (vals.any((v) => v <= 0)) return;
  final total = vals.reduce((a, b) => a + b);
  final unit = _s(d['unit']);
  final r = math.min(p.h * .36, p.w * .22);
  if (r < 20) return;
  final c = Offset(p.w / 2, p.h / 2);
  var start = -math.pi / 2;
  for (var i = 0; i < slices.length; i++) {
    final sweep = vals[i] / total * 2 * math.pi;
    final path = _slice(c, r, start, sweep);
    p.c.drawPath(path, p.fill(p.part(i)));
    p.partPattern(path, i);
    p.c.drawPath(path, p.line(p.ink.ink, 2));
    final mid = start + sweep / 2;
    final dir = Offset(math.cos(mid), math.sin(mid));
    final from = c + dir * r, to = c + dir * (r + 10);
    p.c.drawLine(from, to, p.line(p.ink.ink, 1.5));
    final right = dir.dx >= 0;
    final txt = '${_s(slices[i]['label'])}: ${_fmt(vals[i])}$unit';
    p.text(
      txt,
      Offset(to.dx + (right ? 4 : -4), to.dy.clamp(p.fs, p.h - p.fs)),
      ax: right ? 0 : 1,
      bold: true,
    );
    start += sweep;
  }
}

void _dotPlot(_P p, Map d) {
  final mn = _n(d['min']).toInt(), mx = _n(d['max']).toInt();
  final vals = (d['values'] as List).map((e) => _n(e).toInt()).toList();
  if (mn >= mx || mx - mn > 20 || vals.length != mx - mn + 1) return;
  final label = _s(d['label']);
  final maxC = math.max(1, vals.reduce(math.max));
  const padX = 22.0;
  final y = p.h - 22 - (label.isEmpty ? 0 : p.fs * 1.5);
  final step = (p.w - 2 * padX) / (mx - mn);
  final r = math.min(11.0, math.min(step * .4, (y - 12) / maxC / 2.1));
  if (r < 3) return;
  p.c.drawLine(
    Offset(padX - 10, y),
    Offset(p.w - padX + 10, y),
    p.line(p.ink.ink, 2.5),
  );
  for (var i = 0; i <= mx - mn; i++) {
    final x = padX + i * step;
    p.c.drawLine(Offset(x, y - 5), Offset(x, y + 5), p.line(p.ink.ink, 2));
    p.text('${mn + i}', Offset(x, y + 8), ay: 0);
    for (var k = 0; k < vals[i]; k++) {
      final cc = Offset(x, y - 8 - r - k * r * 2.1);
      p.c.drawCircle(cc, r, p.fill(p.ink.accent.withValues(alpha: .85)));
      p.c.drawCircle(cc, r, p.line(p.ink.ink, 1.5));
    }
  }
  if (label.isNotEmpty) {
    p.text(label, Offset(p.w / 2, p.h - 3), ay: 1, bold: true);
  }
}

void _balance(_P p, Map d) {
  final left = (d['left'] as List), right = (d['right'] as List);
  if (left.isEmpty || right.isEmpty || left.length > 6 || right.length > 6)
    return;
  num? sum(List l) {
    num t = 0;
    for (final b in l) {
      if (b is! num) return null;
      t += b;
    }
    return t;
  }

  final sl = sum(left), sr = sum(right);
  var tilt = 0.0; // radians, positive: the right side is lower
  if (sl != null && sr != null && sl != sr) {
    tilt = ((sr - sl) / math.max(sl, sr)).clamp(-1.0, 1.0) * 0.17;
  }
  final note = _s(d['unknownLabel']);
  final pivot = Offset(p.w / 2, 26 + (p.h > 230 ? 10 : 0));
  final half = p.w * .32;
  final baseY = p.h - (note.isEmpty ? 8 : 10 + p.fs * 1.4);
  // post and base
  p.c.drawLine(pivot, Offset(pivot.dx, baseY), p.line(p.ink.ink, 4));
  p.c.drawLine(
    Offset(pivot.dx - 30, baseY),
    Offset(pivot.dx + 30, baseY),
    p.line(p.ink.ink, 5),
  );
  p.c.drawCircle(pivot, 6, p.fill(p.ink.ink));
  final lEnd = pivot + Offset(-math.cos(tilt), -math.sin(tilt)) * half;
  final rEnd = pivot + Offset(math.cos(tilt), math.sin(tilt)) * half;
  p.c.drawLine(lEnd, rEnd, p.line(p.ink.ink, 4));
  final string = math.min(p.h * .36, 96.0);
  void pan(Offset end, List items) {
    final panY = end.dy + string;
    final panW = math.min(p.w * .3, 120.0);
    p.c.drawLine(
      end,
      Offset(end.dx - panW / 2, panY),
      p.line(p.ink.guide, 1.5),
    );
    p.c.drawLine(
      end,
      Offset(end.dx + panW / 2, panY),
      p.line(p.ink.guide, 1.5),
    );
    final dish = Path()
      ..moveTo(end.dx - panW / 2 - 6, panY)
      ..lineTo(end.dx + panW / 2 + 6, panY)
      ..quadraticBezierTo(end.dx, panY + 16, end.dx - panW / 2 - 6, panY)
      ..close();
    p.c.drawPath(dish, p.fill(p.ink.fill));
    p.c.drawPath(dish, p.line(p.ink.ink, 2.5));
    final perRow = items.length > 3 ? 3 : items.length;
    final rowsN = (items.length / perRow).ceil();
    final bs = math.min(
      34.0,
      math.min(panW / perRow - 3, (string - 6) / rowsN - 2),
    );
    if (bs < 12) return;
    for (var i = 0; i < items.length; i++) {
      final row = i ~/ perRow, col = i % perRow;
      final inRow = row == rowsN - 1 ? items.length - row * perRow : perRow;
      final x0 = end.dx - (inRow * (bs + 3) - 3) / 2 + col * (bs + 3);
      final rc = Rect.fromLTWH(x0, panY - (row + 1) * (bs + 2), bs, bs);
      final rr = RRect.fromRectAndRadius(rc, const Radius.circular(4));
      final unknown = items[i] is String;
      p.c.drawRRect(
        rr,
        p.fill(
          unknown
              ? p.ink.highlight.withValues(alpha: .75)
              : p.ink.accent.withValues(alpha: .7),
        ),
      );
      if (unknown) {
        p.hatchPath(
          Path()..addRRect(rr),
          p.ink.ink.withValues(alpha: .18),
          back: true,
        );
      }
      p.c.drawRRect(rr, p.line(p.ink.ink, 2));
      p.text(
        unknown ? '${items[i]}' : _fmt(items[i] as num),
        rc.center,
        bold: true,
        size: math.max(p.minLabel, bs * .45),
      );
    }
  }

  pan(lEnd, left);
  pan(rEnd, right);
  if (note.isNotEmpty) {
    p.text(
      note,
      Offset(p.w / 2, p.h - 3),
      ay: 1,
      bold: true,
      color: p.ink.accent,
    );
  }
}

void _tilePattern(_P p, Map d) {
  final terms = (d['terms'] as List).map((e) => _n(e).toInt()).toList();
  if (terms.length < 2 || terms.length > 5 || terms.any((t) => t < 1 || t > 30))
    return;
  final maxN = terms.reduce(math.max);
  final perRow = d['perRow'] == null
      ? math.max(1, math.sqrt(maxN).ceil())
      : _n(d['perRow']).toInt();
  if (perRow < 1 || perRow > 10) return;
  final table = d['showTable'] == true;
  final widths = [for (final t in terms) math.min(perRow, t)];
  final rowsMax = terms.map((t) => (t / perRow).ceil()).reduce(math.max);
  final gap = widths.reduce(math.max) <= 2 ? 2.3 : 1.4;
  final totalCells = widths.reduce((a, b) => a + b) + gap * (terms.length - 1);
  final footer = p.fs * (table ? 3.4 : 1.8);
  final cell = math.min(
    26.0,
    math.min((p.w - 24) / totalCells, (p.h - 16 - footer) / rowsMax),
  );
  if (cell < 6) return;
  final gridH = rowsMax * cell;
  final top = (p.h - footer - gridH) / 2 + 4;
  var x = (p.w - totalCells * cell) / 2;
  for (var k = 0; k < terms.length; k++) {
    final prev = k == 0 ? 0 : terms[k - 1];
    final rows = (terms[k] / perRow).ceil();
    for (var i = 0; i < terms[k]; i++) {
      final row = i ~/ perRow, col = i % perRow;
      final rc = Rect.fromLTWH(
        x + col * cell,
        top + (rows - 1 - row) * cell + (rowsMax - rows) * cell,
        cell - 2,
        cell - 2,
      );
      final isNew = i >= prev && k > 0;
      p.c.drawRect(
        rc,
        p.fill((isNew ? p.ink.highlight : p.ink.accent).withValues(alpha: .8)),
      );
      if (cell > 12)
        p.hatch(rc.deflate(.5), p.ink.ink.withValues(alpha: isNew ? .22 : .12));
      p.c.drawRect(rc, p.line(p.ink.ink, 1.5));
    }
    final cx = x + widths[k] * cell / 2;
    final px = widths[k] * cell;
    p.text(
      (px + gap * cell) >= 50 ? 'Term ${k + 1}' : '${k + 1}',
      Offset(cx, top + gridH + 6),
      ay: 0,
      bold: true,
    );
    if (table)
      p.text(
        '${terms[k]} tiles',
        Offset(cx, top + gridH + 6 + p.fs * 1.4),
        ay: 0,
        color: p.ink.accent,
        bold: true,
      );
    x += (widths[k] + gap) * cell;
  }
}

class _TNode {
  _TNode(this.n, this.prime);
  final int n;
  final bool prime;
  _TNode? l, r;
  double x = 0;
  int depth = 0;
}

void _factorTree(_P p, Map d) {
  final n = _n(d['n']).toInt();
  final f = lessonPrimeFactors(n);
  if (n < 4 || f.length < 2 || f.length > 6) return;
  _TNode build(int v, int depth) {
    final fs = lessonPrimeFactors(v);
    final node = _TNode(v, fs.length == 1)..depth = depth;
    if (fs.length > 1) {
      node.l = build(fs.first, depth + 1);
      node.r = build(v ~/ fs.first, depth + 1);
    }
    return node;
  }

  final root = build(n, 0);
  var leaf = 0;
  var maxDepth = 0;
  final leaves = f.length;
  void place(_TNode t) {
    maxDepth = math.max(maxDepth, t.depth);
    if (t.l == null) {
      t.x = leaf++ + .5;
    } else {
      place(t.l!);
      place(t.r!);
      t.x = (t.l!.x + t.r!.x) / 2;
    }
  }

  place(root);
  final footer = p.fs * 1.9;
  final padX = 20.0;
  final colW = (p.w - 2 * padX) / leaves;
  final rowH = maxDepth == 0 ? 0.0 : (p.h - footer - 36) / maxDepth;
  final rad = math.min(17.0, math.min(rowH * .42, colW * .46));
  if (rad < 9) return;
  Offset pos(_TNode t) => Offset(padX + t.x * colW, 18 + t.depth * rowH);
  void lines(_TNode t) {
    if (t.l == null) return;
    for (final ch in [t.l!, t.r!]) {
      final a = pos(t), b = pos(ch);
      final dir = (b - a) / (b - a).distance;
      p.c.drawLine(a + dir * rad, b - dir * rad, p.line(p.ink.ink, 2));
      lines(ch);
    }
  }

  lines(root);
  void nodes(_TNode t) {
    final c = pos(t);
    p.c.drawCircle(
      c,
      rad,
      p.fill(t.prime ? p.ink.accent.withValues(alpha: .85) : p.ink.fill),
    );
    if (t.prime)
      p.hatchPath(
        Path()..addOval(Rect.fromCircle(center: c, radius: rad)),
        p.ink.ink.withValues(alpha: .16),
      );
    p.c.drawCircle(c, rad, p.line(p.ink.ink, t.prime ? 2.5 : 1.5));
    p.text(
      '${t.n}',
      c,
      bold: true,
      size: math.max(p.minLabel, math.min(16, rad * .95)),
    );
    if (t.l != null) {
      nodes(t.l!);
      nodes(t.r!);
    }
  }

  nodes(root);
  p.text(
    '$n = ${f.join(' × ')}',
    Offset(p.w / 2, p.h - 3),
    ay: 1,
    bold: true,
    color: p.ink.accent,
  );
}

void _coordPlane(_P p, Map d) {
  final r = _n(d['range']).toInt();
  if (r < 2 || r > 10) return;
  final cell = math.min((p.h - 26) / (2 * r), (p.w - 30) / (2 * r));
  if (cell < 6) return;
  final o = Offset(p.w / 2, p.h / 2);
  Offset at(num x, num y) => Offset(o.dx + x * cell, o.dy - y * cell);
  final reach = r * cell;
  for (var i = -r; i <= r; i++) {
    final gp = p.line(
      p.ink.guide.withValues(alpha: i == 0 ? 1 : .35),
      i == 0 ? 2.5 : 1,
    );
    p.c.drawLine(at(i, -r), at(i, r), gp);
    p.c.drawLine(at(-r, i), at(r, i), gp);
  }
  // arrow heads on the axes
  for (final tip in [at(r, 0), at(0, r)]) {
    final horizontal = tip.dy == o.dy;
    p.c.drawPath(
      Path()
        ..moveTo(tip.dx + (horizontal ? 7 : 0), tip.dy - (horizontal ? 0 : 7))
        ..lineTo(tip.dx - (horizontal ? 2 : 4), tip.dy - (horizontal ? 4 : 2))
        ..lineTo(tip.dx - (horizontal ? 2 : -4), tip.dy + (horizontal ? 4 : 2))
        ..close(),
      p.fill(p.ink.ink),
    );
  }
  final every = cell >= 20 ? 1 : 2;
  for (var i = -r; i <= r; i++) {
    if (i == 0 || i % every != 0) continue;
    p.text(_fmt(i), at(i, 0) + const Offset(0, 4), ay: 0, size: p.minLabel);
    p.text(_fmt(i), at(0, i) + const Offset(-5, 0), ax: 1, size: p.minLabel);
  }
  p.text('0', o + const Offset(-4, 3), ax: 1, ay: 0, size: p.minLabel);
  p.text('x', at(r, 0) + const Offset(0, -9), ay: 1, bold: true);
  p.text('y', at(0, r) + const Offset(10, 0), ax: 0, bold: true);
  final ml = d['mirrorLine'];
  if (ml is Map) {
    final v = _n(ml['at']);
    if (ml['axis'] == 'x') {
      p.dashed(at(v, -r), at(v, r), p.line(p.ink.highlight, 3));
    } else {
      p.dashed(at(-r, v), at(r, v), p.line(p.ink.highlight, 3));
    }
  }
  void poly(String key, Color col, bool dashLine) {
    final l = d[key];
    if (l is! List || l.length < 3) return;
    final pts = [for (final v in l) at(_n(v[0]), _n(v[1]))];
    final path = Path()..addPolygon(pts, true);
    p.c.drawPath(path, p.fill(col.withValues(alpha: .28)));
    if (dashLine) p.hatchPath(path, col.withValues(alpha: .35), back: true);
    p.c.drawPath(path, p.line(col, 3));
    for (final v in pts) {
      p.c.drawCircle(v, 4, p.fill(col));
    }
  }

  poly('polygon', p.ink.accent, false);
  poly('image', p.ink.highlight, true);
  for (final pt in (d['points'] as List?) ?? const []) {
    final c = at(_n(pt['x']), _n(pt['y']));
    p.c.drawCircle(c, 6, p.fill(p.ink.accent));
    p.c.drawCircle(c, 6, p.line(p.ink.ink, 2));
    final lbl = pt['label'] != null
        ? _s(pt['label'])
        : '(${_fmt(_n(pt['x']))}, ${_fmt(_n(pt['y']))})';
    final cx = c.dx + 9;
    p.text(
      lbl,
      Offset(cx, c.dy - 9),
      ay: 1,
      bold: true,
      ax: cx > p.w - 60 ? 1 : 0,
    );
  }
  // keep a small clip margin value used (reach) so analyzers see it
  assert(reach > 0);
}

String _money(num dollars) {
  final cents = (dollars * 100).round();
  if (cents % 100 == 0) return '\$${cents ~/ 100}';
  return '\$${(cents / 100).toStringAsFixed(2)}';
}

void _coinsNotes(_P p, Map d) {
  final items = (d['items'] as List).cast<Map>();
  var count = 0;
  for (final it in items) {
    count += _n(it['count']).toInt();
  }
  if (items.isEmpty || count < 1 || count > 12) return;
  final showTotal = d['total'] == true;
  final footer = showTotal ? p.fs * 2 : 6.0;
  var cents = 0;
  final all = <num>[];
  for (final it in items) {
    final v = _n(it['value']);
    for (var k = 0; k < _n(it['count']).toInt(); k++) {
      all.add(v);
      cents += (v * 100).round();
    }
  }
  // Largest unit that makes everything fit the width and height.
  var unit = 58.0;
  late List<Rect> rects;
  while (true) {
    rects = [];
    var x = 12.0, y = 12.0;
    final gap = unit * .22;
    final maxW = p.w - 12;
    for (final v in all) {
      final note = v >= 5;
      final w = note ? unit * 1.9 : unit;
      final h = note ? unit * 1.0 : unit;
      if (x + w > maxW && x > 12) {
        x = 12;
        y += unit + gap;
      }
      rects.add(Rect.fromLTWH(x, y, w, h));
      x += w + gap;
    }
    final bottom = rects.map((r) => r.bottom).reduce(math.max);
    if (bottom <= p.h - footer || unit <= 20) break;
    unit -= 2;
  }
  // centre the group
  final left = rects.map((r) => r.left).reduce(math.min),
      right = rects.map((r) => r.right).reduce(math.max);
  final bottom = rects.map((r) => r.bottom).reduce(math.max);
  final dx = (p.w - (right - left)) / 2 - left,
      dy = (p.h - footer - (bottom - 12)) / 2;
  for (var i = 0; i < all.length; i++) {
    final v = all[i];
    final rc = rects[i].shift(Offset(dx, dy));
    final label = v < 1 ? '${(v * 100).round()}c' : _money(v);
    final size = math.max(p.minLabel, math.min(18.0, unit * .4));
    if (v >= 5) {
      final rr = RRect.fromRectAndRadius(rc, const Radius.circular(6));
      p.c.drawRRect(rr, p.fill(p.ink.accent.withValues(alpha: .3)));
      p.hatchPath(Path()..addRRect(rr), p.ink.ink.withValues(alpha: .1));
      p.c.drawRRect(rr, p.line(p.ink.ink, 2));
      p.c.drawRRect(
        RRect.fromRectAndRadius(rc.deflate(4), const Radius.circular(4)),
        p.line(p.ink.ink.withValues(alpha: .45), 1),
      );
    } else {
      final c = rc.center, rad = rc.width / 2;
      p.c.drawCircle(
        c,
        rad,
        p.fill(
          v >= 1
              ? p.ink.highlight.withValues(alpha: .4)
              : p.ink.guide.withValues(alpha: .3),
        ),
      );
      p.c.drawCircle(c, rad, p.line(p.ink.ink, 2.5));
      p.c.drawCircle(c, rad - 4, p.line(p.ink.ink.withValues(alpha: .45), 1));
    }
    p.text(label, rc.center, bold: true, size: size);
  }
  if (showTotal) {
    p.text(
      'Total: ${_money(cents / 100)}',
      Offset(p.w / 2, p.h - 3),
      ay: 1,
      bold: true,
      color: p.ink.accent,
    );
  }
}

void _priceCompare(_P p, Map d) {
  final a = d['a'] as Map, b = d['b'] as Map;
  final per = d['perSize'] == null ? 1 : _n(d['perSize']).toInt();
  double pu(Map x) =>
      _n(x['price']).toDouble() / _n(x['size']).toDouble() * per;
  if (_n(a['size']) <= 0 || _n(b['size']) <= 0) return;
  final ua = pu(a), ub = pu(b);
  var dec = 2;
  if (ua != ub && ua.toStringAsFixed(2) == ub.toStringAsFixed(2)) dec = 3;
  String money(double v) => '\$${v.toStringAsFixed(dec)}';
  final tagW = math.min(p.w * .42, 190.0), tagH = math.min(p.h * .72, 150.0);
  if (tagH < 70) return;
  final top = (p.h - tagH) / 2 - 6;
  final better = ua == ub ? -1 : (ua < ub ? 0 : 1);
  final fsz = p.fs;
  for (var i = 0; i < 2; i++) {
    final x = i == 0 ? a : b;
    final left = p.w / 2 + (i == 0 ? -tagW - 8 : 8);
    final rc = Rect.fromLTWH(left, top, tagW, tagH);
    final rr = RRect.fromRectAndRadius(rc, const Radius.circular(10));
    final win = better == i;
    p.c.drawRRect(
      rr,
      p.fill(win ? p.ink.accent.withValues(alpha: .2) : p.ink.fill),
    );
    p.c.drawRRect(rr, p.line(win ? p.ink.accent : p.ink.ink, win ? 4 : 2));
    p.c.drawCircle(Offset(rc.center.dx, rc.top + 9), 4, p.line(p.ink.ink, 1.5));
    final label = x['label'] != null ? _s(x['label']) : (i == 0 ? 'A' : 'B');
    p.text(label, Offset(rc.center.dx, rc.top + 20), ay: 0, bold: true);
    p.text(
      money2(_n(x['price']).toDouble()),
      Offset(rc.center.dx, rc.top + tagH * .40),
      size: math.max(fsz + 5, 20.0),
      bold: true,
    );
    p.text(
      '${_fmt(_n(x['size']))} ${_s(x['unit'])}',
      Offset(rc.center.dx, rc.top + tagH * .40 + fsz * 2),
      size: fsz,
    );
    p.c.drawLine(
      Offset(rc.left + 10, rc.top + tagH * .68),
      Offset(rc.right - 10, rc.top + tagH * .68),
      p.line(p.ink.guide, 1),
    );
    final u = per == 1 ? _s(x['unit']) : '$per ${_s(x['unit'])}';
    p.text(
      '${money(i == 0 ? ua : ub)} per $u',
      Offset(rc.center.dx, rc.top + tagH * .84),
      bold: true,
      color: win ? p.ink.accent : p.ink.ink,
      size: math.max(p.minLabel, fsz - 1),
    );
    if (win) {
      p.text(
        'Better buy',
        Offset(rc.center.dx, rc.bottom + 4),
        ay: 0,
        bold: true,
        color: p.ink.accent,
      );
    }
  }
  if (better < 0)
    p.text(
      'Same price per unit',
      Offset(p.w / 2, top + tagH + 4),
      ay: 0,
      bold: true,
    );
}

String money2(double v) =>
    _money(v == v.roundToDouble() ? v : double.parse(v.toStringAsFixed(2)));

void _spinnerDice(_P p, Map d) {
  final faces = d['faces'];
  if (faces is List) {
    final n = faces.length;
    if (n < 1 || n > 6) return;
    final gap = 8.0;
    final sz = math.min(
      64.0,
      math.min((p.w - 20 - gap * (n - 1)) / n, p.h - 24),
    );
    if (sz < 24) return;
    final x0 = (p.w - (n * sz + (n - 1) * gap)) / 2, y0 = (p.h - sz) / 2;
    const pips = {
      1: [4],
      2: [0, 8],
      3: [0, 4, 8],
      4: [0, 2, 6, 8],
      5: [0, 2, 4, 6, 8],
      6: [0, 2, 3, 5, 6, 8],
    };
    for (var i = 0; i < n; i++) {
      final v = _n(faces[i]).toInt();
      if (v < 1 || v > 6) return;
      final rc = Rect.fromLTWH(x0 + i * (sz + gap), y0, sz, sz);
      final rr = RRect.fromRectAndRadius(rc, Radius.circular(sz * .16));
      p.c.drawRRect(rr, p.fill(p.ink.fill));
      p.c.drawRRect(rr, p.line(p.ink.ink, 2.5));
      for (final k in pips[v]!) {
        final c = Offset(
          rc.left + sz * (.22 + .28 * (k % 3)),
          rc.top + sz * (.22 + .28 * (k ~/ 3)),
        );
        p.c.drawCircle(c, sz * .075, p.fill(p.ink.ink));
      }
    }
    return;
  }
  final sectors = (d['sectors'] as List).cast<Map>();
  if (sectors.length < 2 || sectors.length > 12) return;
  final sizes = [
    for (final s in sectors) s['size'] == null ? 1 : _n(s['size']).toInt(),
  ];
  if (sizes.any((v) => v < 1)) return;
  final total = sizes.reduce((a, b) => a + b);
  final r = math.min(p.w * .4, p.h / 2 - 8);
  if (r < 24) return;
  final c = Offset(p.w / 2, p.h / 2);
  var start = -math.pi / 2;
  for (var i = 0; i < sectors.length; i++) {
    final sweep = sizes[i] / total * 2 * math.pi;
    final path = _slice(c, r, start, sweep);
    p.c.drawPath(path, p.fill(p.part(i)));
    p.partPattern(path, i);
    p.c.drawPath(path, p.line(p.ink.ink, 2.5));
    // A sector worth several equal sections shows the cuts between them.
    for (var k = 1; k < sizes[i]; k++) {
      final a = start + sweep * k / sizes[i];
      p.c.drawLine(
        c,
        c + Offset(math.cos(a), math.sin(a)) * r,
        p.line(p.ink.ink.withValues(alpha: .55), 1.5),
      );
    }
    final mid = start + sweep / 2;
    final lp = c + Offset(math.cos(mid), math.sin(mid)) * (r * .66);
    if (sweep > .35) p.text(_s(sectors[i]['label']), lp, bold: true);
    start += sweep;
  }
  // a needle with a hub (always pointing the same way: the picture does not decide the outcome)
  final tip =
      c +
      Offset(math.cos(-math.pi / 2 + .6), math.sin(-math.pi / 2 + .6)) *
          (r * .92);
  p.c.drawLine(c, tip, p.line(p.ink.ink, 4));
  p.c.drawCircle(c, 7, p.fill(p.ink.ink));
}

void _probabilityBar(_P p, Map d) {
  const padX = 34.0;
  final y = p.h * .5;
  double x(num v) => padX + v * (p.w - 2 * padX);
  p.c.drawLine(Offset(x(0), y), Offset(x(1), y), p.line(p.ink.ink, 3));
  for (final v in const [0.0, 0.5, 1.0]) {
    p.c.drawLine(
      Offset(x(v), y - 8),
      Offset(x(v), y + 8),
      p.line(p.ink.ink, 3),
    );
  }
  p.text('0', Offset(x(0), y + 12), ay: 0, bold: true);
  p.text('1/2', Offset(x(.5), y + 12), ay: 0, bold: true);
  p.text('1', Offset(x(1), y + 12), ay: 0, bold: true);
  if (d['words'] != false) {
    final wy = y + 12 + p.fs * 1.6;
    p.text(
      'Impossible',
      Offset(x(0) - 20, wy),
      ax: 0,
      ay: 0,
      color: p.ink.guide,
    );
    p.text('Even chance', Offset(x(.5), wy), ay: 0, color: p.ink.guide);
    p.text('Certain', Offset(x(1) + 20, wy), ax: 1, ay: 0, color: p.ink.guide);
  }
  final marks = [...((d['marks'] as List?) ?? const []).cast<Map>()]
    ..sort((a, b) => _n(a['at']).compareTo(_n(b['at'])));
  var high = false;
  double? lastX;
  for (final m in marks) {
    final v = _n(m['at']).toDouble();
    if (v < 0 || v > 1) continue;
    final cx = x(v);
    if (lastX != null && (cx - lastX).abs() < p.fs * 6)
      high = !high;
    else
      high = false;
    lastX = cx;
    final top = y - 16 - (high ? p.fs * 2.2 : 0);
    p.c.drawLine(Offset(cx, y), Offset(cx, top + 2), p.line(p.ink.accent, 2));
    p.c.drawCircle(Offset(cx, y), 8, p.fill(p.ink.accent));
    p.c.drawCircle(Offset(cx, y), 8, p.line(p.ink.ink, 2));
    p.text(
      _s(m['label']),
      Offset(cx.clamp(padX + 20, p.w - padX - 20), top),
      ay: 1,
      bold: true,
      color: p.ink.accent,
    );
  }
}

void _clockFace(_P p, Map d) {
  final hour = _n(d['hour']).toInt(), minute = _n(d['minute']).toInt();
  if (hour < 1 || hour > 12 || minute < 0 || minute > 59) return;
  final span = d['span'] == null ? 0 : _n(d['span']).toInt();
  final lbl = _s(d['label']);
  final bottom = (lbl.isEmpty && span == 0) ? 10.0 : 14 + p.fs * 1.6;
  final r = math.min(p.w * .4, (p.h - 10 - bottom) / 2);
  if (r < 30) return;
  final c = Offset(p.w / 2, 10 + r);
  p.c.drawCircle(c, r, p.fill(p.ink.fill));
  if (span > 0) {
    final sweep = math.min(span, 60) / 60 * 2 * math.pi;
    final a0 = -math.pi / 2 + minute / 60 * 2 * math.pi;
    final path = _slice(c, r - 2, a0, sweep);
    p.c.drawPath(path, p.fill(p.ink.highlight.withValues(alpha: .3)));
    p.hatchPath(path, p.ink.ink.withValues(alpha: .14), back: true);
  }
  p.c.drawCircle(c, r, p.line(p.ink.ink, 3));
  for (var i = 0; i < 60; i++) {
    final a = -math.pi / 2 + i / 60 * 2 * math.pi;
    final big = i % 5 == 0;
    final o = Offset(math.cos(a), math.sin(a));
    p.c.drawLine(
      c + o * (r - (big ? 10 : 5)),
      c + o * (r - 1),
      p.line(p.ink.ink, big ? 2.5 : 1),
    );
  }
  for (var h = 1; h <= 12; h++) {
    final a = -math.pi / 2 + h / 12 * 2 * math.pi;
    p.text(
      '$h',
      c + Offset(math.cos(a), math.sin(a)) * (r - 22),
      bold: true,
      size: math.max(p.minLabel, math.min(18, r * .16)),
    );
  }
  final ma = -math.pi / 2 + minute / 60 * 2 * math.pi;
  final ha = -math.pi / 2 + ((hour % 12) + minute / 60) / 12 * 2 * math.pi;
  p.c.drawLine(
    c,
    c + Offset(math.cos(ha), math.sin(ha)) * (r * .5),
    p.line(p.ink.ink, 6),
  );
  p.c.drawLine(
    c,
    c + Offset(math.cos(ma), math.sin(ma)) * (r * .78),
    p.line(p.ink.accent, 4),
  );
  p.c.drawCircle(c, 5, p.fill(p.ink.ink));
  final text = lbl.isNotEmpty ? lbl : (span > 0 ? '$span minutes' : '');
  if (text.isNotEmpty) {
    p.text(
      text,
      Offset(p.w / 2, p.h - 3),
      ay: 1,
      bold: true,
      color: p.ink.accent,
    );
  }
}

void _rateTable(_P p, Map d) {
  final rows = (d['rows'] as List).cast<List>();
  if (rows.length != 2 || rows[0].length != rows[1].length) return;
  final n = rows[0].length;
  if (n < 2 || n > 5) return;
  final labels = (d['rowLabels'] as List?)?.map(_s).toList();
  final factor = _s(d['factor']);
  final labW = labels == null ? 0.0 : math.min(p.w * .24, p.fs * 6.5);
  final tableW = p.w - 24 - labW;
  final cw = tableW / n;
  final ch = math.min(44.0, p.h * .22);
  final top = (p.h - 2 * ch) / 2;
  final left = 12 + labW;
  for (var r = 0; r < 2; r++) {
    if (labels != null) {
      p.text(
        labels[r],
        Offset(left - 8, top + r * ch + ch / 2),
        ax: 1,
        bold: true,
      );
    }
    for (var i = 0; i < n; i++) {
      final rc = Rect.fromLTWH(left + i * cw, top + r * ch, cw, ch);
      p.c.drawRect(
        rc,
        p.fill(r == 0 ? p.ink.fill : p.ink.accent.withValues(alpha: .18)),
      );
      p.c.drawRect(rc, p.line(p.ink.ink, 2));
      final v = rows[r][i];
      p.text(v is num ? _fmt(v) : '$v', rc.center, bold: true);
    }
  }
  if (factor.isNotEmpty && n >= 2) {
    // arrows over the first two columns of the top row and under them on the bottom row
    for (final up in [true, false]) {
      final yb = up ? top : top + 2 * ch;
      final sign = up ? -1.0 : 1.0;
      final a = Offset(left + cw * .5, yb + sign * 6),
          b = Offset(left + cw * 1.5, yb + sign * 6);
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo((a.dx + b.dx) / 2, a.dy + sign * 26, b.dx, b.dy);
      p.c.drawPath(path, p.line(p.ink.highlight, 3));
      p.c.drawPath(
        Path()
          ..moveTo(b.dx, b.dy)
          ..lineTo(b.dx - 9, b.dy + sign * 3 + sign * 9 * .2)
          ..lineTo(b.dx - 3, b.dy + sign * 11)
          ..close(),
        p.fill(p.ink.highlight),
      );
      p.text(
        factor,
        Offset((a.dx + b.dx) / 2, a.dy + sign * 28),
        ay: up ? 1 : 0,
        bold: true,
        color: p.ink.highlight,
      );
    }
  }
}

/// A plain bordered table: a shaded header row, then the rows; an optional caption above. The font shrinks until
/// every column fits (never below the minimum label size); a cell that still does not fit ends with an ellipsis.
void _dataTable(_P p, Map d) {
  final headers = (d['headers'] as List).map(_s).toList();
  final n = headers.length;
  if (n < 2) return;
  final rows = [
    for (final r in (d['rows'] as List).cast<List>())
      if (r.length == n) [for (final v in r) v is num ? _fmt(v) : _s(v)],
  ];
  if (rows.isEmpty) return;
  final caption = _s(d['caption']);
  const pad = 8.0;
  final lines = rows.length + 1;

  TextPainter measure(
    String t,
    double size, {
    bool bold = false,
    double? maxW,
  }) => TextPainter(
    text: TextSpan(
      text: t,
      style: TextStyle(
        color: p.ink.ink,
        fontSize: size,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: maxW == null ? null : '…',
  )..layout(maxWidth: maxW ?? double.infinity);

  // The widest text of each column at [size].
  List<double> widths(double size) => [
    for (var c = 0; c < n; c++)
      [
        measure(headers[c], size, bold: true).width,
        for (final r in rows) measure(r[c], size).width,
      ].reduce(math.max),
  ];

  final avail = p.w - 4;
  var size = math.min(18.0, math.max(p.minLabel, p.h / (lines + 1) * .45));
  var cols = widths(size);
  while (size > p.minLabel &&
      cols.fold<double>(0, (a, b) => a + b + 2 * pad) > avail) {
    size = math.max(p.minLabel, size - 1);
    cols = widths(size);
  }
  final captionH = caption.isEmpty ? 0.0 : size * 1.6;
  final rowH = math.min(size * 2.2, (p.h - 4 - captionH) / lines);
  if (rowH < size) size = math.max(p.minLabel, rowH * .8);
  // Spread spare width over the columns; squeeze them in proportion when there is none.
  final natural = [for (final c in cols) c + 2 * pad];
  final total = natural.fold<double>(0, (a, b) => a + b);
  final cw = total <= avail
      ? [for (final c in natural) c + (avail - total) / n]
      : [for (final c in natural) c * avail / total];
  final tableW = cw.fold<double>(0, (a, b) => a + b);
  final left = (p.w - tableW) / 2;
  final tableH = rowH * lines;
  final top = math.max(2.0, (p.h - tableH - captionH) / 2) + captionH;
  if (caption.isNotEmpty) {
    final tp = measure(caption, size, bold: true, maxW: p.w);
    tp.paint(
      p.c,
      Offset((p.w - tp.width) / 2, top - captionH + (captionH - tp.height) / 2),
    );
  }
  p.c.drawRect(
    Rect.fromLTWH(left, top, tableW, rowH),
    p.fill(p.ink.accent.withValues(alpha: .16)),
  );
  for (var r = 0; r < lines; r++) {
    var x = left;
    for (var c = 0; c < n; c++) {
      final rc = Rect.fromLTWH(x, top + r * rowH, cw[c], rowH);
      final head = r == 0;
      final tp = measure(
        head ? headers[c] : rows[r - 1][c],
        size,
        bold: head,
        maxW: math.max(1, cw[c] - 2 * pad),
      );
      tp.paint(p.c, rc.center - Offset(tp.width / 2, tp.height / 2));
      x += cw[c];
    }
  }
  final grid = p.line(p.ink.guide, 1);
  for (var r = 1; r < lines; r++) {
    final y = top + r * rowH;
    p.c.drawLine(
      Offset(left, y),
      Offset(left + tableW, y),
      r == 1 ? p.line(p.ink.ink, 2) : grid,
    );
  }
  var x = left;
  for (var c = 0; c < n - 1; c++) {
    x += cw[c];
    p.c.drawLine(Offset(x, top), Offset(x, top + tableH), grid);
  }
  p.c.drawRect(Rect.fromLTWH(left, top, tableW, tableH), p.line(p.ink.ink, 2));
}
