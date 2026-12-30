import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/models/achievement.dart';
import '../../core/models/game_mode.dart';
import '../../core/models/player_avatar.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/msn_flags_board.dart';
import '../widgets/profile_sheet.dart';
import 'achievements_screen.dart';
import 'mode_setup_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppServices services;

  const HomeScreen({super.key, required this.services});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _playerName = 'Jugador';

  @override
  void initState() {
    super.initState();
    _loadPlayerName();
  }

  Future<void> _loadPlayerName() async {
    final name = await widget.services.prefs.getPlayerName();
    if (mounted) setState(() => _playerName = name);
  }

  void _openProfileSheet() {
    showPlayerProfileSheet(
      context,
      widget.services,
      currentName: _playerName,
      onNameUpdated: _loadPlayerName,
    );
  }

  void _openMode(GameMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ModeSetupScreen(
          services: widget.services,
          mode: mode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 22,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Encabezado con ícono de app y botón de usuario/perfil + Play Games
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          MsnPalette.hiddenTopLeft,
                                          MsnPalette.hiddenBottomRight,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: MsnPalette.hiddenBevelLight,
                                        width: 1.4,
                                      ),
                                    ),
                                    child: const CustomPaint(
                                      painter: MsnWavingFlagPainter(
                                        primary: MsnPalette.p1Blue,
                                        highlight: MsnPalette.p1BlueLight,
                                        shadow: MsnPalette.p1BlueDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Buscaminas PvP',
                                          style: TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                        Text(
                                          'Hola, $_playerName',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.white60,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Botón de usuario con foto de Google / avatar predeterminado / ícono por defecto
                                  ListenableBuilder(
                                    listenable: widget.services.playGames,
                                    builder: (context, _) {
                                      final pg = widget.services.playGames;
                                      return Tooltip(
                                        message: 'Perfil y Play Games',
                                        child: InkWell(
                                          onTap: _openProfileSheet,
                                          borderRadius:
                                              BorderRadius.circular(24),
                                          child: Stack(
                                            clipBehavior: Clip.none,
                                            children: [
                                              PlayerAvatarWidget(
                                                selectedAvatarId:
                                                    pg.selectedAvatarId,
                                                googlePhotoBytes:
                                                    pg.playerPhotoBytes,
                                                size: 40,
                                                borderColor: pg.isSignedIn
                                                    ? AppColors.accentGreen
                                                    : AppColors.border,
                                                fallback: Container(
                                                  width: 40,
                                                  height: 40,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: AppColors.surface,
                                                    border: Border.all(
                                                      color: AppColors.border,
                                                    ),
                                                  ),
                                                  child: const Icon(
                                                    Icons
                                                        .person_outline_rounded,
                                                    size: 22,
                                                  ),
                                                ),
                                              ),
                                              if (pg.isSignedIn)
                                                Positioned(
                                                  right: -1,
                                                  bottom: -1,
                                                  child: Container(
                                                    width: 13,
                                                    height: 13,
                                                    decoration: BoxDecoration(
                                                      color:
                                                          AppColors.accentGreen,
                                                      shape: BoxShape.circle,
                                                      border: Border.all(
                                                        color: AppColors.bg,
                                                        width: 2,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              const Text(
                                'Modos de juego',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 10),
                              // Cuadrícula 2 columnas para los modos PvP (sin necesidad de scroll)
                              Row(
                                children: [
                                  Expanded(
                                    child: _CompactPvpCard(
                                      mode: GameMode.pvpFlags,
                                      icon: Icons.flag_rounded,
                                      accent: AppColors.player1,
                                      badge: 'ESTILO MSN',
                                      onTap: () => _openMode(GameMode.pvpFlags),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _CompactPvpCard(
                                      mode: GameMode.pvpClassic,
                                      icon: Icons.bolt_rounded,
                                      accent: AppColors.player2,
                                      badge: 'DUELO DIRECTO',
                                      onTap: () =>
                                          _openMode(GameMode.pvpClassic),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              // Tarjeta compacta horizontal para Solitario
                              _CompactHorizontalCard(
                                title: GameMode.solo.title,
                                subtitle: 'Chico · Mediano · Grande',
                                icon: Icons.grid_on_rounded,
                                accent: AppColors.accentGreen,
                                onTap: () => _openMode(GameMode.solo),
                              ),
                              const SizedBox(height: 12),
                              // Sección de Logros siempre visible sin hacer scroll
                              ListenableBuilder(
                                listenable: widget.services.playGames,
                                builder: (context, _) {
                                  final count = widget
                                      .services.playGames.unlockedIds.length;
                                  final total = AchievementCatalog.all.length;
                                  return _CompactHorizontalCard(
                                    title: 'Logros',
                                    subtitle:
                                        '$count de $total obtenidos · Google Play Games',
                                    icon: Icons.emoji_events_rounded,
                                    accent: AppColors.accentGold,
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => AchievementsScreen(
                                            services: widget.services,
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            AdBannerWidget(adService: widget.services.ads),
          ],
        ),
      ),
    );
  }
}

class _CompactPvpCard extends StatelessWidget {
  final GameMode mode;
  final IconData icon;
  final Color accent;
  final String badge;
  final VoidCallback onTap;

  const _CompactPvpCard({
    required this.mode,
    required this.icon,
    required this.accent,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.4),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.16),
              AppColors.surface,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: accent, size: 24),
                ),
                Icon(Icons.chevron_right_rounded, color: accent, size: 22),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: accent,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              mode.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              mode.subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: Colors.white70,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactHorizontalCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  const _CompactHorizontalCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 24),
          ],
        ),
      ),
    );
  }
}
