import 'dart:async';
import 'dart:convert';

import 'package:dajov/app/navigation/app_destination.dart';
import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/platform/android_background_bridge.dart';
import 'package:dajov/core/theme/app_theme_provider.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/core/update/app_update_provider.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_eq_preset.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/player/presentation/widgets/equalizer_studio_sheet.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/profile/presentation/widgets/user_profile_avatar.dart';
import 'package:dajov/features/wrapped/domain/entities/listening_stats.dart';
import 'package:dajov/features/wrapped/presentation/providers/listening_stats_provider.dart';
import 'package:dajov/features/wrapped/presentation/widgets/wrapped_stories_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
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
    final AuthProfileState authState = ref.watch(authProfileProvider);
    final DajovUserProfile profile = authState.profile;
    final bool isSignedIn = authState.isSignedInToCloud;
    final bool hasUpdate = ref.watch(
      appUpdateProvider.select((AppUpdateState s) => s.hasUpdate),
    );

    return Tooltip(
      message: isSignedIn
          ? (hasUpdate
              ? '${profile.displayName} • Actualización disponible'
              : '${profile.displayName} • Cuenta y opciones')
          : (hasUpdate
              ? 'Opciones • Actualización disponible'
              : 'Opciones e iniciar sesión'),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => unawaited(showProfileAuthSheet(context)),
          customBorder: const CircleBorder(),
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              if (isSignedIn)
                UserProfileAvatar(
                  initials: profile.initials,
                  photoUrl: profile.photoUrl,
                  size: size,
                )
              else
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: DajovColors.petrolElevated,
                    border: Border.all(
                      color: DajovColors.glassBorder,
                      width: 1.4,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.settings_rounded,
                    color: DajovColors.textPrimary,
                    size: size * 0.54,
                  ),
                ),
              if (hasUpdate)
                Positioned(
                  top: -1,
                  right: -1,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: DajovColors.success,
                      border: Border.all(
                        color: DajovColors.canvas,
                        width: 1.8,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: DajovColors.success.withValues(alpha: 0.65),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showProfileAuthSheet(BuildContext context) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar menú',
    barrierColor: Colors.black.withValues(alpha: 0.62),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (
      BuildContext dialogContext,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
    ) {
      return const _RightProfileDrawer();
    },
    transitionBuilder: (
      BuildContext dialogContext,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child,
    ) {
      final CurvedAnimation curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.75, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

enum _DrawerSection { root, profile, settings }

class _RightProfileDrawer extends ConsumerStatefulWidget {
  const _RightProfileDrawer();

  @override
  ConsumerState<_RightProfileDrawer> createState() =>
      _RightProfileDrawerState();
}

class _RightProfileDrawerState extends ConsumerState<_RightProfileDrawer> {
  final ImagePicker _imagePicker = ImagePicker();
  _DrawerSection _section = _DrawerSection.root;

  String _detectImageMime(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  Future<void> _pickAndUpdateProfilePhoto() async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 280,
        maxHeight: 280,
        imageQuality: 74,
      );
      if (picked == null || !mounted) return;
      final Uint8List bytes = await picked.readAsBytes();
      if (bytes.isEmpty || !mounted) return;
      final String mime = _detectImageMime(bytes);
      final String dataUri = 'data:$mime;base64,${base64Encode(bytes)}';
      if (dataUri.length > 450000) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: DajovColors.petrolElevated,
            content: Text(
              'La imagen es demasiado pesada. Elige una foto más ligera.',
              style: TextStyle(color: DajovColors.textPrimary),
            ),
          ),
        );
        return;
      }
      await ref.read(authProfileProvider.notifier).updateProfilePhoto(dataUri);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: DajovColors.petrolElevated,
          content: Text(
            'No se pudo cargar la foto seleccionada.',
            style: TextStyle(color: DajovColors.textPrimary),
          ),
        ),
      );
    }
  }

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

  Future<void> _handleSignOut() async {
    await ref.read(authProfileProvider.notifier).signOut();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _openThemeColorPicker(DajovThemePreset currentPreset) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: DajovColors.petrolDark,
              border: Border(top: BorderSide(color: DajovColors.glassBorder)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color:
                              DajovColors.textPrimary.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Tema de color de Dajov',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Personaliza el color principal de toda la plataforma',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: DajovColors.textSecondary,
                          ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: DajovThemePreset.values
                          .map((DajovThemePreset preset) {
                        final bool selected = preset == currentPreset;
                        return InkWell(
                          onTap: () async {
                            await ref
                                .read(appThemeProvider.notifier)
                                .selectPreset(preset);
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 156,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? preset.primary.withValues(alpha: 0.16)
                                  : DajovColors.petrolElevated
                                      .withValues(alpha: 0.68),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: selected
                                    ? preset.primary
                                    : DajovColors.hairlineBorder,
                                width: selected ? 1.5 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: <Color>[
                                        preset.bright,
                                        preset.primary,
                                      ],
                                    ),
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: preset.primary
                                            .withValues(alpha: 0.45),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: selected
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 14,
                                          color: DajovColors.petrolDark,
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    preset.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: DajovColors.textPrimary,
                                          fontWeight: selected
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(growable: false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _goToSection(_DrawerSection next) {
    if (_section == next) return;
    setState(() => _section = next);
  }

  Widget _buildDrawerHeader(
    BuildContext context,
    AuthProfileState authState,
    int albumsCount,
    int favoritesCount,
    int dedicationsCount,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            GestureDetector(
              onTap: authState.isSignedInToCloud
                  ? () => unawaited(_pickAndUpdateProfilePhoto())
                  : null,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  if (authState.isSignedInToCloud)
                    UserProfileAvatar(
                      initials: authState.profile.initials,
                      photoUrl: authState.profile.photoUrl,
                      size: 54,
                    )
                  else
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: DajovColors.petrolElevated,
                        border: Border.all(
                          color: DajovColors.glassBorder,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.person_rounded,
                        color: DajovColors.textPrimary,
                        size: 26,
                      ),
                    ),
                  if (authState.isSignedInToCloud)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 21,
                        height: 21,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: DajovColors.cyan,
                          border: Border.all(
                            color: DajovColors.petrolDark,
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 11,
                          color: DajovColors.petrolDark,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    authState.profile.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    authState.profile.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DajovColors.cyanBright,
                          fontSize: 11.5,
                        ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Cerrar menú',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(
                Icons.close_rounded,
                color: DajovColors.textSecondary,
                size: 22,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: authState.isSignedInToCloud
                    ? DajovColors.cyan.withValues(alpha: 0.16)
                    : DajovColors.petrolElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: authState.isSignedInToCloud
                      ? DajovColors.cyan.withValues(alpha: 0.6)
                      : DajovColors.glassBorder,
                ),
              ),
              child: Text(
                authState.isSignedInToCloud ? 'Google Cloud' : 'Modo Local',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: DajovColors.cyanBright,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: _ProfileStatPill(
                label: 'Álbumes',
                value: '$albumsCount',
                onTap: () {
                  Navigator.of(context).pop();
                  ref
                      .read(navigationProvider.notifier)
                      .openLibrarySection(LibrarySection.albums);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ProfileStatPill(
                label: 'Favoritas',
                value: '$favoritesCount',
                onTap: () {
                  Navigator.of(context).pop();
                  ref
                      .read(navigationProvider.notifier)
                      .openLibrarySection(LibrarySection.favorites);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ProfileStatPill(
                label: 'Dedicatorias',
                value: '$dedicationsCount',
                onTap: () {
                  Navigator.of(context).pop();
                  ref
                      .read(navigationProvider.notifier)
                      .openLibrarySection(LibrarySection.dedications);
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSubmenuBar(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: <Widget>[
          Material(
            color: DajovColors.petrolElevated.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () => _goToSection(_DrawerSection.root),
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: 20,
                  color: DajovColors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: DajovColors.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRootMenu(
    BuildContext context, {
    required AuthProfileState authState,
    required AuthProfileNotifier notifier,
    required DajovThemePreset activeTheme,
    required ListeningStats wrappedStats,
    required AppUpdateState updateState,
  }) {
    return Column(
      key: const ValueKey<_DrawerSection>(_DrawerSection.root),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _AccountOptionTile(
          icon: Icons.person_outline_rounded,
          title: 'Perfil',
          subtitle: 'Foto de perfil, nombre de usuario y tema de color',
          onTap: () => _goToSection(_DrawerSection.profile),
        ),
        const SizedBox(height: 10),
        _AccountOptionTile(
          icon: Icons.settings_outlined,
          title: 'Configuraciones',
          subtitle: 'Tema, actualizar, sonido, salas, crossfade y notificaciones',
          trailing: updateState.hasUpdate
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: DajovColors.cyan,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'NUEVA',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: DajovColors.petrolDark,
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                            ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: DajovColors.textMuted,
                    ),
                  ],
                )
              : null,
          onTap: () => _goToSection(_DrawerSection.settings),
        ),
        if (isDajovWrappedSeasonActive()) ...<Widget>[
          const SizedBox(height: 10),
          _AccountOptionTile(
            icon: Icons.auto_awesome_rounded,
            title: 'Tu Dajov Wrapped ${wrappedStats.year}',
            subtitle: wrappedStats.hasEnoughDataForWrapped
                ? '${wrappedStats.totalMinutes} min • ${wrappedStats.totalPlays} reproducciones'
                : 'Progreso: ${wrappedStats.uniqueTracksCount}/$kMinUniqueTracksForWrapped canciones',
            onTap: () {
              final BuildContext rootContext =
                  Navigator.of(context, rootNavigator: true).context;
              Navigator.of(context).pop();
              unawaited(showDajovWrappedSheet(rootContext));
            },
          ),
        ],
        const SizedBox(height: 22),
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
              foregroundColor: DajovColors.petrolDark,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: authState.isAuthenticating
                ? null
                : () => unawaited(notifier.signInWithGoogle()),
            icon: const Icon(Icons.login_rounded, size: 20),
            label: const Text(
              'Continuar con Google',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
      ],
    );
  }

  Widget _buildProfileSubmenu(
    BuildContext context, {
    required AuthProfileState authState,
    required AuthProfileNotifier notifier,
    required DajovThemePreset activeTheme,
  }) {
    return Column(
      key: const ValueKey<_DrawerSection>(_DrawerSection.profile),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildSubmenuBar(context, 'Perfil'),
        _AccountOptionTile(
          icon: Icons.photo_camera_rounded,
          title: 'Cambiar foto de perfil',
          subtitle: authState.isSignedInToCloud
              ? 'Elige una foto de tu galería para tu perfil y salas'
              : 'Inicia sesión con Google para personalizar tu foto',
          onTap: authState.isSignedInToCloud
              ? () => unawaited(_pickAndUpdateProfilePhoto())
              : () => unawaited(notifier.signInWithGoogle()),
        ),
        const SizedBox(height: 10),
        _AccountOptionTile(
          icon: Icons.edit_rounded,
          title: 'Cambiar nombre de usuario',
          subtitle: authState.isSignedInToCloud
              ? 'Visible en tu perfil y en salas compartidas'
              : 'Inicia sesión con Google para editar tu nombre',
          onTap: authState.isSignedInToCloud
              ? () => unawaited(
                    _openEditUsernameDialog(authState.profile.displayName),
                  )
              : () => unawaited(notifier.signInWithGoogle()),
        ),
        const SizedBox(height: 10),
        _AccountOptionTile(
          icon: Icons.palette_rounded,
          title: 'Tema de color',
          subtitle: 'Actual: ${activeTheme.label} • Toca para cambiar',
          trailing: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[activeTheme.bright, activeTheme.primary],
              ),
            ),
          ),
          onTap: () => unawaited(_openThemeColorPicker(activeTheme)),
        ),
      ],
    );
  }

  Widget _buildSettingsSubmenu(
    BuildContext context, {
    required DajovThemePreset activeTheme,
    required int crossfadeSeconds,
    required DajovAudioEqConfig eqConfig,
    required bool highVolumeMode,
    required AppUpdateState updateState,
  }) {
    final bool isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    return Column(
      key: const ValueKey<_DrawerSection>(_DrawerSection.settings),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildSubmenuBar(context, 'Configuraciones'),
        _AccountOptionTile(
          icon: Icons.palette_rounded,
          title: 'Tema de color',
          subtitle: 'Actual: ${activeTheme.label} • Toca para cambiar',
          trailing: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[activeTheme.bright, activeTheme.primary],
              ),
            ),
          ),
          onTap: () => unawaited(_openThemeColorPicker(activeTheme)),
        ),
        const SizedBox(height: 10),
        _AccountOptionTile(
          icon: Icons.system_update_rounded,
          title: updateState.hasUpdate && updateState.latestRelease != null
              ? 'Actualizar a ${updateState.latestRelease!.tagName}'
              : 'Actualizar',
          subtitle: updateState.hasUpdate
              ? 'Nueva versión lista • Toca para descargar e instalar'
              : 'Versión actual v$kDajovAppVersion • Buscar actualizaciones',
          trailing: updateState.hasUpdate
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: DajovColors.cyan,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'NUEVA',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: DajovColors.petrolDark,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                )
              : null,
          onTap: () => unawaited(showAppUpdateDialog(context)),
        ),
        const SizedBox(height: 10),
        _AccountOptionTile(
          icon: Icons.equalizer_rounded,
          title: 'Reproductor, sonido y ecualizador',
          subtitle: eqConfig.enabled
              ? '${eqConfig.preset.label} • ${highVolumeMode ? "Volumen Alto ON" : "Estándar"}'
              : 'Ecualizador desactivado • Toca para ajustar',
          onTap: () => unawaited(showEqualizerStudioSheet(context)),
        ),
        const SizedBox(height: 10),
        _AccountOptionTile(
          icon: Icons.group_rounded,
          title: 'Sala de escuchar juntos',
          subtitle: 'Crear o unirte a una sesión sincronizada en vivo',
          onTap: () {
            Navigator.of(context).pop();
            ref
                .read(navigationProvider.notifier)
                .setDestination(AppDestination.rooms);
          },
        ),
        const SizedBox(height: 10),
        _AccountOptionTile(
          icon: Icons.graphic_eq_rounded,
          title: 'Crossfade suave',
          subtitle: crossfadeSeconds == 0
              ? 'Desactivado • Toca para activar (1–4 s)'
              : 'Activo: $crossfadeSeconds s entre canciones • Toca para ajustar',
          trailing: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: crossfadeSeconds > 0
                  ? DajovColors.cyan.withValues(alpha: 0.2)
                  : DajovColors.textPrimary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: crossfadeSeconds > 0
                    ? DajovColors.cyan.withValues(alpha: 0.5)
                    : DajovColors.hairlineBorder,
              ),
            ),
            child: Text(
              crossfadeSeconds == 0 ? 'Off' : '${crossfadeSeconds}s',
              style: TextStyle(
                color: crossfadeSeconds > 0
                    ? DajovColors.cyanBright
                    : DajovColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          onTap: () {
            final int next = (crossfadeSeconds + 1) % 5;
            unawaited(
              ref.read(playerUiProvider.notifier).setCrossfadeSeconds(next),
            );
          },
        ),
        const SizedBox(height: 10),
        _AccountOptionTile(
          icon: Icons.notifications_active_rounded,
          title: 'Reproductor en notificaciones',
          subtitle: isAndroid
              ? 'Permite controlar la música desde la barra superior'
              : 'Disponible en Android para controlar desde notificaciones',
          onTap: () {
            if (isAndroid) {
              unawaited(
                AndroidBackgroundBridge.instance.openNotificationSettings(),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: DajovColors.petrolElevated,
                  content: Text(
                    'Los controles en notificaciones están disponibles en la app Android.',
                    style: TextStyle(color: DajovColors.textPrimary),
                  ),
                ),
              );
            }
          },
        ),
      ],
    );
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
    final DajovThemePreset activeTheme = ref.watch(appThemeProvider);
    final int crossfadeSeconds = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.crossfadeSeconds),
    );
    final bool highVolumeMode = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.highVolumeMode),
    );
    final DajovAudioEqConfig eqConfig = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.eqConfig),
    );
    final ListeningStats wrappedStats = ref.watch(listeningStatsProvider);
    final AppUpdateState updateState = ref.watch(appUpdateProvider);

    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double drawerWidth = (screenWidth * 0.86).clamp(290.0, 392.0);

    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: drawerWidth,
          height: double.infinity,
          decoration: BoxDecoration(
            color: DajovColors.petrolDark,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(28),
            ),
            border: Border(
              left: BorderSide(color: DajovColors.glassBorder, width: 1.1),
            ),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: <Color>[
                DajovColors.cyan.withValues(alpha: 0.10),
                DajovColors.petrolDark,
                DajovColors.canvas,
              ],
              stops: const <double>[0.0, 0.28, 1.0],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 32,
                offset: const Offset(-10, 0),
              ),
            ],
          ),
          child: SafeArea(
            left: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildDrawerHeader(
                    context,
                    authState,
                    albumsCount,
                    favoritesCount,
                    dedicationsCount,
                  ),
                  if (authState.statusMessage != null) ...<Widget>[
                    const SizedBox(height: 12),
                    DajovGlassContainer(
                      style: GlassStyle(
                        blurSigma: 10,
                        tintColor: DajovColors.cyan.withValues(alpha: 0.14),
                        borderColor: DajovColors.cyan.withValues(alpha: 0.4),
                        borderRadius: const BorderRadius.all(
                          Radius.circular(12),
                        ),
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
                        borderRadius: const BorderRadius.all(
                          Radius.circular(12),
                        ),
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
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder:
                        (Widget child, Animation<double> anim) {
                      return FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.06, 0.0),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      );
                    },
                    child: switch (_section) {
                      _DrawerSection.root => _buildRootMenu(
                          context,
                          authState: authState,
                          notifier: notifier,
                          activeTheme: activeTheme,
                          wrappedStats: wrappedStats,
                          updateState: updateState,
                        ),
                      _DrawerSection.profile => _buildProfileSubmenu(
                          context,
                          authState: authState,
                          notifier: notifier,
                          activeTheme: activeTheme,
                        ),
                      _DrawerSection.settings => _buildSettingsSubmenu(
                          context,
                          activeTheme: activeTheme,
                          crossfadeSeconds: crossfadeSeconds,
                          eqConfig: eqConfig,
                          highVolumeMode: highVolumeMode,
                          updateState: updateState,
                        ),
                    },
                  ),
                ],
              ),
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
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Ver $label en Tu Biblioteca',
      child: Material(
        color: DajovColors.petrol.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          splashColor: DajovColors.cyan.withValues(alpha: 0.18),
          highlightColor: DajovColors.cyan.withValues(alpha: 0.1),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DajovColors.glassBorder),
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: DajovColors.textSecondary,
                            ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 13,
                      color: DajovColors.cyanBright,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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

Future<void> showAppUpdateDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => const _AppUpdateDialog(),
  );
}

class _AppUpdateDialog extends ConsumerStatefulWidget {
  const _AppUpdateDialog();

  @override
  ConsumerState<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends ConsumerState<_AppUpdateDialog> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final AppUpdateState current = ref.read(appUpdateProvider);
      if (current.latestRelease == null && !current.isChecking) {
        unawaited(ref.read(appUpdateProvider.notifier).checkForUpdates());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppUpdateState state = ref.watch(appUpdateProvider);
    final AppUpdateNotifier notifier = ref.read(appUpdateProvider.notifier);
    final AppReleaseInfo? release = state.latestRelease;

    return AlertDialog(
      title: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: DajovColors.cyan.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.system_update_rounded,
              color: DajovColors.cyanBright,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Text('Actualizaciones de Dajov')),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DajovColors.petrol.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DajovColors.hairlineBorder),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.verified_rounded,
                    color: DajovColors.cyanBright,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Versión instalada: v$kDajovAppVersion',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (state.isChecking)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: <Widget>[
                    CircularProgressIndicator(color: DajovColors.cyan),
                    const SizedBox(height: 12),
                    const Text('Buscando nuevas versiones...'),
                  ],
                ),
              )
            else if (state.hasUpdate && release != null) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: DajovColors.cyan.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: DajovColors.cyan.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${release.title} disponible',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: DajovColors.cyanBright,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    if (release.notes.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        release.notes,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: DajovColors.textSecondary,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else if (release != null)
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.check_circle_rounded,
                    color: DajovColors.success,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Ya tienes la versión más reciente (${release.tagName}).',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            if (state.isDownloading) ...<Widget>[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: state.downloadProgress > 0
                      ? state.downloadProgress
                      : null,
                  minHeight: 8,
                  backgroundColor: DajovColors.petrol,
                  color: DajovColors.cyan,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Descargando actualización: ${(state.downloadProgress * 100).round()} %',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: DajovColors.cyanBright,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
            if (state.statusMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                state.statusMessage!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DajovColors.cyanBright,
                    ),
              ),
            ],
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                state.errorMessage!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DajovColors.error,
                    ),
              ),
            ],
            if (kIsWeb) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'En la versión Web las actualizaciones se aplican automáticamente al recargar la página (Ctrl + Shift + R).',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DajovColors.textSecondary,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: state.isDownloading
              ? null
              : () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
        if (!state.isChecking && !state.isDownloading)
          TextButton.icon(
            onPressed: () => unawaited(notifier.checkForUpdates()),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Comprobar'),
          ),
        if (!kIsWeb &&
            state.hasUpdate &&
            release != null &&
            release.downloadUrlForCurrentPlatform != null &&
            !state.isDownloading)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: DajovColors.cyan,
              foregroundColor: DajovColors.textPrimary,
            ),
            onPressed: () => unawaited(notifier.downloadAndInstallUpdate()),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Descargar e instalar'),
          ),
      ],
    );
  }
}
