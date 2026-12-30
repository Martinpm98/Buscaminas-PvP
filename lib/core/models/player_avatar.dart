import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

class PresetAvatar {
  final String id;
  final String label;
  final IconData icon;
  final Color bgStart;
  final Color bgEnd;
  final Color iconColor;

  const PresetAvatar({
    required this.id,
    required this.label,
    required this.icon,
    required this.bgStart,
    required this.bgEnd,
    this.iconColor = Colors.white,
  });
}

class AvatarCatalog {
  static const String googlePhotoId = 'google';

  static const List<PresetAvatar> presets = [
    PresetAvatar(
      id: 'flag_pro',
      label: 'Bandera',
      icon: Icons.flag_rounded,
      bgStart: Color(0xFF38BDF8),
      bgEnd: Color(0xFF1D4ED8),
    ),
    PresetAvatar(
      id: 'bomber',
      label: 'Bomba',
      icon: Icons.local_fire_department_rounded,
      bgStart: Color(0xFFFB923C),
      bgEnd: Color(0xFFDC2626),
    ),
    PresetAvatar(
      id: 'lightning',
      label: 'Rayo',
      icon: Icons.bolt_rounded,
      bgStart: Color(0xFFFACC15),
      bgEnd: Color(0xFFD97706),
      iconColor: Color(0xFF1E293B),
    ),
    PresetAvatar(
      id: 'robot',
      label: 'Bot',
      icon: Icons.smart_toy_rounded,
      bgStart: Color(0xFF2DD4BF),
      bgEnd: Color(0xFF0F766E),
    ),
    PresetAvatar(
      id: 'crown',
      label: 'Rey',
      icon: Icons.emoji_events_rounded,
      bgStart: Color(0xFFFDE047),
      bgEnd: Color(0xFFB45309),
      iconColor: Color(0xFF1E293B),
    ),
    PresetAvatar(
      id: 'rocket',
      label: 'Cohete',
      icon: Icons.rocket_launch_rounded,
      bgStart: Color(0xFF818CF8),
      bgEnd: Color(0xFF4338CA),
    ),
    PresetAvatar(
      id: 'shield',
      label: 'Escudo',
      icon: Icons.shield_rounded,
      bgStart: Color(0xFF4ADE80),
      bgEnd: Color(0xFF15803D),
    ),
    PresetAvatar(
      id: 'star',
      label: 'Estrella',
      icon: Icons.auto_awesome_rounded,
      bgStart: Color(0xFFF472B6),
      bgEnd: Color(0xFFBE185D),
    ),
  ];

  static PresetAvatar? byId(String? id) {
    if (id == null) return null;
    for (final item in presets) {
      if (item.id == id) return item;
    }
    return null;
  }
}

/// Muestra la foto de perfil de Google, el avatar predeterminado elegido,
/// o el widget `fallback` si el jugador no tiene ninguno configurado.
class PlayerAvatarWidget extends StatelessWidget {
  final String? selectedAvatarId;
  final Uint8List? googlePhotoBytes;
  final double size;
  final Widget fallback;
  final Color? borderColor;

  const PlayerAvatarWidget({
    super.key,
    required this.selectedAvatarId,
    required this.googlePhotoBytes,
    required this.size,
    required this.fallback,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final preset = AvatarCatalog.byId(selectedAvatarId);
    if (preset != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [preset.bgStart, preset.bgEnd],
          ),
          border: borderColor != null
              ? Border.all(color: borderColor!, width: 1.5)
              : null,
        ),
        child: Icon(
          preset.icon,
          size: size * 0.58,
          color: preset.iconColor,
        ),
      );
    }

    final useGoogle = (selectedAvatarId == null ||
            selectedAvatarId == AvatarCatalog.googlePhotoId) &&
        googlePhotoBytes != null &&
        googlePhotoBytes!.isNotEmpty;

    if (useGoogle) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: borderColor != null
              ? Border.all(color: borderColor!, width: 1.5)
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.memory(
          googlePhotoBytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Center(child: fallback),
    );
  }
}
