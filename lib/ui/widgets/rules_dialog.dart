import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/models/game_mode.dart';
import '../../core/storage/preferences_service.dart';

/// Muestra las reglas la primera vez que el usuario entra a un modo,
/// incluyendo la opción "No volver a mostrar".
Future<void> maybeShowModeRules(
  BuildContext context,
  PreferencesService prefs,
  GameMode mode,
) async {
  final shouldShow = await prefs.shouldShowRules(mode);
  if (!shouldShow || !context.mounted) return;
  await showModeRulesDialog(
    context,
    mode: mode,
    prefs: prefs,
    showDontShowAgain: true,
  );
}

Future<void> showModeRulesDialog(
  BuildContext context, {
  required GameMode mode,
  PreferencesService? prefs,
  bool showDontShowAgain = false,
}) async {
  bool dontShowAgain = false;

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppColors.border),
            ),
            title: Row(
              children: [
                Icon(
                  mode == GameMode.pvpFlags
                      ? Icons.flag_rounded
                      : mode == GameMode.pvpClassic
                          ? Icons.bolt_rounded
                          : Icons.grid_on_rounded,
                  color: AppColors.player1,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Reglas · ${mode.title}',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...mode.rulesBullets.map(
                    (bullet) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 5),
                            child: Icon(
                              Icons.circle,
                              size: 7,
                              color: AppColors.accentGold,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              bullet,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.35,
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (showDontShowAgain) ...[
                    const Divider(color: AppColors.border),
                    CheckboxListTile(
                      value: dontShowAgain,
                      onChanged: (v) => setState(() => dontShowAgain = v ?? false),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: AppColors.player1,
                      title: const Text(
                        'No volver a mostrar',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () async {
                  if (showDontShowAgain && dontShowAgain && prefs != null) {
                    await prefs.setHideRules(mode, true);
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('¡Entendido!'),
              ),
            ],
          );
        },
      );
    },
  );
}
