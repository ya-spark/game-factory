/// There are no ads on TV. The shared game adapters still ask for one before a second chance, and get it for free.
library;

enum RewardedPlacement { revive }

class AdService {
  const AdService();
  Future<bool> showRewarded(RewardedPlacement placement) async => true;
}

/// Named by the adapters for their tests.
typedef FakeAdService = AdService;
