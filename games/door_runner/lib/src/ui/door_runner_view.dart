/// What the Door runner UI components draw. Plain data: the rules (pure Dart) fill it in,
/// the widgets never decide anything.
library;

enum DoorMark { idle, wrong, right }

class DoorView {
  const DoorView(this.label, {this.mark = DoorMark.idle});
  final String label;
  final DoorMark mark;
}

class DoorRunnerView {
  const DoorRunnerView({
    required this.question,
    required this.doors,
    required this.lane,
    this.approach = 0,
    this.travel = 0,
    this.dazed = false,
    this.recent,
    this.score = 0,
    this.streak,
    this.paused = false,
    this.answered = false,
    this.world = 0,
    this.speed = 1,
    this.rush = 0,
    this.lane2,
    this.locked1 = false,
    this.locked2 = false,
  });

  final String question;
  final List<DoorView> doors;

  /// The runner's lane, 0 to doors.length - 1.
  final int lane;

  /// How far the doors have come, 0 (top) to 1 (at the runner line).
  final double approach;

  /// Total door travel since the run began (the state's `travel`): the floor lines move with it, so they keep the doors'
  /// speed. 0 with reduced motion.
  final double travel;

  /// A wrong door ended the question (older level): the runner is dazed, with stars over its head. Static state, so
  /// it also shows with reduced motion; the bounce and the circling are the fx's.
  final bool dazed;

  /// The last answers of the run, oldest first, at most 10 (true = right): the "N of last 10" cue. Null: no cue (race).
  final List<bool>? recent;
  final int score;

  /// Streak shown in the top strip; null at the younger level.
  final int? streak;
  final bool paused;
  final bool answered;

  /// Which look the scene has (0 dusk, 1 aurora, 2 ember); changes as the run goes on, like
  /// Wingy's palettes.
  final int world;

  /// 1 normally, 0.4 while Down is held; drives the runner's stride (the floor follows [travel]).
  final double speed;

  /// How far the runner has rushed up to its door: 0 at the runner line, 1 at the door's foot.
  final double rush;

  /// Race: the second runner's lane (player 2); null in a one-player game. [lane] is player 1's.
  final int? lane2;
  final bool locked1;
  final bool locked2;
  bool get race => lane2 != null;

  DoorRunnerView copyWith({
    int? lane,
    double? approach,
    double? travel,
    bool? paused,
    List<DoorView>? doors,
    double? speed,
    int? world,
    double? rush,
  }) => DoorRunnerView(
    question: question,
    doors: doors ?? this.doors,
    lane: lane ?? this.lane,
    approach: approach ?? this.approach,
    travel: travel ?? this.travel,
    dazed: dazed,
    recent: recent,
    score: score,
    streak: streak,
    paused: paused ?? this.paused,
    answered: answered,
    world: world ?? this.world,
    speed: speed ?? this.speed,
    rush: rush ?? this.rush,
    lane2: lane2,
    locked1: locked1,
    locked2: locked2,
  );
}
