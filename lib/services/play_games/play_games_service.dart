import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:games_services/games_services.dart';

import '../../core/models/achievement.dart';
import '../../core/storage/preferences_service.dart';

/// Integración con Google Play Games Services v2 y perfil de usuario:
/// - Inicio de sesión automático / manual y carga de foto de perfil de Google.
/// - Selección de avatar predeterminado (o foto de Google / ícono por defecto).
/// - Desbloqueo de logros sincronizados localmente y en Google Play Games.
class PlayGamesService extends ChangeNotifier {
  final PreferencesService _prefs;

  bool _isSignedIn = false;
  String? _playerName;
  Uint8List? _playerPhotoBytes;
  String? _selectedAvatarId;
  Set<String> _unlockedLocalIds = {};
  String? _lastError;

  PlayGamesService(this._prefs);

  bool get isSignedIn => _isSignedIn;
  String? get playerName => _playerName;
  Uint8List? get playerPhotoBytes => _playerPhotoBytes;
  String? get selectedAvatarId => _selectedAvatarId;
  Set<String> get unlockedIds => Set.unmodifiable(_unlockedLocalIds);
  String? get lastError => _lastError;

  Future<void> init() async {
    _unlockedLocalIds = await _prefs.getUnlockedAchievements();
    _selectedAvatarId = await _prefs.getSelectedAvatarId();
    notifyListeners();
    // Intento silencioso al iniciar (no bloquea si aún no hay IDs reales de Play Console).
    await signIn(silent: true);
  }

  Future<void> setSelectedAvatar(String? avatarId) async {
    _selectedAvatarId = avatarId;
    await _prefs.setSelectedAvatarId(avatarId);
    notifyListeners();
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
        await _loadPlayerPhoto();
      }
      notifyListeners();
      return _isSignedIn;
    } catch (e) {
      _isSignedIn = false;
      if (!silent) {
        _lastError =
            'No se pudo vincular con Google Play Games. Verifica tu configuración en Play Console.';
      }
      notifyListeners();
      return false;
    }
  }

  Future<void> _loadPlayerPhoto() async {
    try {
      String? b64 = await GamesServices.getPlayerHiResImage();
      b64 ??= await GamesServices.getPlayerIconImage();
      if (b64 != null && b64.isNotEmpty) {
        final cleaned = b64.replaceAll(RegExp(r'\s+'), '');
        _playerPhotoBytes = base64Decode(cleaned);
      }
    } catch (_) {
      // Si no se puede decodificar la imagen, mantener fallback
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
