import 'dart:async';

import 'package:dajov/app/navigation/app_destination.dart';
import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/constants/app_durations.dart';
import 'package:dajov/core/layout/widgets/dajov_brand_logo.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/library/presentation/widgets/album_cover_card.dart';
import 'package:dajov/features/library/presentation/widgets/album_detail_sheet.dart';
import 'package:dajov/features/library/presentation/widgets/create_album_dialog.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/profile/presentation/widgets/profile_auth_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DesktopSidebar extends ConsumerWidget {
  const DesktopSidebar({
    super.key,
    required this.isCompact,
  });

  final bool isCompact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppDestination activeDestination = ref.watch(
      navigationProvider.select((NavigationState state) => state.destination),
    );
    final AlbumsState albumsState = ref.watch(albumsProvider);
    final DajovUserProfile profile = ref.watch(
      authProfileProvider.select((AuthProfileState s) => s.profile),
    );

    final List<DajovAlbum> railAlbums = <DajovAlbum>[
      ...albumsState.userAlbums,
      ...albumsState.recommendedAlbums,
    ];

    final double targetWidth = isCompact
        ? AppBreakpoints.sidebarCompactWidth
        : AppBreakpoints.sidebarExpandedWidth;

    return AnimatedContainer(
      duration: AppDurations.normal,
      curve: AppDurations.curveStandard,
      width: targetWidth,
      decoration: BoxDecoration(
        color: DajovColors.petrolDark.withValues(alpha: 0.78),
        border: const Border(
          right: BorderSide(color: DajovColors.hairlineBorder),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 12 : 16,
            vertical: 14,
          ),
          child: Column(
            crossAxisAlignment: isCompact
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.stretch,
            children: <Widget>[
              _SidebarHeader(
                isCompact: isCompact,
                onToggleCompact: () => ref
                    .read(navigationProvider.notifier)
                    .toggleSidebarCompact(),
              ),
              const SizedBox(height: 18),
              ...AppDestination.values.map(
                (AppDestination destination) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _SidebarNavItem(
                    destination: destination,
                    isSelected: destination == activeDestination,
                    isCompact: isCompact,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .setDestination(destination),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Divider(color: DajovColors.hairlineBorder, height: 1),
              const SizedBox(height: 12),
              // Cabecera de álbumes con botón "+" (estilo Spotify)
              if (isCompact)
                Tooltip(
                  message: 'Crear nuevo álbum',
                  child: IconButton(
                    onPressed: () => unawaited(showCreateAlbumDialog(context)),
                    style: IconButton.styleFrom(
                      backgroundColor: DajovColors.cyan.withValues(alpha: 0.16),
                      foregroundColor: DajovColors.cyanBright,
                    ),
                    icon: const Icon(Icons.add_rounded),
                  ),
                )
              else
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          'TUS ÁLBUMES',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: DajovColors.textMuted,
                                    letterSpacing: 1.3,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Crear nuevo álbum',
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          unawaited(showCreateAlbumDialog(context)),
                      icon: const Icon(
                        Icons.add_rounded,
                        size: 20,
                        color: DajovColors.cyanBright,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              // Carril de carátulas de álbumes (scroll independiente)
              Expanded(
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  itemCount: railAlbums.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (BuildContext context, int index) {
                    final DajovAlbum album = railAlbums[index];
                    if (isCompact) {
                      return Center(
                        child: Tooltip(
                          message: album.title,
                          child: InkWell(
                            onTap: () => unawaited(
                              showAlbumDetailModal(context, albumId: album.id),
                            ),
                            borderRadius: BorderRadius.circular(12),
                            child: AlbumArtThumbnail(
                              album: album,
                              size: 46,
                              borderRadius: 11,
                            ),
                          ),
                        ),
                      );
                    }
                    return InkWell(
                      onTap: () => unawaited(
                        showAlbumDetailModal(context, albumId: album.id),
                      ),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 5,
                        ),
                        child: Row(
                          children: <Widget>[
                            AlbumArtThumbnail(
                              album: album,
                              size: 42,
                              borderRadius: 10,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    album.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          color: DajovColors.textPrimary,
                                        ),
                                  ),
                                  Text(
                                    album.isUserCreated
                                        ? 'Álbum • ${album.tracks.length} pistas'
                                        : album.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: DajovColors.textMuted,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              const Divider(color: DajovColors.hairlineBorder, height: 1),
              const SizedBox(height: 8),
              Tooltip(
                message: '${profile.displayName} (${profile.email})',
                child: InkWell(
                  onTap: () => unawaited(showProfileAuthSheet(context)),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 4 : 8,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisAlignment: isCompact
                          ? MainAxisAlignment.center
                          : MainAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: DajovColors.cyanGlowGradient,
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: DajovColors.cyan.withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            profile.initials,
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(
                                  color: DajovColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        if (!isCompact) ...<Widget>[
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  profile.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                Text(
                                  profile.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: DajovColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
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

class _SidebarHeader extends StatelessWidget {
  const _SidebarHeader({
    required this.isCompact,
    required this.onToggleCompact,
  });

  final bool isCompact;
  final VoidCallback onToggleCompact;

  @override
  Widget build(BuildContext context) {
    if (isCompact) {
      return Column(
        children: <Widget>[
          const DajovBrandLogo(size: 38, showWordmark: false),
          const SizedBox(height: 8),
          IconButton(
            tooltip: 'Expandir menú',
            visualDensity: VisualDensity.compact,
            onPressed: onToggleCompact,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      );
    }

    return Row(
      children: <Widget>[
        const Expanded(
          child: DajovBrandLogo(size: 36, showWordmark: true),
        ),
        IconButton(
          tooltip: 'Contraer menú',
          visualDensity: VisualDensity.compact,
          onPressed: onToggleCompact,
          icon: const Icon(
            Icons.chevron_left_rounded,
            color: DajovColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.destination,
    required this.isSelected,
    required this.isCompact,
    required this.onTap,
  });

  final AppDestination destination;
  final bool isSelected;
  final bool isCompact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color activeTint = DajovColors.cyan.withValues(alpha: 0.14);

    final Widget item = Material(
      color: isSelected ? activeTint : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: AppDurations.fast,
          curve: AppDurations.curveStandard,
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 10 : 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? DajovColors.cyan.withValues(alpha: 0.32)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment:
                isCompact ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: <Widget>[
              Icon(
                isSelected ? destination.selectedIcon : destination.icon,
                color: isSelected
                    ? DajovColors.cyanBright
                    : DajovColors.textSecondary,
                size: 21,
              ),
              if (!isCompact) ...<Widget>[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: isSelected
                              ? DajovColors.textPrimary
                              : DajovColors.textSecondary,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                  ),
                ),
                if (isSelected)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: DajovColors.cyan,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );

    if (isCompact) {
      return Tooltip(message: destination.label, child: item);
    }
    return item;
  }
}
