import 'package:flutter/material.dart';
import 'package:tv_shell/tv_shell.dart';

import 'app.dart';
import 'profile.dart';

Future<void> main() async {
  await prepareTv('Wingy');
  // The same key as the first TV build, so its best score stays.
  final profile = TvProfile(await TvStorage.open('wingy_tv_save'))..load();
  runApp(WingyTvApp(profile: profile, page: PageBridge()));
}
