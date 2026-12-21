import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/models/achievement.dart';

/// Sección de Logros integrada con Google Play Games Services:
/// muestra los logros obtenidos y pendientes, más el acceso directo a la UI oficial de Google.
class AchievementsScreen extends StatelessWidget {
  final AppServices services;

  const AchievementsScreen({super.key, required this.services});

  IconData _iconFor(String key) {
    switch (key) {
      case 'trophy':
        return Icons.emoji_events_rounded;
      case 'flame':
        return Icons.local_fire_department_rounded;
      case 'bomb':
        return Icons.crisis_alert_rounded;
      case 'shield':
        return Icons.shield_rounded;
      case 'star':
        return Icons.star_rounded;
      case 'cpu':
        return Icons.smart_toy_rounded;
      case 'bluetooth':
        return Icons.bluetooth_rounded;
      case 'globe':
        return Icons.public_rounded;
      default:
        return Icons.workspace_premium_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Logros')),
      body: ListenableBuilder(
        listenable: services.playGames,
        builder: (context, _) {
          final unlocked = services.playGames.unlockedIds;
          final obtained = AchievementCatalog.all
              .where((a) => unlocked.contains(a.id))
              .toList();
          final pending = AchievementCatalog.all
              .where((a) => !unlocked.contains(a.id))
              .toList();

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.emoji_events_rounded,
                            color: AppColors.accentGold,
                            size: 34,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${obtained.length} de ${AchievementCatalog.all.length} logros',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  services.playGames.isSignedIn
                                      ? 'Conectado a Google Play Games'
                                      : 'Sincronización local · Inicia sesión en Play Games',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white60,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () async {
                          final ok = await services.playGames
                              .showOfficialAchievements();
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Conecta tu Project ID en Google Play Console para abrir la vista oficial de Play Games.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.sports_esports_rounded),
                        label: const Text('Ver logros en Google Play Games'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Obtenidos (${obtained.length})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.accentGreen,
                ),
              ),
              const SizedBox(height: 8),
              if (obtained.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Aún no has desbloqueado logros. ¡Juega tu primera partida!',
                    style: TextStyle(color: Colors.white54),
                  ),
                )
              else
                ...obtained.map(
                  (a) => _AchievementTile(
                    achievement: a,
                    icon: _iconFor(a.iconKey),
                    unlocked: true,
                  ),
                ),
              const SizedBox(height: 18),
              Text(
                'Pendientes (${pending.length})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 8),
              ...pending.map(
                (a) => _AchievementTile(
                  achievement: a,
                  icon: _iconFor(a.iconKey),
                  unlocked: false,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  final GameAchievement achievement;
  final IconData icon;
  final bool unlocked;

  const _AchievementTile({
    required this.achievement,
    required this.icon,
    required this.unlocked,
  });

  @override
  Widget build(BuildContext context) {
    final accent = unlocked ? AppColors.accentGold : Colors.white38;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: accent.withValues(alpha: 0.16),
            child: Icon(icon, color: accent),
          ),
          title: Text(
            achievement.title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: unlocked ? Colors.white : Colors.white70,
            ),
          ),
          subtitle: Text(
            achievement.description,
            style: const TextStyle(fontSize: 13, color: Colors.white60),
          ),
          trailing: Icon(
            unlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
            color: unlocked ? AppColors.accentGreen : Colors.white38,
          ),
        ),
      ),
    );
  }
}
