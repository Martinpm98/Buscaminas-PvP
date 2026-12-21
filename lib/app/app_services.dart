import '../core/storage/preferences_service.dart';
import '../services/ads/ad_service.dart';
import '../services/play_games/play_games_service.dart';

class AppServices {
  final PreferencesService prefs;
  final PlayGamesService playGames;
  final AdService ads;

  AppServices({
    required this.prefs,
    required this.playGames,
    required this.ads,
  });

  static AppServices create() {
    final prefs = PreferencesService();
    return AppServices(
      prefs: prefs,
      playGames: PlayGamesService(prefs),
      ads: AdService(),
    );
  }

  Future<void> init() async {
    await prefs.init();
    await Future.wait([
      playGames.init(),
      ads.init(),
    ]);
  }
}
