/// The four-function calculator of Exam desk (pure Dart, hard rule 3). Immediate execution, like a simple
/// handheld calculator: `2 + 3 × 4 =` gives 20. Spec: `docs/SPEC.md`, Calculator.
library;

enum CalcOp { add, subtract, multiply, divide }

class DeskCalculator {
  /// Digits a typed number may have.
  static const int maxDigits = 12;

  String _entry = '0';
  double? _acc;
  CalcOp? _op;

  /// True right after an operator or `=`: the next digit starts a new number.
  bool _fresh = true;
  bool _error = false;

  /// What the display shows.
  String get display => _error ? 'Error' : _entry;

  /// The pending operation as a short line ("12 +"), or empty.
  String get pending => _error || _acc == null || _op == null
      ? ''
      : '${format(_acc!)} ${symbol(_op!)}';

  static String symbol(CalcOp op) => switch (op) {
    CalcOp.add => '+',
    CalcOp.subtract => '−',
    CalcOp.multiply => '×',
    CalcOp.divide => '÷',
  };

  void digit(int d) {
    if (d < 0 || d > 9) return;
    if (_error) clear();
    if (_fresh) {
      _entry = '$d';
      _fresh = false;
      return;
    }
    if (_digits(_entry) >= maxDigits) return;
    _entry = _entry == '0' ? '$d' : (_entry == '-0' ? '-$d' : '$_entry$d');
  }

  void point() {
    if (_error) clear();
    if (_fresh) {
      _entry = '0.';
      _fresh = false;
      return;
    }
    if (!_entry.contains('.')) _entry = '$_entry.';
  }

  void press(CalcOp op) {
    if (_error) return;
    if (_op != null && !_fresh) {
      _apply();
      if (_error) return;
    } else if (_op == null) {
      _acc = _value;
    }
    _op = op;
    _fresh = true;
  }

  void equals() {
    if (_error || _op == null) return;
    _apply();
    _op = null;
    _acc = null;
    _fresh = true;
  }

  void clear() {
    _entry = '0';
    _acc = null;
    _op = null;
    _fresh = true;
    _error = false;
  }

  void backspace() {
    if (_error) {
      clear();
      return;
    }
    if (_fresh) return;
    var e = _entry.substring(0, _entry.length - 1);
    if (e.isEmpty || e == '-') e = '0';
    _entry = e;
  }

  /// Changes the sign of the number on the display.
  void negate() {
    if (_error) return;
    if (_fresh && _op != null) {
      // "5 ×" then ±: the next number starts negative.
      _entry = '-0';
      _fresh = false;
      return;
    }
    if (_entry == '0') return;
    _entry = _entry.startsWith('-') ? _entry.substring(1) : '-$_entry';
  }

  double get _value => double.tryParse(_entry) ?? 0;

  void _apply() {
    final a = _acc ?? 0, b = _value;
    double r;
    switch (_op!) {
      case CalcOp.add:
        r = a + b;
      case CalcOp.subtract:
        r = a - b;
      case CalcOp.multiply:
        r = a * b;
      case CalcOp.divide:
        if (b == 0) {
          _error = true;
          return;
        }
        r = a / b;
    }
    if (!r.isFinite || r.abs() >= 1e15) {
      _error = true;
      return;
    }
    _acc = r;
    _entry = format(r);
  }

  static int _digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '').length;

  /// A result as the display shows it: no ".0", float noise rounded away (10 significant digits).
  static String format(double v) {
    if (v == 0) return '0';
    if (v == v.roundToDouble() && v.abs() < 1e12) return '${v.round()}';
    var s = v.toStringAsPrecision(10);
    if (s.contains('e')) return s;
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    return s;
  }
}
