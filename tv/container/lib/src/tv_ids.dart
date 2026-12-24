import 'package:flutter/widgets.dart';

/// Test ids of the TV menus.
abstract final class TvIds {
  static const home = Key('tv.home');
  static const play = Key('tv.play');
  static const settings = Key('tv.settings');
  static const settingsScreen = Key('tv.settings.screen');
  static const yearsScreen = Key('tv.years.screen');
  static const changeYear = Key('tv.change_year');
  static const subjectScreen = Key('tv.subject.screen');
  static const activityScreen = Key('tv.activity.screen');
  static const lesson = Key('tv.lesson');
  static const mixed = Key('tv.mixed');
  static const retry = Key('tv.retry');
  static Key game(String id) => Key('tv.game.$id');
  static Key subject(String id) => Key('tv.subject.$id');
  static Key topic(String id) => Key('tv.topic.$id');
  static Key year(int y) => Key('tv.year.$y');
  static Key setting(String id) => Key('tv.setting.$id');
}
