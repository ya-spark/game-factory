import 'package:flutter_test/flutter_test.dart';
import 'package:game_exam_desk/exam_desk.dart';

DeskCalculator typed(String keys) {
  final c = DeskCalculator();
  for (final k in keys.split(' ')) {
    switch (k) {
      case '+':
        c.press(CalcOp.add);
      case '-':
        c.press(CalcOp.subtract);
      case 'x':
        c.press(CalcOp.multiply);
      case '/':
        c.press(CalcOp.divide);
      case '=':
        c.equals();
      case '.':
        c.point();
      case 'C':
        c.clear();
      case '<':
        c.backspace();
      case '±':
        c.negate();
      default:
        for (final d in k.split('')) {
          c.digit(int.parse(d));
        }
    }
  }
  return c;
}

void main() {
  test('the four operations', () {
    expect(typed('12 + 30 =').display, '42');
    expect(typed('12 - 30 =').display, '-18');
    expect(typed('7 x 6 =').display, '42');
    expect(typed('7 / 2 =').display, '3.5');
  });

  test('immediate execution: 2 + 3 x 4 = is 20', () {
    expect(typed('2 + 3 x 4 =').display, '20');
    final c = typed('2 + 3 x');
    expect(c.display, '5');
    expect(c.pending, '5 ×');
  });

  test('decimals, float noise and one decimal point', () {
    expect(typed('0 . 1 + 0 . 2 =').display, '0.3');
    expect(typed('1 . . 5').display, '1.5');
    expect(typed('. 5 x 4 =').display, '2');
    expect(typed('1 / 3 =').display, '0.3333333333');
  });

  test('divide by zero shows Error until cleared', () {
    final c = typed('5 / 0 =');
    expect(c.display, 'Error');
    c.digit(3);
    expect(c.display, '3');
    expect(typed('5 / 0 = C').display, '0');
  });

  test('backspace, sign and clear', () {
    expect(typed('123 <').display, '12');
    expect(typed('5 < <').display, '0');
    expect(typed('5 ±').display, '-5');
    expect(typed('5 ± ±').display, '5');
    expect(typed('5 x ± 2 =').display, '-10');
    expect(typed('9 + 1 C').display, '0');
    expect(typed('9 + 1 C').pending, '');
  });

  test('a new number after = starts afresh; the result can go on', () {
    expect(typed('2 + 2 = 7').display, '7');
    expect(typed('2 + 2 = + 1 =').display, '5');
  });

  test('at most 12 digits', () {
    expect(typed('1234567890123').display, '123456789012');
  });
}
