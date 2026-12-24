import 'package:flutter/services.dart';

/// The page around the game (games-firestick's tv_page.js). Where there is none (Android TV, tests) leaving the app is
/// done by the platform and nothing is measured.
class PageBridge {
  void exitApp() => SystemNavigator.pop();
  void startMeasuring(String label) {}
}
