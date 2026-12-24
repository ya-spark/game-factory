import 'package:tv_shell/tv_shell.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'profile.dart';

Future<void> main() async {
  await prepareTv('Block Fall');
  final profile = TvProfile(await TvStorage.open('blockfall_tv_save'))..load();
  runApp(BlockfallTvApp(profile: profile, page: PageBridge()));
}
