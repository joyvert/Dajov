import 'dart:async';

import 'package:dajov/core/network/dio_provider.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/offline/data/offline_storage.dart';
import 'package:dajov/features/offline/domain/entities/offline_track_record.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dajov/features/search/domain/repositories/media_source_repository.dart';
import 'package:dajov/features/search/presentation/providers/search_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<OfflineStorage> offlineStorageProvider =
    Provider<OfflineStorage>((Ref ref) => OfflineStorage());

@immutable
class OfflineDownloadsState {
  const OfflineDownloadsState({
    this.downloadedTracks = const <String, OfflineTrackRecord>{},
    this.activeProgress = const <String, double>{},
    this.queuedTrackIds = const <String>{},
    this.isLoaded = false,
    this.lastError,
  });

  final Map<String, OfflineTrackRecord> downloadedTracks;
  final Map<String, double> activeProgress;
  final Set<String> queuedTrackIds;
  final bool isLoaded;
  final String? lastError;

  bool get isSupportedOnPlatform => !kIsWeb;

  int get totalBytes => downloadedTracks.values.fold<int>(
        0,
        (int sum, OfflineTrackRecord r) => sum + r.fileSizeBytes,
      );

  bool isTrackDownloaded(String trackId) =>
      downloadedTracks.containsKey(trackId);

  bool isTrackDownloading(String trackId) =>
      activeProgress.containsKey(trackId) || queuedTrackIds.contains(trackId);

  double? progressForTrack(String trackId) => activeProgress[trackId];

  String? localPathFor(String trackId) =>
      downloadedTracks[trackId]?.localAudioPath;

  bool isAlbumDownloaded(DajovAlbum album) {
    if (album.tracks.isEmpty) return false;
    return album.tracks.every(
      (DajovTrack t) => downloadedTracks.containsKey(t.id),
    );
  }

  bool isAlbumDownloading(DajovAlbum album) {
    return album.tracks.any((DajovTrack t) => isTrackDownloading(t.id));
  }

  double albumDownloadProgress(DajovAlbum album) {
    if (album.tracks.isEmpty) return 0.0;
    double acc = 0.0;
    for (final DajovTrack track in album.tracks) {
      if (isTrackDownloaded(track.id)) {
        acc += 1.0;
      } else {
        acc += activeProgress[track.id] ?? 0.0;
      }
    }
    return (acc / album.tracks.length).clamp(0.0, 1.0);
  }

  OfflineDownloadsState copyWith({
    Map<String, OfflineTrackRecord>? downloadedTracks,
    Map<String, double>? activeProgress,
    Set<String>? queuedTrackIds,
    bool? isLoaded,
    String? lastError,
    bool clearError = false,
  }) {
    return OfflineDownloadsState(
      downloadedTracks: downloadedTracks ?? this.downloadedTracks,
      activeProgress: activeProgress ?? this.activeProgress,
      queuedTrackIds: queuedTrackIds ?? this.queuedTrackIds,
      isLoaded: isLoaded ?? this.isLoaded,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class OfflineDownloadsNotifier extends Notifier<OfflineDownloadsState> {
  final Set<String> _inFlight = <String>{};

  @override
  OfflineDownloadsState build() {
    if (!kIsWeb) {
      unawaited(_hydrate());
    }
    return const OfflineDownloadsState(isLoaded: kIsWeb);
  }

  Future<void> _hydrate() async {
    final Map<String, OfflineTrackRecord> index =
        await ref.read(offlineStorageProvider).loadIndex();
    if (!ref.mounted) return;
    state = state.copyWith(
      downloadedTracks: index,
      isLoaded: true,
    );
  }

  Future<String?> resolveValidLocalAudioPath(String trackId) async {
    if (kIsWeb) return null;
    final String? cached = state.localPathFor(trackId);
    if (cached != null) return cached;
    return ref.read(offlineStorageProvider).getValidLocalAudioPath(trackId);
  }

  Future<bool> downloadTrack(DajovTrack track) async {
    if (kIsWeb) {
      state = state.copyWith(
        lastError:
            'Las descargas offline solo están disponibles en Android (.apk) y Windows (.exe).',
      );
      return false;
    }

    if (state.isTrackDownloaded(track.id)) return true;
    if (_inFlight.contains(track.id)) return false;
    _inFlight.add(track.id);

    state = state.copyWith(
      activeProgress: <String, double>{
        ...state.activeProgress,
        track.id: 0.02,
      },
      clearError: true,
    );

    try {
      final MediaSourceRepository repo = ref.read(mediaSourceRepositoryProvider);
      DajovTrack playable = track;
      if (!playable.isStreamable) {
        playable = await repo.resolvePlayableTrack(track);
      }

      String? audioUrl = playable.directAudioUrl;
      Map<String, String> headers = const <String, String>{};

      if (audioUrl == null || audioUrl.isEmpty) {
        final String? videoId = playable.videoId;
        if (videoId == null || videoId.isEmpty) {
          throw StateError('No se encontró flujo de audio para "${track.title}".');
        }
        final ResolvedMediaStreams streams = await repo.resolveStreams(
          videoId,
          preferredSource: SearchSourceMode.youtubeExplode,
        );
        audioUrl = streams.audioUrl;
        headers = streams.httpHeaders;
      }

      final OfflineTrackRecord record =
          await ref.read(offlineStorageProvider).downloadTrackAudio(
                dio: ref.read(dioProvider),
                track: playable,
                audioUrl: audioUrl,
                headers: headers,
                onProgress: (double progress) {
                  if (!ref.mounted) return;
                  final Map<String, double> nextProgress =
                      Map<String, double>.from(state.activeProgress)
                        ..[track.id] = progress;
                  state = state.copyWith(activeProgress: nextProgress);
                },
              );

      if (!ref.mounted) return true;
      final Map<String, OfflineTrackRecord> nextDownloaded =
          Map<String, OfflineTrackRecord>.from(state.downloadedTracks)
            ..[track.id] = record;
      final Map<String, double> nextProgress =
          Map<String, double>.from(state.activeProgress)..remove(track.id);
      final Set<String> nextQueued = Set<String>.from(state.queuedTrackIds)
        ..remove(track.id);

      state = state.copyWith(
        downloadedTracks: Map<String, OfflineTrackRecord>.unmodifiable(
          nextDownloaded,
        ),
        activeProgress: Map<String, double>.unmodifiable(nextProgress),
        queuedTrackIds: Set<String>.unmodifiable(nextQueued),
      );
      return true;
    } catch (_) {
      if (!ref.mounted) return false;
      final Map<String, double> nextProgress =
          Map<String, double>.from(state.activeProgress)..remove(track.id);
      final Set<String> nextQueued = Set<String>.from(state.queuedTrackIds)
        ..remove(track.id);
      state = state.copyWith(
        activeProgress: Map<String, double>.unmodifiable(nextProgress),
        queuedTrackIds: Set<String>.unmodifiable(nextQueued),
        lastError: 'No se pudo descargar "${track.title}". Verifica tu conexión.',
      );
      return false;
    } finally {
      _inFlight.remove(track.id);
    }
  }

  Future<void> downloadTracksBatch(List<DajovTrack> tracks) async {
    if (kIsWeb || tracks.isEmpty) return;

    final List<DajovTrack> pending = tracks
        .where((DajovTrack t) => !state.isTrackDownloaded(t.id))
        .toList(growable: false);
    if (pending.isEmpty) return;

    final Set<String> nextQueued = Set<String>.from(state.queuedTrackIds)
      ..addAll(pending.map((DajovTrack t) => t.id));
    state = state.copyWith(
      queuedTrackIds: Set<String>.unmodifiable(nextQueued),
      clearError: true,
    );

    for (final DajovTrack track in pending) {
      if (!ref.mounted) return;
      await downloadTrack(track);
    }
  }

  Future<void> downloadAlbum(DajovAlbum album) async {
    await downloadTracksBatch(album.tracks);
  }

  Future<void> removeTrackDownload(String trackId) async {
    await ref.read(offlineStorageProvider).deleteTrack(trackId);
    if (!ref.mounted) return;
    final Map<String, OfflineTrackRecord> nextDownloaded =
        Map<String, OfflineTrackRecord>.from(state.downloadedTracks)
          ..remove(trackId);
    state = state.copyWith(
      downloadedTracks: Map<String, OfflineTrackRecord>.unmodifiable(
        nextDownloaded,
      ),
    );
  }

  Future<void> removeAlbumDownloads(DajovAlbum album) async {
    for (final DajovTrack track in album.tracks) {
      await removeTrackDownload(track.id);
    }
  }

  Future<void> clearAllDownloads() async {
    await ref.read(offlineStorageProvider).clearAll();
    if (!ref.mounted) return;
    state = state.copyWith(
      downloadedTracks: const <String, OfflineTrackRecord>{},
      activeProgress: const <String, double>{},
      queuedTrackIds: const <String>{},
    );
  }
}

final NotifierProvider<OfflineDownloadsNotifier, OfflineDownloadsState>
    offlineDownloadsProvider =
    NotifierProvider<OfflineDownloadsNotifier, OfflineDownloadsState>(
  OfflineDownloadsNotifier.new,
);
