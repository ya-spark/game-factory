import 'package:flutter/widgets.dart';

import '../src/tv_access.dart';
import '../src/tv_speech.dart';
import 'ads/ad_service.dart';
import 'analytics/analytics_service.dart';
import 'profile/profile_store.dart';
import 'share/share_service.dart';

class ServicesConfig {
  const ServicesConfig();
  RetentionConfig get retention => const RetentionConfig();
}

/// The TV app's services. The class and field names are the ones the shared game adapters use.
class Services {
  const Services({
    required this.profile,
    this.speech = const NoTvSpeech(),
    this.access = const OpenAccess(),
  });

  final ProfileStore profile;
  final TvSpeech speech;

  /// Which games are open: all of them for now (see [TvAccess]).
  final TvAccess access;
  ServicesConfig get config => const ServicesConfig();
  AdService get ads => const AdService();
  AnalyticsService get analytics => const AnalyticsService();
  ShareService get share => const ShareService();
}

class ServicesScope extends InheritedWidget {
  const ServicesScope({
    super.key,
    required this.services,
    required super.child,
  });
  final Services services;

  static Services of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ServicesScope>()!.services;

  @override
  bool updateShouldNotify(ServicesScope old) => old.services != services;
}
