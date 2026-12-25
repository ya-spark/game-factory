import 'package:flutter/material.dart';

import 'shell_types.dart';

class ShellRewardDay {
  const ShellRewardDay({
    required this.icon,
    required this.label,
    required this.done,
    required this.today,
  });
  final Widget icon;
  final String label;
  final bool done;
  final bool today;
}

class ShellRewardColors {
  const ShellRewardColors({
    required this.bar,
    required this.ink,
    required this.done,
    required this.today,
    required this.other,
    required this.claim,
    this.card = Colors.white,
    this.doneCard = const Color(0xFFD9F9E6),
  });
  final Color bar;
  final Color ink;
  final Color done;
  final Color today;
  final Color other;
  final Color claim;

  /// The day card's surface, and its surface once claimed (dark themes pass their own).
  final Color card;
  final Color doneCard;
}

/// The seven-day reward cycle. The claim button is pinned above the system bar.
class PhoneDailyRewardPage extends StatelessWidget {
  const PhoneDailyRewardPage({
    super.key,
    required this.listenable,
    required this.days,
    required this.available,
    required this.claim,
    required this.background,
    required this.colors,
    this.streak,
  });
  final Listenable listenable;
  final List<ShellRewardDay> Function() days;
  final bool Function() available;

  /// Claims today's reward and returns the message to show, or null.
  final Future<String?> Function() claim;
  final Wrap1 background;
  final ShellRewardColors colors;

  /// The streak chip, or null when streaks are off.
  final Widget? Function()? streak;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        '\u{1F381} Daily reward',
        style: TextStyle(fontWeight: FontWeight.w900),
      ),
      backgroundColor: colors.bar,
      foregroundColor: Colors.white,
    ),
    body: background(
      SafeArea(
        child: ListenableBuilder(
          listenable: listenable,
          builder: (context, _) {
            final width = ((MediaQuery.sizeOf(context).width - 32 - 24) / 4)
                .clamp(60.0, 110.0);
            final chip = streak?.call();
            final canClaim = available();
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        ?chip,
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final (i, d) in days().indexed)
                              SizedBox(
                                width: width,
                                height: width / 0.8,
                                child: _day(i, d),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: SizedBox(
                    width: double.infinity,
                    height: 60,
                    child: FilledButton(
                      key: const Key('daily.claim'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.claim,
                        foregroundColor: Colors.white,
                        textStyle: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: canClaim
                          ? () async {
                              final message = await claim();
                              if (message != null && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(message)),
                                );
                              }
                            }
                          : null,
                      child: Text(canClaim ? 'Claim' : 'Come back tomorrow'),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _day(int i, ShellRewardDay d) {
    final top = d.done ? colors.done : (d.today ? colors.today : colors.other);
    return Container(
      key: Key('daily.day.$i'),
      decoration: BoxDecoration(
        color: d.done ? colors.doneCard : colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: top, width: d.today ? 4 : 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: top,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Day ${i + 1}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: d.today ? colors.ink : Colors.white,
              ),
            ),
          ),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  d.icon,
                  Text(
                    d.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                    ),
                  ),
                  if (d.done)
                    Icon(Icons.check_circle, size: 18, color: colors.done),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
