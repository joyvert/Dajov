import 'dart:async';

import 'package:dajov/core/network/dio_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/data/datasources/invidious_remote_datasource.dart';
import 'package:dajov/features/search/data/datasources/itunes_music_datasource.dart';
import 'package:dajov/features/search/data/datasources/piped_remote_datasource.dart';
import 'package:dajov/features/search/data/datasources/search_history_storage.dart';
import 'package:dajov/features/search/data/datasources/youtube_explode_datasource.dart';
import 'package:dajov/features/search/data/datasources/ytmusic_innertube_datasource.dart';
import 'package:dajov/features/search/data/repositories/media_source_repository_impl.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dajov/features/search/domain/repositories/media_source_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<MediaSourceRepository> mediaSourceRepositoryProvider =
    Provider<MediaSourceRepository>((Ref ref) {
  final dio = ref.watch(dioProvider);
  final MediaSourceRepositoryImpl repository = MediaSourceRepositoryImpl(
    youtubeDatasource: YoutubeExplodeDatasource(),
    ytMusicDatasource: YtMusicInnerTubeDatasource(dio: dio),
    itunesDatasource: ItunesMusicDatasource(dio: dio),
    pipedDatasource: PipedRemoteDatasource(dio: dio),
    invidiousDatasource: InvidiousRemoteDatasource(dio: dio),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final Provider<SearchHistoryStorage> searchHistoryStorageProvider =
    Provider<SearchHistoryStorage>((Ref ref) => SearchHistoryStorage());

@immutable
class SearchState {
  const SearchState({
    this.query = '',
    this.filter = SearchFilterType.all,
    this.sourceMode =
        kIsWeb ? SearchSourceMode.pipedApi : SearchSourceMode.youtubeExplode,
    this.results = const <DajovTrack>[],
    this.suggestions = const <String>[],
    this.recentSearches = const <String>[],
    this.trendingTracks = DajovFeaturedCatalog.showcase,
    this.isSearching = false,
    this.isLoadingSuggestions = false,
    this.isLoadingTrending = false,
    this.hasSearched = false,
    this.errorMessage,
  });

  final String query;
  final SearchFilterType filter;
  final SearchSourceMode sourceMode;
  final List<DajovTrack> results;
  final List<String> suggestions;
  final List<String> recentSearches;
  final List<DajovTrack> trendingTracks;
  final bool isSearching;
  final bool isLoadingSuggestions;
  final bool isLoadingTrending;
  final bool hasSearched;
  final String? errorMessage;

  SearchState copyWith({
    String? query,
    SearchFilterType? filter,
    SearchSourceMode? sourceMode,
    List<DajovTrack>? results,
    List<String>? suggestions,
    List<String>? recentSearches,
    List<DajovTrack>? trendingTracks,
    bool? isSearching,
    bool? isLoadingSuggestions,
    bool? isLoadingTrending,
    bool? hasSearched,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SearchState(
      query: query ?? this.query,
      filter: filter ?? this.filter,
      sourceMode: sourceMode ?? this.sourceMode,
      results: results ?? this.results,
      suggestions: suggestions ?? this.suggestions,
      recentSearches: recentSearches ?? this.recentSearches,
      trendingTracks: trendingTracks ?? this.trendingTracks,
      isSearching: isSearching ?? this.isSearching,
      isLoadingSuggestions: isLoadingSuggestions ?? this.isLoadingSuggestions,
      isLoadingTrending: isLoadingTrending ?? this.isLoadingTrending,
      hasSearched: hasSearched ?? this.hasSearched,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SearchState &&
        other.query == query &&
        other.filter == filter &&
        other.sourceMode == sourceMode &&
        listEquals(other.results, results) &&
        listEquals(other.suggestions, suggestions) &&
        listEquals(other.recentSearches, recentSearches) &&
        listEquals(other.trendingTracks, trendingTracks) &&
        other.isSearching == isSearching &&
        other.isLoadingSuggestions == isLoadingSuggestions &&
        other.isLoadingTrending == isLoadingTrending &&
        other.hasSearched == hasSearched &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
        query,
        filter,
        sourceMode,
        Object.hashAll(results),
        Object.hashAll(suggestions),
        Object.hashAll(recentSearches),
        Object.hashAll(trendingTracks),
        isSearching,
        isLoadingSuggestions,
        isLoadingTrending,
        hasSearched,
        errorMessage,
      );
}

class SearchControllerNotifier extends Notifier<SearchState> {
  Timer? _suggestionDebounce;
  int _searchGeneration = 0;
  int _suggestionGeneration = 0;

  @override
  SearchState build() {
    ref.onDispose(() {
      _suggestionDebounce?.cancel();
    });
    unawaited(_loadInitialHistory());
    return const SearchState();
  }

  Future<void> _loadInitialHistory() async {
    final List<String> history =
        await ref.read(searchHistoryStorageProvider).load();
    if (!ref.mounted) return;
    state = state.copyWith(recentSearches: history);
  }

  Future<void> refreshTrending() async {
    if (state.isLoadingTrending) return;
    state = state.copyWith(isLoadingTrending: true, clearError: true);
    try {
      final List<DajovTrack> tracks =
          await ref.read(mediaSourceRepositoryProvider).getTrendingTracks(
                preferredSource: state.sourceMode,
              );
      if (!ref.mounted) return;
      state = state.copyWith(
        trendingTracks: tracks,
        isLoadingTrending: false,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoadingTrending: false);
    }
  }

  void onQueryChanged(String value) {
    state = state.copyWith(query: value, clearError: true);
    _suggestionDebounce?.cancel();

    final String trimmed = value.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(
        suggestions: const <String>[],
        isLoadingSuggestions: false,
        hasSearched: false,
        results: const <DajovTrack>[],
      );
      return;
    }

    _suggestionDebounce = Timer(
      const Duration(milliseconds: 260),
      () => unawaited(_fetchSuggestions(trimmed)),
    );
  }

  Future<void> _fetchSuggestions(String query) async {
    final int token = ++_suggestionGeneration;
    state = state.copyWith(isLoadingSuggestions: true);
    try {
      final List<String> suggestions =
          await ref.read(mediaSourceRepositoryProvider).getSuggestions(
                query,
                preferredSource: state.sourceMode,
              );
      if (!ref.mounted || token != _suggestionGeneration) return;
      state = state.copyWith(
        suggestions: suggestions,
        isLoadingSuggestions: false,
      );
    } catch (_) {
      if (!ref.mounted || token != _suggestionGeneration) return;
      state = state.copyWith(
        suggestions: const <String>[],
        isLoadingSuggestions: false,
      );
    }
  }

  Future<void> submitSearch(String rawQuery) async {
    final String query = rawQuery.trim();
    _suggestionDebounce?.cancel();
    if (query.isEmpty) return;

    final int token = ++_searchGeneration;
    state = state.copyWith(
      query: query,
      isSearching: true,
      hasSearched: true,
      suggestions: const <String>[],
      clearError: true,
    );

    final List<String> updatedHistory =
        await ref.read(searchHistoryStorageProvider).add(query);
    if (!ref.mounted) return;
    state = state.copyWith(recentSearches: updatedHistory);

    try {
      final List<DajovTrack> found =
          await ref.read(mediaSourceRepositoryProvider).searchTracks(
                query,
                filter: state.filter,
                preferredSource: state.sourceMode,
              );
      if (!ref.mounted || token != _searchGeneration) return;
      state = state.copyWith(
        results: found,
        isSearching: false,
      );
    } catch (error) {
      if (!ref.mounted || token != _searchGeneration) return;
      state = state.copyWith(
        isSearching: false,
        errorMessage:
            'No se pudo completar la búsqueda. Verifica tu conexión o cambia de fuente.',
      );
    }
  }

  void setFilter(SearchFilterType filter) {
    if (state.filter == filter) return;
    state = state.copyWith(filter: filter);
    if (state.hasSearched && state.query.trim().isNotEmpty) {
      unawaited(submitSearch(state.query));
    }
  }

  void setSourceMode(SearchSourceMode mode) {
    if (state.sourceMode == mode) return;
    state = state.copyWith(sourceMode: mode);
    if (state.hasSearched && state.query.trim().isNotEmpty) {
      unawaited(submitSearch(state.query));
    }
  }

  void clearQuery() {
    _suggestionDebounce?.cancel();
    state = state.copyWith(
      query: '',
      suggestions: const <String>[],
      results: const <DajovTrack>[],
      hasSearched: false,
      isSearching: false,
      isLoadingSuggestions: false,
      clearError: true,
    );
  }

  Future<void> removeHistoryEntry(String query) async {
    final List<String> updated =
        await ref.read(searchHistoryStorageProvider).remove(query);
    if (!ref.mounted) return;
    state = state.copyWith(recentSearches: updated);
  }

  Future<void> clearHistory() async {
    final List<String> updated =
        await ref.read(searchHistoryStorageProvider).clear();
    if (!ref.mounted) return;
    state = state.copyWith(recentSearches: updated);
  }
}

final NotifierProvider<SearchControllerNotifier, SearchState>
    searchControllerProvider =
    NotifierProvider<SearchControllerNotifier, SearchState>(
  SearchControllerNotifier.new,
);
