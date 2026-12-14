import 'dart:async';

import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/core/utils/duration_formatter.dart';
import 'package:dajov/features/library/presentation/widgets/add_to_album_dialog.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dajov/features/search/presentation/providers/search_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _queryController;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController();
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _queryController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _triggerSearch(String term) {
    _queryController.text = term;
    _queryController.selection = TextSelection.collapsed(offset: term.length);
    _focusNode.unfocus();
    unawaited(ref.read(searchControllerProvider.notifier).submitSearch(term));
  }

  @override
  Widget build(BuildContext context) {
    final SearchState searchState = ref.watch(searchControllerProvider);
    final SearchControllerNotifier searchNotifier =
        ref.read(searchControllerProvider.notifier);
    final DajovTrack activeTrack = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final bool isPlaying = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.isPlaying),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isMobile =
            constraints.maxWidth < AppBreakpoints.mobileMaxWidth;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 28,
            isMobile ? 16 : 24,
            isMobile ? 16 : 28,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Buscador inteligente',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Catálogo musical global: artistas, álbumes, canciones y videoclips HD.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _SourceModeBadge(
                    mode: searchState.sourceMode,
                    onToggle: () {
                      final SearchSourceMode next =
                          searchState.sourceMode ==
                                  SearchSourceMode.youtubeExplode
                              ? SearchSourceMode.pipedApi
                              : SearchSourceMode.youtubeExplode;
                      searchNotifier.setSourceMode(next);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _queryController,
                focusNode: _focusNode,
                textInputAction: TextInputAction.search,
                onChanged: searchNotifier.onQueryChanged,
                onSubmitted: _triggerSearch,
                decoration: InputDecoration(
                  hintText: 'Buscar canción, artista, álbum o videoclip...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (searchState.isLoadingSuggestions)
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: DajovColors.cyan,
                            ),
                          ),
                        ),
                      if (searchState.query.isNotEmpty)
                        IconButton(
                          tooltip: 'Limpiar búsqueda',
                          onPressed: () {
                            _queryController.clear();
                            searchNotifier.clearQuery();
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                      IconButton(
                        tooltip: 'Buscar',
                        onPressed: () => _triggerSearch(_queryController.text),
                        icon: const Icon(
                          Icons.arrow_forward_rounded,
                          color: DajovColors.cyan,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: SearchFilterType.values.map((SearchFilterType type) {
                  return ChoiceChip(
                    label: Text(type.label),
                    selected: searchState.filter == type,
                    onSelected: (_) => searchNotifier.setFilter(type),
                  );
                }).toList(growable: false),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: _buildBody(
                  context: context,
                  searchState: searchState,
                  searchNotifier: searchNotifier,
                  activeTrack: activeTrack,
                  isPlaying: isPlaying,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required SearchState searchState,
    required SearchControllerNotifier searchNotifier,
    required DajovTrack activeTrack,
    required bool isPlaying,
  }) {
    if (searchState.suggestions.isNotEmpty && !searchState.isSearching) {
      return ListView(
        physics: const BouncingScrollPhysics(),
        children: <Widget>[
          DajovGlassContainer.panel(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: Text(
                    'SUGERENCIAS',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: DajovColors.cyan,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                        ),
                  ),
                ),
                ...searchState.suggestions.map(
                  (String suggestion) => ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.north_west_rounded,
                      size: 18,
                      color: DajovColors.textSecondary,
                    ),
                    title: Text(
                      suggestion,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    onTap: () => _triggerSearch(suggestion),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (searchState.isSearching) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(color: DajovColors.cyan),
            SizedBox(height: 14),
            Text('Buscando pistas y videoclips HD...'),
          ],
        ),
      );
    }

    if (searchState.errorMessage != null) {
      return Center(
        child: DajovGlassContainer.panel(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.cloud_off_rounded,
                size: 40,
                color: DajovColors.error,
              ),
              const SizedBox(height: 10),
              Text(
                searchState.errorMessage!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: DajovColors.cyan,
                  foregroundColor: DajovColors.petrolDark,
                ),
                onPressed: () => _triggerSearch(searchState.query),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (!searchState.hasSearched) {
      return _IdleSearchView(
        recentSearches: searchState.recentSearches,
        recommendedTracks: searchState.trendingTracks,
        activeTrack: activeTrack,
        onTapQuery: _triggerSearch,
        onRemoveHistory: (String term) =>
            unawaited(searchNotifier.removeHistoryEntry(term)),
        onClearHistory: () => unawaited(searchNotifier.clearHistory()),
        onSelectTrack: (DajovTrack track, PlaybackMode mode) {
          unawaited(
            ref.read(playerUiProvider.notifier).selectTrack(
                  track,
                  queue: searchState.trendingTracks,
                  preferredMode: mode,
                ),
          );
          if (mode == PlaybackMode.video) {
            ref.read(navigationProvider.notifier).setPlayerExpanded(true);
          }
        },
      );
    }

    if (searchState.results.isEmpty) {
      return Center(
        child: DajovGlassContainer.panel(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.search_off_rounded,
                size: 40,
                color: DajovColors.cyan,
              ),
              const SizedBox(height: 10),
              Text(
                'Sin resultados para "${searchState.query}"',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Prueba con otro término o cambia entre YouTube y Piped.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      itemCount: searchState.results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int index) {
        final DajovTrack track = searchState.results[index];
        final bool isSelected = track.id == activeTrack.id;

        return _SearchResultTile(
          track: track,
          isSelected: isSelected,
          isPlaying: isSelected && isPlaying,
          onPlayAudio: () => unawaited(
            ref.read(playerUiProvider.notifier).selectTrack(
                  track,
                  queue: searchState.results,
                  preferredMode: PlaybackMode.audio,
                ),
          ),
          onPlayVideo: () {
            unawaited(
              ref.read(playerUiProvider.notifier).selectTrack(
                    track,
                    queue: searchState.results,
                    preferredMode: PlaybackMode.video,
                  ),
            );
            ref.read(navigationProvider.notifier).setPlayerExpanded(true);
          },
        );
      },
    );
  }
}

class _SourceModeBadge extends StatelessWidget {
  const _SourceModeBadge({
    required this.mode,
    required this.onToggle,
  });

  final SearchSourceMode mode;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Cambiar fuente entre YouTube Directo y Piped API',
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(18),
        child: DajovGlassContainer.pill(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.hub_outlined,
                size: 15,
                color: DajovColors.cyan,
              ),
              const SizedBox(width: 6),
              Text(
                mode.label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: DajovColors.cyanBright,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IdleSearchView extends StatelessWidget {
  const _IdleSearchView({
    required this.recentSearches,
    required this.recommendedTracks,
    required this.activeTrack,
    required this.onTapQuery,
    required this.onRemoveHistory,
    required this.onClearHistory,
    required this.onSelectTrack,
  });

  final List<String> recentSearches;
  final List<DajovTrack> recommendedTracks;
  final DajovTrack activeTrack;
  final ValueChanged<String> onTapQuery;
  final ValueChanged<String> onRemoveHistory;
  final VoidCallback onClearHistory;
  final void Function(DajovTrack track, PlaybackMode mode) onSelectTrack;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      children: <Widget>[
        if (recentSearches.isNotEmpty) ...<Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'Búsquedas recientes',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              TextButton(
                onPressed: onClearHistory,
                child: const Text('Limpiar'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: recentSearches.map((String term) {
              return InputChip(
                label: Text(term),
                avatar: const Icon(
                  Icons.history_rounded,
                  size: 16,
                  color: DajovColors.cyan,
                ),
                onPressed: () => onTapQuery(term),
                onDeleted: () => onRemoveHistory(term),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 22),
        ],
        Text(
          'Sugerencias listas para reproducir',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        ...recommendedTracks.map(
          (DajovTrack track) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SearchResultTile(
              track: track,
              isSelected: track.id == activeTrack.id,
              isPlaying: false,
              onPlayAudio: () => onSelectTrack(track, PlaybackMode.audio),
              onPlayVideo: () => onSelectTrack(track, PlaybackMode.video),
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({
    required this.track,
    required this.isSelected,
    required this.isPlaying,
    required this.onPlayAudio,
    required this.onPlayVideo,
  });

  final DajovTrack track;
  final bool isSelected;
  final bool isPlaying;
  final VoidCallback onPlayAudio;
  final VoidCallback onPlayVideo;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPlayAudio,
      borderRadius: BorderRadius.circular(18),
      child: DajovGlassContainer(
        style: GlassStyle(
          blurSigma: 14,
          tintColor: isSelected
              ? DajovColors.cyan.withValues(alpha: 0.14)
              : DajovColors.glassFill,
          borderColor:
              isSelected ? DajovColors.cyan : DajovColors.hairlineBorder,
          borderRadius: const BorderRadius.all(Radius.circular(18)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: <Widget>[
            TrackArtwork(
              track: track,
              size: 54,
              borderRadius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: isSelected
                              ? DajovColors.cyanBright
                              : DajovColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${track.artist} • ${DurationFormatter.format(track.duration)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DajovColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            if (track.hasOfficialVideo)
              IconButton(
                tooltip: 'Abrir en Video HD',
                onPressed: onPlayVideo,
                icon: const Icon(
                  Icons.videocam_rounded,
                  size: 20,
                  color: DajovColors.cyan,
                ),
              ),
            IconButton(
              tooltip: 'Añadir a un álbum',
              onPressed: () => unawaited(
                showAddToAlbumDialog(context, track: track),
              ),
              icon: const Icon(
                Icons.playlist_add_rounded,
                size: 20,
                color: DajovColors.textSecondary,
              ),
            ),
            IconButton(
              tooltip: 'Reproducir audio HQ',
              onPressed: onPlayAudio,
              icon: Icon(
                isPlaying
                    ? Icons.equalizer_rounded
                    : Icons.play_arrow_rounded,
                color: isSelected
                    ? DajovColors.cyanBright
                    : DajovColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
