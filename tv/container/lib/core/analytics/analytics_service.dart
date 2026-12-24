/// The TV apps collect nothing; the shared games may still call this.
class AnalyticsService {
  const AnalyticsService();
  void logEvent(String name, [Map<String, Object?> params = const {}]) {}
}
