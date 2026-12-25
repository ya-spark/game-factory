import 'package:flutter/material.dart';

import 'shell_types.dart';

class ShellChallenge {
  const ShellChallenge({
    required this.description,
    required this.progress,
    required this.target,
    required this.reward,
    required this.claimed,
    required this.claimKey,
    required this.onClaim,
  });
  final String description;
  final int progress;
  final int target;
  final int reward;
  final bool claimed;
  final Key claimKey;

  /// Null while the challenge cannot be claimed.
  final VoidCallback? onClaim;
}

class ShellAchievement {
  const ShellAchievement({
    required this.id,
    required this.title,
    required this.description,
    required this.value,
    required this.target,
    required this.reward,
    required this.unlocked,
    required this.onShare,
  });
  final String id;
  final String title;
  final String description;
  final int value;
  final int target;
  final int reward;
  final bool unlocked;
  final Future<void> Function(BuildContext context) onShare;
}

class ShellChallengeColors {
  const ShellChallengeColors({
    required this.ink,
    required this.pending,
    required this.done,
    required this.claim,
    required this.locked,
  });
  final Color ink;
  final Color pending;
  final Color done;
  final Color claim;
  final Color locked;
}

/// Daily challenges and achievements. A null list hides that section.
class PhoneChallengesPage extends StatelessWidget {
  const PhoneChallengesPage({
    super.key,
    required this.listenable,
    required this.challenges,
    required this.achievements,
    required this.background,
    required this.colors,
    this.barForeground,
  });
  final Listenable listenable;
  final List<ShellChallenge>? Function() challenges;
  final List<ShellAchievement>? Function() achievements;
  final Wrap1 background;
  final ShellChallengeColors colors;
  final Color? barForeground;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: barForeground,
      elevation: 0,
      title: const Text(
        '\u{1F3C6} Challenges',
        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 26),
      ),
    ),
    body: background(
      SafeArea(
        child: ListenableBuilder(
          listenable: listenable,
          builder: (context, _) {
            final daily = challenges();
            final all = achievements();
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, kToolbarHeight, 16, 24),
              children: [
                if (daily != null) ...[
                  _heading(context, 'Daily challenges'),
                  for (final (i, c) in daily.indexed) _challenge(i, c),
                  const SizedBox(height: 16),
                ],
                if (all != null) ...[
                  _heading(context, 'Achievements'),
                  for (final a in all) _achievement(a),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _heading(BuildContext context, String text) => Text(
    text,
    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w900,
      color: Colors.white,
      shadows: [Shadow(color: colors.ink, offset: const Offset(0, 2))],
    ),
  );

  BoxDecoration _card(Color accent) => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: accent, width: 4),
    boxShadow: const [
      BoxShadow(color: Colors.black26, offset: Offset(0, 4), blurRadius: 6),
    ],
  );

  Widget _challenge(int i, ShellChallenge c) => Container(
    key: Key('challenge.tile.$i'),
    margin: const EdgeInsets.symmetric(vertical: 6),
    padding: const EdgeInsets.all(14),
    decoration: _card(c.claimed ? colors.done : colors.pending),
    child: Row(
      children: [
        Text(
          c.claimed ? '\u2705' : '\u{1F3AF}',
          style: const TextStyle(fontSize: 32),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.description,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  minHeight: 12,
                  color: colors.done,
                  backgroundColor: Colors.black12,
                  value: (c.progress / c.target).clamp(0, 1).toDouble(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (c.claimed)
          Icon(Icons.check_circle, color: colors.done, size: 40)
        else
          SizedBox(
            height: 52,
            child: FilledButton(
              key: c.claimKey,
              style: FilledButton.styleFrom(
                backgroundColor: colors.claim,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                textStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              onPressed: c.onClaim,
              child: Text('\u{1FA99} +${c.reward}'),
            ),
          ),
      ],
    ),
  );

  Widget _achievement(ShellAchievement a) => Container(
    key: Key('achievement.${a.id}'),
    margin: const EdgeInsets.symmetric(vertical: 6),
    padding: const EdgeInsets.all(12),
    decoration: _card(a.unlocked ? colors.pending : colors.locked),
    child: Row(
      children: [
        Text(
          a.unlocked ? '\u{1F3C5}' : '\u{1F512}',
          style: const TextStyle(fontSize: 30),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                a.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: colors.ink,
                ),
              ),
              Text(
                '${a.description}  (${a.value.clamp(0, a.target)}/${a.target})',
                style: TextStyle(color: colors.ink),
              ),
            ],
          ),
        ),
        if (a.unlocked)
          Builder(
            builder: (ctx) => IconButton(
              key: Key('achievement.share.${a.id}'),
              tooltip: 'Share',
              icon: Icon(Icons.share, color: colors.ink),
              onPressed: () => a.onShare(ctx),
            ),
          ),
        Text(
          '\u{1FA99} +${a.reward}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: colors.ink,
          ),
        ),
      ],
    ),
  );
}
