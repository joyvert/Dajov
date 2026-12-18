import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Avatar circular reutilizable que muestra la foto de perfil del usuario
/// (tanto `data:image/...;base64,...` como URL HTTPS) o su inicial sobre el
/// degradado naranja eléctrico de Dajov.
class UserProfileAvatar extends StatelessWidget {
  const UserProfileAvatar({
    super.key,
    required this.initials,
    required this.size,
    this.photoUrl,
    this.showGlow = true,
    this.borderColor,
    this.borderWidth = 1.6,
  });

  final String initials;
  final double size;
  final String? photoUrl;
  final bool showGlow;
  final Color? borderColor;
  final double borderWidth;

  static Uint8List? _tryDecodeDataUri(String? raw) {
    if (raw == null || !raw.startsWith('data:image')) return null;
    final int comma = raw.indexOf(',');
    if (comma < 0 || comma >= raw.length - 1) return null;
    try {
      return base64Decode(raw.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Uint8List? memoryBytes = _tryDecodeDataUri(photoUrl);
    final bool hasNetworkUrl = memoryBytes == null &&
        photoUrl != null &&
        (photoUrl!.startsWith('http://') || photoUrl!.startsWith('https://'));

    Widget fallback() {
      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: DajovColors.cyanGlowGradient,
        ),
        alignment: Alignment.center,
        child: Text(
          initials.isNotEmpty ? initials[0].toUpperCase() : 'D',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: DajovColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: size * 0.42,
                height: 1,
              ),
        ),
      );
    }

    Widget imageLayer;
    if (memoryBytes != null) {
      imageLayer = Image.memory(
        memoryBytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(),
      );
    } else if (hasNetworkUrl) {
      imageLayer = CachedNetworkImage(
        imageUrl: photoUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, __) => fallback(),
        errorWidget: (_, __, ___) => fallback(),
      );
    } else {
      imageLayer = fallback();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: borderColor ?? DajovColors.textPrimary.withValues(alpha: 0.35),
          width: borderWidth,
        ),
        boxShadow: showGlow
            ? <BoxShadow>[
                BoxShadow(
                  color: DajovColors.cyan.withValues(alpha: 0.38),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: ClipOval(child: imageLayer),
    );
  }
}
