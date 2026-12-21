class GameAchievement {
  final String id;
  final String androidPlayGamesId;
  final String title;
  final String description;
  final String iconKey;

  const GameAchievement({
    required this.id,
    required this.androidPlayGamesId,
    required this.title,
    required this.description,
    required this.iconKey,
  });
}

class AchievementCatalog {
  static const String firstWin = 'first_win';
  static const String mineStreak5 = 'mine_streak_5';
  static const String bombComeback = 'bomb_comeback';
  static const String classicSurvivor = 'classic_survivor';
  static const String soloMaster = 'solo_master';
  static const String beatHardAi = 'beat_hard_ai';
  static const String nearbyDuel = 'nearby_duel';
  static const String onlineDuel = 'online_duel';

  /// Reemplaza los valores `CgkI...` con los IDs reales de Google Play Console.
  static const List<GameAchievement> all = [
    GameAchievement(
      id: firstWin,
      androidPlayGamesId: 'CgkI_REPLACE_FIRST_WIN',
      title: 'Primera Victoria',
      description: 'Gana tu primera partida en cualquier modo PvP.',
      iconKey: 'trophy',
    ),
    GameAchievement(
      id: mineStreak5,
      androidPlayGamesId: 'CgkI_REPLACE_STREAK_5',
      title: 'Cazaminas Imparable',
      description: 'Encuentra 5 minas seguidas en un solo turno en PvP Flags.',
      iconKey: 'flame',
    ),
    GameAchievement(
      id: bombComeback,
      androidPlayGamesId: 'CgkI_REPLACE_BOMB_COMEBACK',
      title: 'Remontada Explosiva',
      description: 'Usa la bomba 5×5 y termina ganando la partida de PvP Flags.',
      iconKey: 'bomb',
    ),
    GameAchievement(
      id: classicSurvivor,
      androidPlayGamesId: 'CgkI_REPLACE_CLASSIC_SURVIVOR',
      title: 'Superviviente Clásico',
      description: 'Gana una partida de PvP Clásico.',
      iconKey: 'shield',
    ),
    GameAchievement(
      id: soloMaster,
      androidPlayGamesId: 'CgkI_REPLACE_SOLO_MASTER',
      title: 'Maestro del Solitario',
      description: 'Completa una partida en Solitario (Chico, Mediano o Grande).',
      iconKey: 'star',
    ),
    GameAchievement(
      id: beatHardAi,
      androidPlayGamesId: 'CgkI_REPLACE_BEAT_HARD_AI',
      title: 'Vencedor de la Máquina',
      description: 'Derrota a la IA en dificultad Alta.',
      iconKey: 'cpu',
    ),
    GameAchievement(
      id: nearbyDuel,
      androidPlayGamesId: 'CgkI_REPLACE_NEARBY_DUEL',
      title: 'Duelo Cercano',
      description: 'Completa una partida local sin internet por Bluetooth/Nearby.',
      iconKey: 'bluetooth',
    ),
    GameAchievement(
      id: onlineDuel,
      androidPlayGamesId: 'CgkI_REPLACE_ONLINE_DUEL',
      title: 'Competidor Global',
      description: 'Completa una partida multijugador en línea.',
      iconKey: 'globe',
    ),
  ];

  static GameAchievement? byId(String id) {
    for (final a in all) {
      if (a.id == id) return a;
    }
    return null;
  }
}
