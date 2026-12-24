import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

/// What every TV app's `main` does before it builds its app.
Future<void> prepareTv(String title) async {
  WidgetsFlutterBinding.ensureInitialized();
  // The Fire TV page is a file, where the browser refuses address changes. Does nothing on Android.
  setUrlStrategy(null);
  SystemChrome.setApplicationSwitcherDescription(
    ApplicationSwitcherDescription(label: title),
  );
}
