import 'package:flutter/foundation.dart';
import 'package:games_services/games_services.dart';

import '../../core/models/achievement.dart';
import '../../core/storage/preferences_service.dart';

/// Integración con Google Play Games Services v2:
/// - Inicio de sesión automático / manual.
/// - Desbloqueo de logros sincronizados localmente y en Google Play Games.
/// - Apertura de la interfaz oficial de logros de Google Play Games.
class PlayGamesService extends ChangeNotifier {
  final PreferencesService _prefs;

  bool _isSignedIn = false;
  String? _playerName;
  Set<String> _unlockedLocalIds = {};
  String? _lastError;

  PlayGamesService(this._prefs);

  bool get isSignedIn => _isSignedIn;
  String? get playerName => _playerName;
  Set<String> get unlockedIds => Set.unmodifiable(_unlockedLocalIds);
  String? get lastError => _lastError;

  Future<void> init() async {
    _unlockedLocalIds = await _prefs.getUnlockedAchievements();
    notifyListeners();
    // Intento silencioso al iniciar (no bloquea si aún no hay IDs reales de Play Console).
    await signIn(silent: true);
  }

  Future<bool> signIn({bool silent = false}) async {
    try {
      _lastError = null;
      await GamesServices.signIn();
      _isSignedIn = await GamesServices.isSignedIn;
      if (_isSignedIn) {
        final name = await GamesServices.getPlayerName();
        if (name != null && name.isNotEmpty) {
          _playerName = name;
          await _prefs.setPlayerName(name);
        }
      }
      notifyListeners();
      return _isSignedIn;
    } catch (e) {
      _isSignedIn = false;
      if (!silent) {
        _lastError =
            'No se pudo iniciar sesión en Google Play Games. Verifica tu configuración en Play Console.';
      }
      notifyListeners();
      return false;
    }
  }

  Future<bool> unlockAchievement(String localId) async {
    final newlyUnlocked = await _prefs.markAchievementUnlocked(localId);
    _unlockedLocalIds = await _prefs.getUnlockedAchievements();
    notifyListeners();

    final item = AchievementCatalog.byId(localId);
    if (_isSignedIn &&
        item != null &&
        !item.androidPlayGamesId.contains('REPLACE')) {
      try {
        await GamesServices.unlock(
          achievement: Achievement(androidID: item.androidPlayGamesId),
        );
      } catch (_) {
        // Mantener el logro desbloqueado localmente si falla la red
      }
    }
    return newlyUnlocked;
  }

  /// Abre la pantalla oficial de Logros de Google Play Games.
  Future<bool> showOfficialAchievements() async {
    try {
      if (!_isSignedIn) {
        final ok = await signIn();
        if (!ok) return false;
      }
      await GamesServices.showAchievements();
      return true;
    } catch (_) {
      return false;
    }
  }
}
