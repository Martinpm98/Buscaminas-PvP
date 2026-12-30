import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_mode.dart';

/// Persistencia local para:
/// - Preferencia "No volver a mostrar" reglas por cada modo de juego.
/// - Mejores tiempos del modo Solitario (Chico, Mediano, Grande).
/// - Logros desbloqueados localmente (sincronizados con Google Play Games).
/// - Nombre de jugador para multijugador local/online.
class PreferencesService {
  static const _unlockedAchievementsKey = 'unlocked_achievements';
  static const _playerNameKey = 'player_name';
  static const _soundEnabledKey = 'sound_enabled';
  static const _selectedAvatarKey = 'selected_avatar_id';

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<SharedPreferences> _ensurePrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<bool> shouldShowRules(GameMode mode) async {
    final prefs = await _ensurePrefs();
    return !(prefs.getBool(mode.rulesKey) ?? false);
  }

  Future<void> setHideRules(GameMode mode, bool hide) async {
    final prefs = await _ensurePrefs();
    await prefs.setBool(mode.rulesKey, hide);
  }

  Future<int?> getBestSoloSeconds(BoardSize size) async {
    final prefs = await _ensurePrefs();
    return prefs.getInt('best_solo_${size.name}');
  }

  Future<bool> saveBestSoloSecondsIfBetter(BoardSize size, int seconds) async {
    final prefs = await _ensurePrefs();
    final key = 'best_solo_${size.name}';
    final current = prefs.getInt(key);
    if (current == null || seconds < current) {
      await prefs.setInt(key, seconds);
      return true;
    }
    return false;
  }

  Future<Set<String>> getUnlockedAchievements() async {
    final prefs = await _ensurePrefs();
    final list = prefs.getStringList(_unlockedAchievementsKey) ?? const [];
    return list.toSet();
  }

  Future<bool> markAchievementUnlocked(String achievementId) async {
    final prefs = await _ensurePrefs();
    final current = (prefs.getStringList(_unlockedAchievementsKey) ?? const []).toSet();
    if (current.contains(achievementId)) return false;
    current.add(achievementId);
    await prefs.setStringList(_unlockedAchievementsKey, current.toList());
    return true;
  }

  Future<String> getPlayerName() async {
    final prefs = await _ensurePrefs();
    return prefs.getString(_playerNameKey) ?? 'Jugador';
  }

  Future<void> setPlayerName(String name) async {
    final prefs = await _ensurePrefs();
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) {
      await prefs.setString(_playerNameKey, trimmed);
    }
  }

  Future<bool> isSoundEnabled() async {
    final prefs = await _ensurePrefs();
    return prefs.getBool(_soundEnabledKey) ?? true;
  }

  Future<void> setSoundEnabled(bool enabled) async {
    final prefs = await _ensurePrefs();
    await prefs.setBool(_soundEnabledKey, enabled);
  }

  Future<String?> getSelectedAvatarId() async {
    final prefs = await _ensurePrefs();
    return prefs.getString(_selectedAvatarKey);
  }

  Future<void> setSelectedAvatarId(String? avatarId) async {
    final prefs = await _ensurePrefs();
    if (avatarId == null || avatarId.isEmpty) {
      await prefs.remove(_selectedAvatarKey);
    } else {
      await prefs.setString(_selectedAvatarKey, avatarId);
    }
  }
}
