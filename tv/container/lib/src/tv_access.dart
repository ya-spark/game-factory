/// The one place that says whether a game is open. The menus ask it before they start a game, so buying the full
/// version later means one new class here and nothing else.
abstract class TvAccess {
  const TvAccess();
  bool isOpen(String gameId);
}

/// Everything is open (test builds, and until the owner decides on purchases).
class OpenAccess extends TvAccess {
  const OpenAccess();
  @override
  bool isOpen(String gameId) => true;
}
