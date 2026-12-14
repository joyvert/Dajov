import 'dart:async';

import 'package:dajov/core/network/dio_provider.dart';
import 'package:dajov/features/lyrics/data/datasources/lrclib_remote_datasource.dart';
import 'package:dajov/features/lyrics/data/repositories/lyrics_repository_impl.dart';
import 'package:dajov/features/lyrics/domain/entities/lyric_line.dart';
import 'package:dajov/features/lyrics/domain/repositories/lyrics_repository.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<LyricsRepository> lyricsRepositoryProvider =
    Provider<LyricsRepository>((Ref ref) {
  return LyricsRepositoryImpl(
    remoteDatasource: LrclibRemoteDatasource(dio: ref.watch(dioProvider)),
  );
});

enum LyricsLoadStatus { idle, loading, loaded, notFound, error }

@immutable
class LyricsState {
  const LyricsState({
    required this.trackId,
    this.status = LyricsLoadStatus.idle,
    this.lyrics,
    this.syncOffsetMs = 0,
    this.errorMessage,
  });

  final String trackId;
  final LyricsLoadStatus status;
  final TrackLyrics? lyrics;
  final int syncOffsetMs;
  final String? errorMessage;

  Duration get syncOffset => Duration(milliseconds: syncOffsetMs);

  LyricsState copyWith({
    String? trackId,
    LyricsLoadStatus? status,
    TrackLyrics? lyrics,
    int? syncOffsetMs,
    String? errorMessage,
    bool clearLyrics = false,
    bool clearError = false,
  }) {
    return LyricsState(
      trackId: trackId ?? this.trackId,
      status: status ?? this.status,
      lyrics: clearLyrics ? null : (lyrics ?? this.lyrics),
      syncOffsetMs: syncOffsetMs ?? this.syncOffsetMs,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LyricsState &&
        other.trackId == trackId &&
        other.status == status &&
        other.lyrics == lyrics &&
        other.syncOffsetMs == syncOffsetMs &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode =>
      Object.hash(trackId, status, lyrics, syncOffsetMs, errorMessage);
}

class LyricsNotifier extends Notifier<LyricsState> {
  int _fetchToken = 0;

  @override
  LyricsState build() {
    final DajovTrack currentTrack = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final TrackLyrics? cached =
        ref.read(lyricsRepositoryProvider).getCachedLyrics(currentTrack.id);

    if (cached != null) {
      return LyricsState(
        trackId: currentTrack.id,
        status: LyricsLoadStatus.loaded,
        lyrics: cached,
      );
    }

    unawaited(_loadTrack(currentTrack));
    return LyricsState(
      trackId: currentTrack.id,
      status: LyricsLoadStatus.loading,
    );
  }

  Future<void> _loadTrack(
    DajovTrack track, {
    String? customQuery,
    bool forceRefresh = false,
  }) async {
    final int token = ++_fetchToken;

    try {
      final TrackLyrics? resolved =
          await ref.read(lyricsRepositoryProvider).fetchLyricsForTrack(
                track,
                customQuery: customQuery,
                forceRefresh: forceRefresh,
              );

      if (!ref.mounted || token != _fetchToken) return;

      if (resolved == null || !resolved.hasAnyLyrics) {
        state = state.copyWith(
          trackId: track.id,
          status: LyricsLoadStatus.notFound,
          clearLyrics: true,
          clearError: true,
        );
        return;
      }

      state = state.copyWith(
        trackId: track.id,
        status: LyricsLoadStatus.loaded,
        lyrics: resolved,
        clearError: true,
      );
    } catch (_) {
      if (!ref.mounted || token != _fetchToken) return;
      state = state.copyWith(
        trackId: track.id,
        status: LyricsLoadStatus.error,
        clearLyrics: true,
        errorMessage: 'No se pudo consultar LRCLIB. Verifica tu conexión.',
      );
    }
  }

  Future<void> refresh({String? customQuery}) async {
    final DajovTrack currentTrack = ref.read(playerUiProvider).currentTrack;
    state = state.copyWith(
      trackId: currentTrack.id,
      status: LyricsLoadStatus.loading,
      clearError: true,
    );
    await _loadTrack(
      currentTrack,
      customQuery: customQuery,
      forceRefresh: true,
    );
  }

  void adjustSyncOffset(int deltaMs) {
    final int next = (state.syncOffsetMs + deltaMs).clamp(-10000, 10000);
    state = state.copyWith(syncOffsetMs: next);
  }

  void resetSyncOffset() {
    state = state.copyWith(syncOffsetMs: 0);
  }
}

final NotifierProvider<LyricsNotifier, LyricsState> lyricsProvider =
    NotifierProvider<LyricsNotifier, LyricsState>(
  LyricsNotifier.new,
);
