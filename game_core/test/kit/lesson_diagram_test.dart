import 'dart:ui' show PictureRecorder;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart';
import 'package:game_core/kit/kit.dart';

Widget host(
  Widget child, {
  Brightness b = Brightness.light,
  Size size = const Size(390, 240),
}) => MaterialApp(
  theme: ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo, brightness: b),
  ),
  home: Scaffold(
    body: Center(
      child: SizedBox(width: size.width, height: size.height, child: child),
    ),
  ),
);

void main() {
  for (final k in lessonDiagramKinds) {
    for (final w in [390.0, 844.0]) {
      testWidgets(
        '$k draws its sample at $w px (light and dark) without an exception',
        (t) async {
          for (final b in Brightness.values) {
            await t.pumpWidget(
              host(
                LessonDiagramView(
                  LessonDiagram(k, lessonDiagramSamples[k]!, 'alt text for $k'),
                ),
                b: b,
                size: Size(w, 240),
              ),
            );
            expect(t.takeException(), isNull);
            expect(find.bySemanticsLabel('alt text for $k'), findsOneWidget);
          }
        },
      );
    }
  }

  test(
    'data_table paints a full table (6 columns, 10 rows) without failing',
    () {
      const ink = LessonInk(
        ink: Colors.black,
        fill: Colors.grey,
        accent: Colors.blue,
        highlight: Colors.red,
        guide: Colors.grey,
      );
      final big = {
        'headers': ['Column one', 'B', 'C', 'D', 'E', 'Last column here'],
        'rows': [
          for (var r = 0; r < 10; r++)
            [r, 'cell $r', 1.5 * r, 'a long label of text', -r, 99999],
        ],
        'caption': 'A big table',
      };
      for (final data in [lessonDiagramSamples['data_table']!, big]) {
        for (final size in [const Size(300, 220), const Size(900, 320)]) {
          final rec = PictureRecorder();
          final painter = LessonDiagramPainter('data_table', data, ink, 12);
          painter.paint(Canvas(rec), size);
          expect(painter.failed, isFalse, reason: '$size');
        }
      }
    },
  );

  test('bad data draws nothing and does not throw', () {
    final rec = PictureRecorder();
    final canvas = Canvas(rec);
    const ink = LessonInk(
      ink: Colors.black,
      fill: Colors.grey,
      accent: Colors.blue,
      highlight: Colors.red,
      guide: Colors.grey,
    );
    final bad = <String, Map<String, dynamic>>{
      'fraction_bar': {'parts': 0, 'shaded': 3},
      'grid_array': {'rows': 0, 'cols': 3, 'shaded': 1},
      'number_line': {'min': 5, 'max': 1, 'step': 1},
      'angle': {'angles': 'x'},
      'bar_chart': {
        'categories': ['a'],
        'values': [],
      },
      'ratio_blocks': {'rows': []},
      'shape_dims': {'shape': 'hexagon', 'sides': []},
      'fraction_circle': {'parts': 99, 'shaded': 1},
      'pie_chart': {'slices': []},
      'dot_plot': {
        'min': 1,
        'max': 2,
        'values': [1],
      },
      'balance': {'left': [], 'right': []},
      'tile_pattern': {'terms': []},
      'factor_tree': {'n': 7},
      'coord_plane': {'range': 0},
      'coins_notes': {'items': []},
      'price_compare': {'a': {}, 'b': {}},
      'spinner_dice': {'sectors': []},
      'probability_bar': {'marks': 'x'},
      'clock_face': {'hour': 40, 'minute': 99},
      'rate_table': {'rows': []},
      'unknown_kind': {},
    };
    for (final e in bad.entries) {
      final p = LessonDiagramPainter(e.key, e.value, ink);
      expect(
        () => p.paint(canvas, const Size(300, 200)),
        returnsNormally,
        reason: e.key,
      );
    }
  });
}
