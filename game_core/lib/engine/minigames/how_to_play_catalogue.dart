/// How-to-play text for every Craft minigame and the first-play rule (R1a). Pure Dart.
///
/// The text is written once, here, and is kept word for word in each app's `docs/SPEC.md`
/// ("How to play"). Calm, plain wording; no pressure and no people.
library;

/// Rules (1 to 3 short lines) and tips (2 or 3) of one game.
class HowToPlay {
  const HowToPlay(this.id, this.title, this.rules, this.tips);
  final String id;
  final String title;
  final List<String> rules;
  final List<String> tips;
}

abstract final class HowToPlayCatalogue {
  static HowToPlay? forGame(String id) => _byId[id];

  static List<HowToPlay> get all => _all;

  /// The ids with an entry.
  static Set<String> get ids => _byId.keys.toSet();

  static final Map<String, HowToPlay> _byId = {for (final g in _all) g.id: g};

  static const List<HowToPlay> _all = [
    HowToPlay(
      'quick_quiz',
      'Quick quiz',
      [
        'Answer the questions one by one.',
        'Pick a topic to practise one thing, or play a mixed round.',
        'After each answer you see whether it was right, and often why.',
      ],
      [
        'Take your time. There is no rush to answer.',
        'Read every answer before you choose.',
        'Play the same topic again to get better at it.',
      ],
    ),
    HowToPlay(
      'parcel_train',
      'Parcel train',
      [
        'Steer the toy train with the arrow keys, W A S D or a swipe. Pick up parcels: each one adds a wagon.',
        'In the courses, pick up the parcels the station asks for, then drive into the open station. Free ride has no station.',
        'Walls and your own wagons stop the train. You have 3 bumpers in a course; a hit with none left starts the course again.',
      ],
      [
        'Plan your turns early. You can line up two turns.',
        'The golden parcel is a bonus. A course with no bumper used gets 3 stars.',
        'Space or P pauses.',
      ],
    ),
    HowToPlay(
      'wind_up_dash',
      'Wind-up dash',
      [
        'Space or tap to jump. The toy car rolls by itself: hop over bricks and do not fall in gaps.',
        'Pick up the paper stars. Ten stars wind the spring, and a full spring bounces you off one brick.',
        'Courses have flags: a crash puts you back at the last flag for free. Reach the flag at the end for stars.',
      ],
      [
        'Jump a little before the brick, not at the last moment.',
        'Pick up most of the stars on a course for 2 or 3 stars.',
        'P or Esc pauses.',
      ],
    ),
    HowToPlay(
      'memory_match',
      'Memory match',
      [
        'Flip two cards at a time to find the matching pairs. Each pair is a question and its answer.',
        'Match every pair to finish the board.',
      ],
      [
        'Try to remember where each card is.',
        'Younger levels have no timer. Older levels add a gentle clock.',
      ],
    ),
    HowToPlay(
      'sort_bins',
      'Sort into bins',
      [
        'Put each item into the right bin. Drag it there, or tap the item and then the bin.',
        'A wrong drop never ends the round. The item stays and you try again.',
      ],
      [
        'Read the names of the bins first.',
        'Take your time. Every item gets as many tries as it needs.',
      ],
    ),
    HowToPlay(
      'domino_chain',
      'Domino chain',
      [
        'Drag the dominoes into the row, or tap a domino and then a slot, so the steps are in the right order. Then press Go.',
        'The chain topples. If it stops at a domino, that step was not next: swap it and press Go again.',
      ],
      [
        'Find the first step before you start.',
        'Use a hint if you are stuck. Older levels add a gentle timer.',
      ],
    ),
    HowToPlay(
      'word_builder',
      'Word builder',
      [
        'Build the answer from the letter tiles. Use the hint if you need it.',
        'After a miss, the correct spelling is shown.',
      ],
      [
        'Say the word to yourself as you build it.',
        'Older levels build the word and press Check.',
      ],
    ),
    HowToPlay(
      'judge_bot',
      'Judge bot',
      [
        'Judge bot reads a ticket. Is it true or false? Press TRUE (T) or FALSE (F), or tap a lamp.',
        'The stamp shows the right verdict and the bot tells you why. Press Next (Enter or Space) to go on.',
        'Older levels have a clock on the bot\'s eye, and a right answer with no explanation moves on by itself.',
      ],
      [
        'Read the whole ticket before you judge it.',
        'Look for words like always, never and only.',
        'P or Esc pauses. Space never pauses.',
      ],
    ),
    HowToPlay(
      'cloze_fix',
      'Cloze and grammar fix',
      ['Choose the word that fills the gap, or the corrected sentence.'],
      [
        'Read the sentence out loud in your head with each choice.',
        'Check the whole sentence, not just the gap.',
      ],
    ),
    HowToPlay(
      'bridge_builder',
      'Bridge builder',
      [
        'The toy robot is stuck at a gap. Build a sum from the tiles so that it equals the number on the sign.',
        'Drag a tile into a slot, or tap a tile and then a slot. Any sum that works lays a plank and the robot rolls across.',
      ],
      [
        'Start with the biggest tile that fits.',
        'A sum that is not right falls back and you can try again.',
      ],
    ),
    HowToPlay(
      'word_grid',
      'Word search and crossword',
      [
        'Choose word search or crossword on the start screen.',
        'Find the words in the grid, or fill in the crossword from the clues.',
      ],
      ['Start with the words you know best.', 'There is no need to hurry.'],
    ),
    HowToPlay(
      'shooter',
      'Shooter',
      [
        'Read the question, then tap the target with the right answer to shoot it.',
        'Targets sway from side to side. Younger levels have no timer and let you try another target.',
      ],
      [
        'Read every target before you shoot.',
        'Take a moment if the question is tricky.',
      ],
    ),
    HowToPlay(
      'balloon_pop',
      'Balloon pop',
      [
        'Read the question, then pop the balloon with the right answer.',
        'Balloons float up the screen. Younger levels have no timer.',
      ],
      [
        'Read every balloon before you pop one.',
        'Take a moment if the question is tricky.',
      ],
    ),
    HowToPlay(
      'door_runner',
      'Door runner',
      [
        'Read the question, then run through the door with the right answer.',
        'Younger levels let you try another door after a wrong one.',
      ],
      [
        'Read every door before you choose.',
        'Take a moment if the question is tricky.',
      ],
    ),
    HowToPlay(
      'tug_of_war',
      'Tug of war',
      [
        'Answer a question. A right answer pulls the rope towards you; a wrong or slow one lets it slip back.',
        'Bring the rope all the way to your end to win the round.',
        'If you see Play with a sibling, two players can take turns on one device, each with their own questions.',
      ],
      [
        'Read every answer before you choose.',
        'On the youngest level a wrong answer never pulls the rope back.',
        'Take a breath between questions. A wrong answer is just a chance to learn.',
      ],
    ),
    HowToPlay(
      'flash_review',
      'Flash review',
      [
        'Look at the card, then flip it to see the answer.',
        'Tap "I knew it" or "Not yet". Cards you miss come back to practise later.',
      ],
      [
        'Try to answer in your head before you flip.',
        'Be honest. "Not yet" just means more practice.',
      ],
    ),
    HowToPlay(
      'exam_desk',
      'Exam desk',
      [
        'Practice: answer one question, press Submit to see the worked answer, then Next. 8 of your last 10 right completes it.',
        'Revise works the same way, with questions from work you have completed.',
        'Timed test: answer in any order with Back, Next, Flag and the question grid. It is marked at the end.',
      ],
      [
        'Read the whole question and look at the figure before you answer.',
        'In a timed test the clock never stops. Check the end page for questions you have not answered.',
        'You can hide the timer if it distracts you.',
      ],
    ),
  ];
}

/// The first-play rule: the dialog opens by itself the first time a child opens a game.
abstract final class HowToPlayFirstPlay {
  /// True when the dialog should open by itself. With no child ([seen] null) nothing is
  /// stored, so the game counts as unseen.
  static bool shouldAutoShow(Set<String>? seen, String gameId) =>
      seen == null || !seen.contains(gameId);

  /// The seen set after the child closed the dialog for [gameId].
  static Set<String> markSeen(Set<String> seen, String gameId) => {
    ...seen,
    gameId,
  };
}
