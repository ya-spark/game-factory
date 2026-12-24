import 'package:flutter/material.dart';

import '../keys/game_action.dart';
import '../keys/game_keyboard.dart';

/// TV: a titled list of big buttons chosen with the arrows and Select; Back closes it (null).
Future<String?> showTvChoices(
  BuildContext context,
  String title,
  List<(Key, String, String)> choices,
) {
  var at = 0;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, redraw) => GameKeyboard(
        onInput: (i) {
          switch (i.action) {
            case GameAction.up || GameAction.left:
              redraw(() => at = at > 0 ? at - 1 : 0);
            case GameAction.down || GameAction.right:
              redraw(() => at = at < choices.length - 1 ? at + 1 : at);
            case GameAction.action:
              if (!i.repeat) Navigator.pop(ctx, choices[at].$3);
            case GameAction.exit || GameAction.pause:
              if (!i.repeat) Navigator.pop(ctx);
            default:
              break;
          }
        },
        child: Dialog(
          backgroundColor: const Color(0xF2140B2B),
          child: Padding(
            padding: const EdgeInsets.all(20),
            // A long list shrinks to stay on the screen.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  for (var i = 0; i < choices.length; i++)
                    GestureDetector(
                      key: choices[i].$1,
                      onTap: () => Navigator.pop(ctx, choices[i].$3),
                      child: Container(
                        width: 300,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: i == at
                              ? Colors.white
                              : const Color(0x33FFFFFF),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          choices[i].$2,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: i == at
                                ? const Color(0xFF140B2B)
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
