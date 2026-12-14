import 'dart:async';

import 'package:dajov/app/navigation/app_destination.dart';
import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/search/presentation/providers/search_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Avatar circular con la inicial de la cuenta iniciada (Azul Eléctrico)
/// que abre el menú de opciones de cuenta al tocarlo.
class AccountAvatarButton extends ConsumerWidget {
  const AccountAvatarButton({
    super.key,
    this.size = 38,
  });

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DajovUserProfile profile = ref.watch(
      authProfileProvider.select((AuthProfileState s) => s.profile),
    );

    return Tooltip(
      message: '${profile.displayName} • Cuenta y opciones',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => unawaited(showProfileAuthSheet(context)),
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: DajovColors.cyanGlowGradient,
              border: Border.all(
                color: DajovColors.textPrimary.withValues(alpha: 0.35),
                width: 1.4,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: DajovColors.cyan.withValues(alpha: 0.42),
                  blurRadius: 14,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              profile.initials,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: DajovColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: size * 0.44,
                    height: 1,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showProfileAuthSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return const _ProfileAuthSheet();
    },
  );
}

class _ProfileAuthSheet extends ConsumerStatefulWidget {
  const _ProfileAuthSheet();

  @override
  ConsumerState<_ProfileAuthSheet> createState() => _ProfileAuthSheetState();
}

class _ProfileAuthSheetState extends ConsumerState<_ProfileAuthSheet> {
  Future<void> _openEditUsernameDialog(String currentName) async {
    final TextEditingController controller =
        TextEditingController(text: currentName);
    String? localError;

    final String? submittedName = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: const Text('Cambiar nombre de usuario'),
              content: TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (String value) {
                  final String clean = value.trim();
                  if (clean.length < 2) {
                    setDialogState(
                      () => localError = 'Escribe al menos 2 caracteres.',
                    );
                    return;
                  }
                  Navigator.of(dialogContext).pop(clean);
                },
                decoration: InputDecoration(
                  labelText: 'Nombre visible',
                  hintText: 'Ej. Joyver',
                  prefixIcon: const Icon(Icons.badge_outlined),
                  errorText: localError,
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: DajovColors.cyan,
                    foregroundColor: DajovColors.textPrimary,
                  ),
                  onPressed: () {
                    final String clean = controller.text.trim();
                    if (clean.length < 2) {
                      setDialogState(
                        () => localError = 'Escribe al menos 2 caracteres.',
                      );
                      return;
                    }
                    Navigator.of(dialogContext).pop(clean);
                  },
                  child: const Text('Guardar'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
    if (submittedName != null && mounted) {
      await ref
          .read(authProfileProvider.notifier)
          .updateDisplayName(submittedName);
    }
  }

  Future<void> _handleClearSearchHistory() async {
    await ref.read(searchControllerProvider.notifier).clearHistory();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: DajovColors.petrolElevated,
        content: Text(
          'Historial de búsqueda borrado.',
          style: TextStyle(color: DajovColors.textPrimary),
        ),
      ),
    );
  }

  Future<void> _handleSignOut() async {
    await ref.read(authProfileProvider.notifier).signOut();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  String _formatSyncLabel(DateTime? dt) {
    if (dt == null) return 'Sincroniza álbumes y favoritas';
    final String h = dt.hour.toString().padLeft(2, '0');
    final String m = dt.minute.toString().padLeft(2, '0');
    return 'Última sincronización: $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final AuthProfileState authState = ref.watch(authProfileProvider);
    final AuthProfileNotifier notifier = ref.read(authProfileProvider.notifier);
    final int albumsCount = ref.watch(
      albumsProvider.select((AlbumsState s) => s.userAlbums.length),
    );
    final int favoritesCount = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.favoriteIds.length),
    );
    final int dedicationsCount = ref.watch(
      dedicationsProvider
          .select((Map<String, TrackDedication> map) => map.length),
    );
    final PlaybackMode currentMode = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.mode),
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: DajovColors.petrolDark,
          border: Border(top: BorderSide(color: DajovColors.glassBorder)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: DajovColors.textPrimary.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: DajovColors.cyanGlowGradient,
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: DajovColors.cyan.withValues(alpha: 0.4),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        authState.profile.initials,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: DajovColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            authState.profile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            authState.profile.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: DajovColors.cyanBright),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: authState.isSignedInToCloud
                            ? DajovColors.cyan.withValues(alpha: 0.16)
                            : DajovColors.petrolElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: authState.isSignedInToCloud
                              ? DajovColors.cyan
                              : DajovColors.glassBorder,
                        ),
                      ),
                      child: Text(
                        authState.isSignedInToCloud
                            ? 'Google Cloud'
                            : 'Modo Local',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: DajovColors.cyanBright,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _ProfileStatPill(
                        label: 'Álbumes',
                        value: '$albumsCount',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ProfileStatPill(
                        label: 'Favoritas',
                        value: '$favoritesCount',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ProfileStatPill(
                        label: 'Dedicatorias',
                        value: '$dedicationsCount',
                      ),
                    ),
                  ],
                ),
                if (authState.statusMessage != null) ...<Widget>[
                  const SizedBox(height: 12),
                  DajovGlassContainer(
                    style: GlassStyle(
                      blurSigma: 10,
                      tintColor: DajovColors.cyan.withValues(alpha: 0.14),
                      borderColor: DajovColors.cyan.withValues(alpha: 0.4),
                      borderRadius: const BorderRadius.all(Radius.circular(12)),
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      authState.statusMessage!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: DajovColors.textPrimary,
                          ),
                    ),
                  ),
                ],
                if (authState.errorMessage != null) ...<Widget>[
                  const SizedBox(height: 12),
                  DajovGlassContainer(
                    style: GlassStyle(
                      blurSigma: 10,
                      tintColor: DajovColors.error.withValues(alpha: 0.14),
                      borderColor: DajovColors.error.withValues(alpha: 0.45),
                      borderRadius: const BorderRadius.all(Radius.circular(12)),
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      authState.errorMessage!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: DajovColors.textPrimary,
                          ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                _AccountOptionTile(
                  icon: Icons.edit_rounded,
                  title: 'Cambiar nombre de usuario',
                  subtitle: 'Visible en tu perfil y en salas compartidas',
                  onTap: () => unawaited(
                    _openEditUsernameDialog(authState.profile.displayName),
                  ),
                ),
                const SizedBox(height: 8),
                _AccountOptionTile(
                  icon: Icons.cloud_sync_rounded,
                  title: 'Sincronizar biblioteca en la nube',
                  subtitle: authState.isSyncingCloud
                      ? 'Sincronizando con Firebase Firestore...'
                      : _formatSyncLabel(authState.lastSyncedAt),
                  trailing: authState.isSyncingCloud
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: DajovColors.cyan,
                          ),
                        )
                      : null,
                  onTap: authState.isSyncingCloud
                      ? null
                      : () => unawaited(notifier.syncLibraryNow()),
                ),
                const SizedBox(height: 8),
                _AccountOptionTile(
                  icon: currentMode == PlaybackMode.video
                      ? Icons.videocam_rounded
                      : Icons.music_note_rounded,
                  title: 'Modo de reproducción',
                  subtitle: currentMode == PlaybackMode.video
                      ? 'Activo: Video HD • Toca para cambiar a Audio'
                      : 'Activo: Audio HQ • Toca para cambiar a Video HD',
                  onTap: () => unawaited(
                    ref.read(playerUiProvider.notifier).togglePlaybackMode(),
                  ),
                ),
                const SizedBox(height: 8),
                _AccountOptionTile(
                  icon: Icons.group_rounded,
                  title: 'Salas «Escuchar Juntos»',
                  subtitle: 'Crear o unirte a una sesión sincronizada en vivo',
                  onTap: () {
                    Navigator.of(context).pop();
                    ref
                        .read(navigationProvider.notifier)
                        .setDestination(AppDestination.rooms);
                  },
                ),
                const SizedBox(height: 8),
                _AccountOptionTile(
                  icon: Icons.cleaning_services_rounded,
                  title: 'Limpiar historial de búsqueda',
                  subtitle: 'Elimina tus búsquedas recientes guardadas',
                  onTap: () => unawaited(_handleClearSearchHistory()),
                ),
                const SizedBox(height: 16),
                if (authState.isSignedInToCloud)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: DajovColors.error.withValues(alpha: 0.16),
                      foregroundColor: DajovColors.error,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: DajovColors.error.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    onPressed: () => unawaited(_handleSignOut()),
                    icon: const Icon(Icons.logout_rounded, size: 20),
                    label: const Text('Cerrar sesión'),
                  )
                else
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: DajovColors.cyan,
                      foregroundColor: DajovColors.textPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: authState.isAuthenticating
                        ? null
                        : () => unawaited(notifier.signInWithGoogle()),
                    icon: const Icon(Icons.login_rounded, size: 20),
                    label: const Text('Continuar con Google'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileStatPill extends StatelessWidget {
  const _ProfileStatPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: DajovColors.petrol.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DajovColors.hairlineBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: DajovColors.cyanBright,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: DajovColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

class _AccountOptionTile extends StatelessWidget {
  const _AccountOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DajovColors.petrol.withValues(alpha: 0.52),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DajovColors.hairlineBorder),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: DajovColors.cyan.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: DajovColors.cyanBright, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: DajovColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              trailing ??
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: DajovColors.textMuted,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
