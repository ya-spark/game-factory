import 'package:flutter/material.dart';
import 'package:tv_shell/tv_shell.dart';

import 'app.dart';
import 'profile.dart';

Future<void> main() async {
  await prepareTv('Block Puzzle');
  final profile = TvProfile(await TvStorage.open('block_puzzle_tv_save'))
    ..load();
  runApp(BlockPuzzleTvApp(profile: profile, page: PageBridge()));
}
