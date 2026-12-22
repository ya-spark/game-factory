import 'package:flutter/material.dart';

/// The colours of Exam desk: an exam paper look of its own (deep blue bars, light grey desk, white cards).
/// Fixed on purpose: the test looks the same in a light or dark container.
abstract final class DeskColors {
  static const bar = Color(0xFF14365F);
  static const barLight = Color(0xFF24507F);
  static const desk = Color(0xFFF0F2F5);
  static const card = Colors.white;
  static const ink = Color(0xFF1C2330);
  static const muted = Color(0xFF5A6473);
  static const line = Color(0xFFB9C1CC);
  static const select = Color(0xFF1F63C6);
  static const selectSoft = Color(0xFFE3EDFB);
  static const answered = Color(0xFF14365F);
  static const notAnswered = Colors.white;
  static const notRead = Color(0xFFDCE0E6);
  static const flag = Color(0xFFD86A00);
  static const right = Color(0xFF1E7B3A);
  static const wrong = Color(0xFFB3261E);

  /// The colours of joined pairs (the badge of a left item and the right item joined to it).
  static const links = [
    Color(0xFF1F63C6),
    Color(0xFF8A4FBF),
    Color(0xFF0F8A7E),
    Color(0xFFC0571B),
    Color(0xFF9C2F62),
    Color(0xFF55741F),
  ];
}

/// The text styles of the question area (scaled by the zoom through the MediaQuery text scaler).
abstract final class DeskText {
  static const question = TextStyle(
    color: DeskColors.ink,
    fontSize: 18,
    height: 1.4,
  );
  static const answer = TextStyle(
    color: DeskColors.ink,
    fontSize: 16,
    height: 1.3,
  );
  static const small = TextStyle(color: DeskColors.muted, fontSize: 14);
  static const label = TextStyle(
    color: DeskColors.ink,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );
}

/// A white card with a thin border: options, slots, tiles.
BoxDecoration deskBox({
  bool selected = false,
  Color? border,
  Color? fill,
  double width = 1.5,
}) => BoxDecoration(
  color: fill ?? (selected ? DeskColors.selectSoft : DeskColors.card),
  borderRadius: BorderRadius.circular(8),
  border: Border.all(
    color: border ?? (selected ? DeskColors.select : DeskColors.line),
    width: selected ? 2 : width,
  ),
);
