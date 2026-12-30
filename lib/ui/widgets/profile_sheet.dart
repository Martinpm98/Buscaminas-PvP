import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/models/player_avatar.dart';

/// Hoja de perfil del jugador (accesible desde el botón de usuario superior derecho):
/// - Editar apodo local.
/// - Vincular cuenta con Google Play Games (carga foto de perfil y nombre).
/// - Seleccionar avatares predeterminados o volver al ícono por defecto.
Future<void> showPlayerProfileSheet(
  BuildContext context,
  AppServices services, {
  required String currentName,
  required VoidCallback onNameUpdated,
}) async {
  final nameController = TextEditingController(text: currentName);
  bool linking = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          return ListenableBuilder(
            listenable: services.playGames,
            builder: (ctx, _) {
              final pg = services.playGames;
              final selectedId = pg.selectedAvatarId;
              final hasGooglePhoto =
                  pg.playerPhotoBytes != null && pg.playerPhotoBytes!.isNotEmpty;

              return Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Encabezado con vista previa del avatar actual
                      Row(
                        children: [
                          PlayerAvatarWidget(
                            selectedAvatarId: selectedId,
                            googlePhotoBytes: pg.playerPhotoBytes,
                            size: 52,
                            borderColor: AppColors.player1,
                            fallback: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.surfaceElevated,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: const Icon(
                                Icons.person_outline_rounded,
                                size: 28,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Perfil de jugador',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  pg.isSignedIn
                                      ? 'Vinculado: ${pg.playerName ?? currentName}'
                                      : 'Sin vincular a Google Play Games',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: pg.isSignedIn
                                        ? AppColors.accentGreen
                                        : Colors.white60,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Botón de vincular con Google Play Games
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: pg.isSignedIn
                                ? AppColors.accentGreen.withValues(alpha: 0.6)
                                : AppColors.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.sports_esports_rounded,
                                  color: pg.isSignedIn
                                      ? AppColors.accentGreen
                                      : AppColors.player1,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    pg.isSignedIn
                                        ? 'Google Play Games conectado'
                                        : 'Vincula tu cuenta de Google Play Games para usar tu foto y sincronizar logros',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (!pg.isSignedIn) ...[
                              const SizedBox(height: 10),
                              FilledButton.icon(
                                onPressed: linking
                                    ? null
                                    : () async {
                                        setModalState(() => linking = true);
                                        final ok = await pg.signIn();
                                        if (ok && pg.playerName != null) {
                                          nameController.text = pg.playerName!;
                                          onNameUpdated();
                                        }
                                        if (ctx.mounted) {
                                          setModalState(() => linking = false);
                                        }
                                      },
                                icon: linking
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.link_rounded),
                                label: Text(
                                  linking
                                      ? 'Vinculando...'
                                      : 'Vincular con Play Games',
                                ),
                              ),
                              if (pg.lastError != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  pg.lastError!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.player2,
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Editar nombre local
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: nameController,
                              maxLength: 18,
                              decoration: InputDecoration(
                                counterText: '',
                                labelText: 'Nombre de jugador',
                                isDense: true,
                                filled: true,
                                fillColor: AppColors.bg,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () async {
                              await services.prefs
                                  .setPlayerName(nameController.text);
                              onNameUpdated();
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    duration: Duration(seconds: 1),
                                    content: Text('Nombre guardado'),
                                  ),
                                );
                              }
                            },
                            child: const Text('Guardar'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Elige tu avatar (se muestra en menú y PvP Flags)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          // Opción por defecto (ícono clásico o foto de Google si está vinculado)
                          _AvatarChoiceChip(
                            label: hasGooglePhoto ? 'Foto Google' : 'Por defecto',
                            selected: selectedId == null ||
                                selectedId == AvatarCatalog.googlePhotoId,
                            onTap: () => pg.setSelectedAvatar(null),
                            child: hasGooglePhoto
                                ? PlayerAvatarWidget(
                                    selectedAvatarId:
                                        AvatarCatalog.googlePhotoId,
                                    googlePhotoBytes: pg.playerPhotoBytes,
                                    size: 42,
                                    fallback:
                                        const Icon(Icons.person_outline_rounded),
                                  )
                                : Container(
                                    width: 42,
                                    height: 42,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.surfaceElevated,
                                    ),
                                    child: const Icon(
                                      Icons.person_outline_rounded,
                                      size: 22,
                                    ),
                                  ),
                          ),
                          ...AvatarCatalog.presets.map(
                            (preset) => _AvatarChoiceChip(
                              label: preset.label,
                              selected: selectedId == preset.id,
                              onTap: () => pg.setSelectedAvatar(preset.id),
                              child: PlayerAvatarWidget(
                                selectedAvatarId: preset.id,
                                googlePhotoBytes: null,
                                size: 42,
                                fallback: const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    },
  );
  nameController.dispose();
}

class _AvatarChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  const _AvatarChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? AppColors.player1 : Colors.transparent,
                width: 2.2,
              ),
            ),
            child: child,
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              color: selected ? AppColors.player1 : Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}
