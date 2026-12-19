import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/kit/keys/key_labels.dart';

void main() {
  test('keyboard tips show only where the shorter side is 600 dp or more', () {
    expect(keyHintsVisibleFor(const Size(390, 844)), isFalse);
    expect(
      keyHintsVisibleFor(const Size(844, 390)),
      isFalse,
      reason: 'phone landscape',
    );
    expect(keyHintsVisibleFor(const Size(1280, 720)), isTrue);
    expect(keyHintsVisibleFor(const Size(1024, 768)), isTrue);
    expect(keyHintsVisibleFor(const Size(800, 600)), isTrue);
    expect(keyHintsVisibleFor(const Size(599, 900)), isFalse);
  });

  testWidgets('hintedLabel prints the key on a laptop and not on a phone', (
    t,
  ) async {
    late String label;
    Future<void> at(Size s) async {
      t.view.physicalSize = s;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              label = hintedLabel(c, 'Done', 'Esc');
              return const SizedBox();
            },
          ),
        ),
      );
    }

    await at(const Size(1280, 720));
    expect(label, 'Done (Esc)');
    await at(const Size(390, 844));
    expect(label, 'Done');
  });
}
