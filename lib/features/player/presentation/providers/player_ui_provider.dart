import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:dajov/core/network/connectivity_probe.dart';
import 'package:dajov/core/platform/android_background_bridge.dart';
import 'package:dajov/core/theme/ambient_palette_provider.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/wrapped/presentation/providers/listening_stats_provider.dart';
import 'package:dajov/features/listen_together/presentation/providers/listen_together_provider.dart';
import 'package:dajov/features/offline/presentation/providers/offline_downloads_provider.dart';
import 'package:dajov/features/player/data/engine/dajov_audio_handler.dart';
import 'package:dajov/features/player/data/engine/dajov_media_engine.dart';
import 'package:dajov/features/player/data/engine/web_youtube_bridge.dart';
import 'package:dajov/features/player/domain/entities/dajov_eq_preset.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/domain/entities/playback_enums.dart';
import 'package:dajov/features/player/presentation/providers/player_engine_providers.dart';
import 'package:dajov/features/profile/data/datasources/offline_account_cache.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:dajov/features/search/domain/repositories/media_source_repository.dart';
import 'package:dajov/features/search/presentation/providers/search_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:dajov/features/player/domain/entities/playback_enums.dart';

@immutable
class PlayerUiState {
  const PlayerUiState({
    required this.currentTrack,
    required this.queue,
    required this.isPlaying,
    required this.mode,
    required this.position,
    required this.duration,
    required this.bufferedPosition,
    required this.volume,
    required this.isMuted,
    required this.isShuffleEnabled,
    required this.repeatMode,
    required this.favoriteIds,
    this.favoriteTracksById = const <String, DajovTrack>{},
    this.isBuffering = false,
    this.isSwitchingMode = false,
    this.hasActiveStream = false,
    this.hasVideoFrame = false,
    this.isPlayingOffline = false,
    this.crossfadeSeconds = 2,
    this.highVolumeMode = true,
    this.eqConfig = const DajovAudioEqConfig(),
    this.videoQualityLabel,
    this.audioBitrateKbps,
    this.errorMessage,
  });

  final DajovTrack currentTrack;
  final List<DajovTrack> queue;
  final bool isPlaying;
  final PlaybackMode mode;
  final Duration position;
  final Duration duration;
  final Duration bufferedPosition;
  final double volume;
  final bool isMuted;
  final bool isShuffleEnabled;
  final PlaybackRepeatMode repeatMode;
  final Set<String> favoriteIds;
  final Map<String, DajovTrack> favoriteTracksById;
  final bool isBuffering;
  final bool isSwitchingMode;
  final bool hasActiveStream;
  final bool hasVideoFrame;
  final bool isPlayingOffline;
  final int crossfadeSeconds;
  final bool highVolumeMode;
  final DajovAudioEqConfig eqConfig;
  final String? videoQualityLabel;
  final int? audioBitrateKbps;
  final String? errorMessage;

  bool get isCurrentFavorite => favoriteIds.contains(currentTrack.id);

  bool get canUseVideo => currentTrack.hasOfficialVideo && !isPlayingOffline;

  bool get isBusy => isBuffering || isSwitchingMode;

  Duration get effectiveDuration =>
      duration > Duration.zero ? duration : currentTrack.duration;

  double get progress {
    final int totalMs = effectiveDuration.inMilliseconds;
    if (totalMs <= 0) return 0.0;
    return (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  double get bufferedProgress {
    final int totalMs = effectiveDuration.inMilliseconds;
    if (totalMs <= 0) return 0.0;
    return (bufferedPosition.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  PlayerUiState copyWith({
    DajovTrack? currentTrack,
    List<DajovTrack>? queue,
    bool? isPlaying,
    PlaybackMode? mode,
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    double? volume,
    bool? isMuted,
    bool? isShuffleEnabled,
    PlaybackRepeatMode? repeatMode,
    Set<String>? favoriteIds,
    Map<String, DajovTrack>? favoriteTracksById,
    bool? isBuffering,
    bool? isSwitchingMode,
    bool? hasActiveStream,
    bool? hasVideoFrame,
    bool? isPlayingOffline,
    int? crossfadeSeconds,
    bool? highVolumeMode,
    DajovAudioEqConfig? eqConfig,
    String? videoQualityLabel,
    int? audioBitrateKbps,
    String? errorMessage,
    bool clearError = false,
    bool clearStreamMetadata = false,
  }) {
    return PlayerUiState(
      currentTrack: currentTrack ?? this.currentTrack,
      queue: queue ?? this.queue,
      isPlaying: isPlaying ?? this.isPlaying,
      mode: mode ?? this.mode,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      volume: volume ?? this.volume,
      isMuted: isMuted ?? this.isMuted,
      isShuffleEnabled: isShuffleEnabled ?? this.isShuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      favoriteIds: favoriteIds ?? this.favoriteIds,
      favoriteTracksById: favoriteTracksById ?? this.favoriteTracksById,
      isBuffering: isBuffering ?? this.isBuffering,
      isSwitchingMode: isSwitchingMode ?? this.isSwitchingMode,
      hasActiveStream: hasActiveStream ?? this.hasActiveStream,
      hasVideoFrame: hasVideoFrame ?? this.hasVideoFrame,
      isPlayingOffline: isPlayingOffline ?? this.isPlayingOffline,
      crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
      highVolumeMode: highVolumeMode ?? this.highVolumeMode,
      eqConfig: eqConfig ?? this.eqConfig,
      videoQualityLabel: clearStreamMetadata
          ? null
          : (videoQualityLabel ?? this.videoQualityLabel),
      audioBitrateKbps: clearStreamMetadata
          ? null
          : (audioBitrateKbps ?? this.audioBitrateKbps),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PlayerUiState &&
        other.currentTrack == currentTrack &&
        listEquals(other.queue, queue) &&
        other.isPlaying == isPlaying &&
        other.mode == mode &&
        other.position == position &&
        other.duration == duration &&
        other.bufferedPosition == bufferedPosition &&
        other.volume == volume &&
        other.isMuted == isMuted &&
        other.isShuffleEnabled == isShuffleEnabled &&
        other.repeatMode == repeatMode &&
        setEquals(other.favoriteIds, favoriteIds) &&
        mapEquals(other.favoriteTracksById, favoriteTracksById) &&
        other.isBuffering == isBuffering &&
        other.isSwitchingMode == isSwitchingMode &&
        other.hasActiveStream == hasActiveStream &&
        other.hasVideoFrame == hasVideoFrame &&
        other.isPlayingOffline == isPlayingOffline &&
        other.crossfadeSeconds == crossfadeSeconds &&
        other.highVolumeMode == highVolumeMode &&
        other.eqConfig == eqConfig &&
        other.videoQualityLabel == videoQualityLabel &&
        other.audioBitrateKbps == audioBitrateKbps &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
        currentTrack,
        Object.hashAll(queue),
        isPlaying,
        mode,
        position,
        duration,
        bufferedPosition,
        volume,
        isMuted,
        isShuffleEnabled,
        repeatMode,
        Object.hashAllUnordered(favoriteIds),
        isBuffering,
        isSwitchingMode,
        hasActiveStream,
        hasVideoFrame,
        isPlayingOffline,
        crossfadeSeconds,
        highVolumeMode,
        eqConfig,
        videoQualityLabel,
        audioBitrateKbps,
        errorMessage,
      ]);
}

class PlayerUiNotifier extends Notifier<PlayerUiState> {
  final math.Random _random = math.Random();
  final List<StreamSubscription<dynamic>> _engineSubscriptions =
      <StreamSubscription<dynamic>>[];
  int _loadGeneration = 0;
  int _recoveryAttemptsForGeneration = 0;
  int _videoRecoveryAttemptsForGeneration = 0;
  bool _isRecoveringFromEngineError = false;
  bool _isLoadingTrack = false;
  bool _recordStatsForCurrentTrack = true;
  ResolvedMediaStreams? _activeStreams;
  final Set<String> _prefetchedTrackIds = <String>{};
  Timer? _webPollTimer;
  Timer? _playbackWatchdogTimer;
  Timer? _videoSwitchWatchdogTimer;
  Timer? _backgroundVideoWarmupTimer;
  Timer? _bufferingStallTimer;
  Duration? _bufferingStallSnapshotPos;
  Timer? _crossfadeTimer;
  int _crossfadeTriggeredGeneration = -1;
  Duration? _pendingFadeInDuration;
  bool _webHandledCompleted = false;
  DateTime? _webLoadStartedAt;

  bool get _useWebYouTube => kIsWeb && WebYouTubeBridge.instance.isAvailable;

  @override
  PlayerUiState build() {
    const List<DajovTrack> initialQueue = DajovFeaturedCatalog.showcase;
    final DajovTrack initialTrack = initialQueue.first;

    final DajovMediaEngine? engine = ref.watch(mediaEngineProvider);
    final DajovAudioHandler? audioHandler = ref.watch(audioHandlerProvider);

    _bindEngine(
      engine,
      audioHandler,
      initialVolume: 1.0,
    );
    _bindWebYouTubePoller();
    unawaited(_loadAudioPreferences());

    ref.onDispose(() {
      _webPollTimer?.cancel();
      _webPollTimer = null;
      _playbackWatchdogTimer?.cancel();
      _playbackWatchdogTimer = null;
      _videoSwitchWatchdogTimer?.cancel();
      _videoSwitchWatchdogTimer = null;
      _backgroundVideoWarmupTimer?.cancel();
      _backgroundVideoWarmupTimer = null;
      _bufferingStallTimer?.cancel();
      _bufferingStallTimer = null;
      _crossfadeTimer?.cancel();
      _crossfadeTimer = null;
      for (final StreamSubscription<dynamic> sub in _engineSubscriptions) {
        unawaited(sub.cancel());
      }
      _engineSubscriptions.clear();
    });

    return PlayerUiState(
      currentTrack: initialTrack,
      queue: initialQueue,
      isPlaying: false,
      mode: PlaybackMode.audio,
      position: Duration.zero,
      duration: initialTrack.duration,
      bufferedPosition: Duration.zero,
      volume: 1.0,
      isMuted: false,
      isShuffleEnabled: false,
      repeatMode: PlaybackRepeatMode.all,
      favoriteIds: const <String>{},
    );
  }

  static const String _volumePrefKey = 'dajov_audio_volume_v1';
  static const String _crossfadePrefKey = 'dajov_audio_crossfade_sec_v1';
  static const String _highVolumePrefKey = 'dajov_audio_high_volume_v1';
  static const String _lastTrackPrefKey = 'dajov_last_track_v1';
  static const String _eqEnabledPrefKey = 'dajov_audio_eq_enabled_v1';
  static const String _eqPresetPrefKey = 'dajov_audio_eq_preset_v1';
  static const String _eqBandsPrefKey = 'dajov_audio_eq_bands_v1';

  Future<void> _loadAudioPreferences() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final double savedVol =
          (prefs.getDouble(_volumePrefKey) ?? 1.0).clamp(0.0, 1.0);
      final int savedCrossfade =
          (prefs.getInt(_crossfadePrefKey) ?? 2).clamp(0, 4);
      final bool savedHighVolume = prefs.getBool(_highVolumePrefKey) ?? true;
      final bool eqEnabled = prefs.getBool(_eqEnabledPrefKey) ?? true;
      final DajovEqPresetId eqPreset =
          DajovEqPresetId.fromId(prefs.getString(_eqPresetPrefKey));
      List<double> eqBands = eqPreset.gainsDb;
      final String? rawBands = prefs.getString(_eqBandsPrefKey);
      if (rawBands != null && rawBands.isNotEmpty) {
        final Object? decoded = jsonDecode(rawBands);
        if (decoded is List<dynamic> && decoded.length == 5) {
          eqBands = decoded
              .map((dynamic e) => (e is num ? e.toDouble() : 0.0)
                  .clamp(DajovAudioEqConfig.minGainDb, DajovAudioEqConfig.maxGainDb))
              .toList(growable: false);
        }
      }
      final DajovAudioEqConfig loadedEq = DajovAudioEqConfig(
        enabled: eqEnabled,
        preset: eqPreset,
        bandsDb: eqBands,
      );
      if (!ref.mounted) return;
      DajovTrack? restoredTrack;
      final String? rawLastTrack = prefs.getString(_lastTrackPrefKey);
      if (rawLastTrack != null &&
          rawLastTrack.isNotEmpty &&
          !state.hasActiveStream &&
          !state.isPlaying &&
          !_isLoadingTrack) {
        try {
          final Object? decodedTrack = jsonDecode(rawLastTrack);
          if (decodedTrack is Map<String, dynamic>) {
            final DajovTrack candidate = DajovTrack.fromJson(decodedTrack);
            if (candidate.id.isNotEmpty && candidate.title.isNotEmpty) {
              restoredTrack = candidate;
            }
          }
        } catch (_) {}
      }
      state = state.copyWith(
        currentTrack: restoredTrack ?? state.currentTrack,
        duration: restoredTrack?.duration ?? state.duration,
        queue: restoredTrack != null
            ? _resolveNextQueue(restoredTrack, state.queue)
            : state.queue,
        volume: savedVol,
        isMuted: savedVol == 0.0,
        crossfadeSeconds: savedCrossfade,
        highVolumeMode: savedHighVolume,
        eqConfig: loadedEq,
      );
      if (_useWebYouTube) {
        WebYouTubeBridge.instance.setHighVolumeMode(savedHighVolume);
        WebYouTubeBridge.instance.setEqBands(
          enabled: loadedEq.enabled,
          bandsDb: loadedEq.effectiveBandsDb,
        );
        WebYouTubeBridge.instance.setVolume(savedVol);
      }
      final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
      if (engine != null) {
        unawaited(engine.setHighVolumeMode(savedHighVolume));
        unawaited(engine.setEqualizerConfig(loadedEq));
        unawaited(engine.setVolume(savedVol));
      }
    } catch (_) {}
  }

  Future<void> setHighVolumeMode(bool enabled) async {
    state = state.copyWith(highVolumeMode: enabled);
    if (_useWebYouTube) {
      WebYouTubeBridge.instance.setHighVolumeMode(enabled);
    }
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine != null) {
      await engine.setHighVolumeMode(enabled);
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_highVolumePrefKey, enabled);
    } catch (_) {}
  }

  Future<void> _applyAndPersistEq(DajovAudioEqConfig nextEq) async {
    state = state.copyWith(eqConfig: nextEq);
    if (_useWebYouTube) {
      WebYouTubeBridge.instance.setEqBands(
        enabled: nextEq.enabled,
        bandsDb: nextEq.effectiveBandsDb,
      );
    }
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine != null) {
      await engine.setEqualizerConfig(nextEq);
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_eqEnabledPrefKey, nextEq.enabled);
      await prefs.setString(_eqPresetPrefKey, nextEq.preset.id);
      await prefs.setString(_eqBandsPrefKey, jsonEncode(nextEq.bandsDb));
    } catch (_) {}
  }

  Future<void> setEqEnabled(bool enabled) async {
    await _applyAndPersistEq(state.eqConfig.copyWith(enabled: enabled));
  }

  Future<void> selectEqPreset(DajovEqPresetId preset) async {
    if (preset == DajovEqPresetId.custom) return;
    await _applyAndPersistEq(
      DajovAudioEqConfig(
        enabled: true,
        preset: preset,
        bandsDb: preset.gainsDb,
      ),
    );
  }

  Future<void> setEqBandGain(int bandIndex, double gainDb) async {
    if (bandIndex < 0 || bandIndex >= 5) return;
    final List<double> updated = List<double>.from(state.eqConfig.effectiveBandsDb);
    updated[bandIndex] = gainDb.clamp(
      DajovAudioEqConfig.minGainDb,
      DajovAudioEqConfig.maxGainDb,
    );
    await _applyAndPersistEq(
      DajovAudioEqConfig(
        enabled: true,
        preset: DajovEqPresetId.custom,
        bandsDb: updated,
      ),
    );
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    final int clamped = seconds.clamp(0, 4);
    state = state.copyWith(crossfadeSeconds: clamped);
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_crossfadePrefKey, clamped);
    } catch (_) {}
  }

  void _applyOutputVolume(double normalized0to1) {
    final double clamped = normalized0to1.clamp(0.0, 1.0);
    if (_useWebYouTube) {
      WebYouTubeBridge.instance.setVolume(clamped);
    }
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine != null) {
      unawaited(engine.setVolume(clamped));
    }
  }

  void _cancelCrossfadeAndRestoreVolume() {
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;
    _pendingFadeInDuration = null;
    _applyOutputVolume(state.isMuted ? 0.0 : state.volume);
  }

  void _startVolumeFade({
    required double from,
    required double to,
    required Duration duration,
    VoidCallback? onComplete,
  }) {
    _crossfadeTimer?.cancel();
    if (duration <= Duration.zero) {
      _applyOutputVolume(to);
      onComplete?.call();
      return;
    }
    const int totalSteps = 16;
    final int stepMs =
        (duration.inMilliseconds / totalSteps).round().clamp(16, 120);
    int currentStep = 0;
    _applyOutputVolume(from);
    _crossfadeTimer = Timer.periodic(Duration(milliseconds: stepMs), (Timer t) {
      if (!ref.mounted) {
        t.cancel();
        return;
      }
      currentStep++;
      final double progress = (currentStep / totalSteps).clamp(0.0, 1.0);
      final double eased = 0.5 - 0.5 * math.cos(math.pi * progress);
      _applyOutputVolume(from + (to - from) * eased);
      if (currentStep >= totalSteps) {
        t.cancel();
        if (identical(_crossfadeTimer, t)) {
          _crossfadeTimer = null;
        }
        _applyOutputVolume(to);
        onComplete?.call();
      }
    });
  }

  void _maybeTriggerCrossfade(Duration position, Duration duration) {
    final int cfSec = state.crossfadeSeconds;
    if (cfSec <= 0) return;
    if (_crossfadeTriggeredGeneration == _loadGeneration) return;
    if (!state.isPlaying ||
        state.isBuffering ||
        _isLoadingTrack ||
        state.isSwitchingMode ||
        !state.hasActiveStream) {
      return;
    }
    if (state.repeatMode == PlaybackRepeatMode.one || state.queue.length < 2) {
      return;
    }
    if (state.repeatMode == PlaybackRepeatMode.off && !state.isShuffleEnabled) {
      final int idx = state.queue.indexWhere(
        (DajovTrack t) => t.id == state.currentTrack.id,
      );
      if (idx < 0 || idx >= state.queue.length - 1) return;
    }
    if (duration.inSeconds < cfSec + 8) return;

    final int remainingMs = duration.inMilliseconds - position.inMilliseconds;
    final int halfFadeMs = cfSec * 500;
    if (remainingMs <= 80 || remainingMs > halfFadeMs + 150) return;

    _crossfadeTriggeredGeneration = _loadGeneration;
    final int gen = _loadGeneration;
    final double startVol = state.isMuted ? 0.0 : state.volume;

    _startVolumeFade(
      from: startVol,
      to: 0.0,
      duration: Duration(milliseconds: halfFadeMs),
      onComplete: () {
        if (!ref.mounted || gen != _loadGeneration) return;
        unawaited(
          nextTrack(fadeInDuration: Duration(milliseconds: halfFadeMs)),
        );
      },
    );
  }

  void _consumePendingFadeIn() {
    final Duration? fadeIn = _pendingFadeInDuration;
    _pendingFadeInDuration = null;
    if (fadeIn == null || state.isMuted) {
      _applyOutputVolume(state.isMuted ? 0.0 : state.volume);
      return;
    }
    _startVolumeFade(
      from: 0.0,
      to: state.volume,
      duration: fadeIn,
    );
  }

  Future<void> loadLocalFavoritesForUser(String uid) async {
    if (uid.isEmpty) return;
    final CachedFavoritesData cached =
        await ref.read(offlineAccountCacheProvider).loadFavoritesForUser(uid);
    if (!ref.mounted) return;
    if (cached.favoriteIds.isEmpty) return;
    final Set<String> mergedIds = <String>{
      ...state.favoriteIds,
      ...cached.favoriteIds,
    };
    final Map<String, DajovTrack> mergedTracks = <String, DajovTrack>{
      ...cached.tracksById,
      ...state.favoriteTracksById,
    };
    replaceFavorites(mergedIds, favoriteTracksById: mergedTracks);
  }

  void replaceFavorites(
    Set<String> favorites, {
    Map<String, DajovTrack>? favoriteTracksById,
  }) {
    final Map<String, DajovTrack> nextMap = <String, DajovTrack>{};
    if (favorites.isNotEmpty) {
      for (final String id in favorites) {
        final DajovTrack? candidate =
            favoriteTracksById?[id] ??
            state.favoriteTracksById[id] ??
            _lookupKnownTrack(id);
        if (candidate != null) {
          nextMap[id] = candidate;
        }
      }
    }
    state = state.copyWith(
      favoriteIds: Set<String>.unmodifiable(favorites),
      favoriteTracksById: Map<String, DajovTrack>.unmodifiable(nextMap),
    );
  }

  void _bindEngine(
    DajovMediaEngine? engine,
    DajovAudioHandler? audioHandler, {
    required double initialVolume,
  }) {
    for (final StreamSubscription<dynamic> sub in _engineSubscriptions) {
      unawaited(sub.cancel());
    }
    _engineSubscriptions.clear();

    if (audioHandler != null) {
      audioHandler.onSkipToNext = nextTrack;
      audioHandler.onSkipToPrevious = previousTrack;
    }

    if (engine == null) return;

    unawaited(engine.setVolume(initialVolume));

    _engineSubscriptions.add(
      engine.playingStream.listen((bool playing) {
        if (!ref.mounted || _isLoadingTrack) return;
        if (state.isPlaying != playing) {
          state = state.copyWith(isPlaying: playing);
        }
      }),
    );

    _engineSubscriptions.add(
      engine.positionStream.listen((Duration position) {
        if (!ref.mounted || state.isSwitchingMode) return;
        final Duration prev = state.position;
        final Duration rawDelta = position - prev;
        final bool isSmoothAdvance = state.isPlaying &&
            rawDelta.inMilliseconds >= 150 &&
            rawDelta.inMilliseconds <= 2500;
        if (_recordStatsForCurrentTrack && state.isPlaying && position > prev) {
          if (rawDelta.inMilliseconds > 0 && rawDelta.inMilliseconds <= 5000) {
            ref.read(listeningStatsProvider.notifier).recordListeningProgress(
                  track: state.currentTrack,
                  delta: rawDelta,
                );
          }
        }
        final bool syncVideoFrame =
            !state.hasVideoFrame && engine.hasRenderedVideoFrame;
        final bool clearStaleBuffering = isSmoothAdvance && state.isBuffering;
        if ((position - state.position).abs().inMilliseconds >= 180 ||
            position == Duration.zero ||
            syncVideoFrame ||
            clearStaleBuffering) {
          state = state.copyWith(
            position: position,
            isBuffering: clearStaleBuffering ? false : null,
            hasVideoFrame: syncVideoFrame ? true : null,
          );
        }
        if (clearStaleBuffering ||
            (_bufferingStallSnapshotPos != null &&
                (position - _bufferingStallSnapshotPos!).abs().inMilliseconds >=
                    300)) {
          _bufferingStallTimer?.cancel();
          _bufferingStallTimer = null;
          _bufferingStallSnapshotPos = null;
        }
        _maybeTriggerCrossfade(position, state.effectiveDuration);
      }),
    );

    _engineSubscriptions.add(
      engine.durationStream.listen((Duration duration) {
        if (!ref.mounted || duration <= Duration.zero) return;
        if (state.duration != duration) {
          state = state.copyWith(duration: duration);
        }
      }),
    );

    _engineSubscriptions.add(
      engine.bufferStream.listen((Duration buffered) {
        if (!ref.mounted) return;
        if ((buffered - state.bufferedPosition).abs().inMilliseconds >= 500) {
          state = state.copyWith(bufferedPosition: buffered);
        }
      }),
    );

    _engineSubscriptions.add(
      engine.bufferingStream.listen((bool buffering) {
        if (!ref.mounted) return;
        if (state.isBuffering != buffering) {
          state = state.copyWith(isBuffering: buffering);
        }
        if (buffering &&
            state.isPlaying &&
            state.hasActiveStream &&
            !state.isPlayingOffline &&
            !_isLoadingTrack &&
            !state.isSwitchingMode) {
          _armBufferingStallWatchdog(_loadGeneration);
        } else if (!buffering) {
          _bufferingStallTimer?.cancel();
          _bufferingStallTimer = null;
          _bufferingStallSnapshotPos = null;
        }
      }),
    );

    _engineSubscriptions.add(
      engine.hasVideoFrameStream.listen((bool hasFrame) {
        if (!ref.mounted) return;
        if (state.hasVideoFrame != hasFrame) {
          state = state.copyWith(hasVideoFrame: hasFrame);
        }
        if (hasFrame && !state.isBuffering) {
          _videoSwitchWatchdogTimer?.cancel();
          _videoSwitchWatchdogTimer = null;
        }
      }),
    );

    _engineSubscriptions.add(
      engine.completedStream.listen((bool completed) {
        if (!ref.mounted || !completed || state.isSwitchingMode) return;
        unawaited(_handleTrackCompleted());
      }),
    );

    _engineSubscriptions.add(
      engine.errorStream.listen((String error) {
        if (!ref.mounted || error.trim().isEmpty) return;
        if (error.toLowerCase().contains('audio filter')) {
          unawaited(engine.clearAudioFilters());
          return;
        }
        if (DajovMediaEngine.isNonFatalEngineNotice(error)) {
          return;
        }
        if (_isLoadingTrack ||
            state.isSwitchingMode ||
            _isRecoveringFromEngineError) {
          return;
        }
        if (_recoveryAttemptsForGeneration < 2 && state.hasActiveStream) {
          unawaited(
            _recoverFromEngineError(
              engine: engine,
              rawError: error,
              generation: _loadGeneration,
            ),
          );
          return;
        }
        state = state.copyWith(
          isPlaying: false,
          isBuffering: false,
          isSwitchingMode: false,
          errorMessage: 'Error del motor multimedia: $error',
        );
      }),
    );
  }

  Future<void> _recoverFromEngineError({
    required DajovMediaEngine engine,
    required String rawError,
    required int generation,
  }) async {
    if (!ref.mounted ||
        generation != _loadGeneration ||
        _isRecoveringFromEngineError) {
      return;
    }

    _isRecoveringFromEngineError = true;
    final int attempt = ++_recoveryAttemptsForGeneration;
    final DajovTrack track = state.currentTrack;
    final Duration resumePosition =
        engine.position > Duration.zero ? engine.position : state.position;
    final bool shouldResumePlay = state.isPlaying;
    // Si falló el decodificador en modo Video o en el primer intento, asegurar
    // reproducción continua usando stream de Audio HQ fresco o cliente alterno.
    final PlaybackMode recoveryMode =
        attempt >= 2 ? PlaybackMode.audio : state.mode;

    state = state.copyWith(
      isBuffering: true,
      clearError: true,
    );

    try {
      final ResolvedMediaStreams refreshed = await _resolveTrackStreams(
        track,
        forceRefresh: true,
        preferAlternateClient: attempt >= 2,
      );
      if (!ref.mounted || generation != _loadGeneration) return;

      final PlaybackMode effectiveMode =
          (recoveryMode == PlaybackMode.video && !refreshed.hasVideoStream)
              ? PlaybackMode.audio
              : recoveryMode;

      await engine.loadStreams(
        streams: refreshed,
        mode: effectiveMode,
        startPosition: resumePosition,
        autoPlay: shouldResumePlay,
      );
      if (!ref.mounted || generation != _loadGeneration) return;

      _activeStreams = refreshed;
      state = state.copyWith(
        mode: effectiveMode,
        position: resumePosition,
        isPlaying: shouldResumePlay,
        isBuffering: engine.isBuffering,
        hasActiveStream: true,
        hasVideoFrame: engine.hasRenderedVideoFrame,
        videoQualityLabel: refreshed.videoQualityLabel,
        audioBitrateKbps: refreshed.audioBitrateKbps,
        clearError: true,
      );
      if (effectiveMode == PlaybackMode.video &&
          (!engine.hasRenderedVideoFrame || engine.isBuffering)) {
        _armVideoSwitchWatchdog(generation);
      }
    } catch (_) {
      if (!ref.mounted || generation != _loadGeneration) return;
      if (_recoveryAttemptsForGeneration < 2) {
        _isRecoveringFromEngineError = false;
        await _recoverFromEngineError(
          engine: engine,
          rawError: rawError,
          generation: generation,
        );
        return;
      }
      state = state.copyWith(
        isPlaying: false,
        isBuffering: false,
        isSwitchingMode: false,
        errorMessage: 'Error del motor multimedia: $rawError',
      );
    } finally {
      _isRecoveringFromEngineError = false;
    }
  }

  void _bindWebYouTubePoller() {
    _webPollTimer?.cancel();
    if (!_useWebYouTube) return;

    _webPollTimer = Timer.periodic(
      const Duration(milliseconds: 220),
      (_) {
        if (!ref.mounted || !state.hasActiveStream) return;
        final WebYouTubeSnapshot snap = WebYouTubeBridge.instance.getSnapshot();
        if (snap.videoId.isEmpty) return;

        if (snap.hasError) {
          final String msg = (snap.errorCode == 101 || snap.errorCode == 150)
              ? 'El propietario restringió la reproducción incrustada en Web para "${state.currentTrack.title}".'
              : 'Error al cargar video en Web (código ${snap.errorCode}).';
          if (state.errorMessage != msg) {
            state = state.copyWith(
              isPlaying: false,
              isBuffering: false,
              errorMessage: msg,
            );
          }
          return;
        }

        if (snap.isCompleted) {
          if (!_webHandledCompleted) {
            _webHandledCompleted = true;
            unawaited(_handleTrackCompleted());
          }
          return;
        }
        _webHandledCompleted = false;

        final Duration nextPos = Duration(milliseconds: snap.positionMs);
        final Duration nextDur = snap.durationMs > 0
            ? Duration(milliseconds: snap.durationMs)
            : state.duration;
        final bool nextPlaying = snap.isPlaying;
        final int elapsedLoadMs = _webLoadStartedAt != null
            ? DateTime.now().difference(_webLoadStartedAt!).inMilliseconds
            : 0;
        final bool withinStartupGrace =
            _webLoadStartedAt != null && elapsedLoadMs < 4500;
        final bool stalledAtZero = _webLoadStartedAt != null &&
            elapsedLoadMs >= 8000 &&
            snap.positionMs == 0 &&
            !nextPlaying;
        final bool nextBuffering = !stalledAtZero &&
            (snap.isBuffering || (snap.state == -1 && withinStartupGrace));

        if (nextPlaying || snap.state == 2 || snap.state == 5 || stalledAtZero) {
          _webLoadStartedAt = null;
        }

        if (_recordStatsForCurrentTrack && nextPlaying && nextPos > state.position) {
          final Duration delta = nextPos - state.position;
          if (delta.inMilliseconds > 0 && delta.inMilliseconds <= 5000) {
            ref.read(listeningStatsProvider.notifier).recordListeningProgress(
                  track: state.currentTrack,
                  delta: delta,
                );
          }
        }

        final bool changed = state.isPlaying != nextPlaying ||
            state.isBuffering != nextBuffering ||
            state.duration != nextDur ||
            (nextPos - state.position).abs().inMilliseconds >= 180;

        if (changed) {
          state = state.copyWith(
            isPlaying: nextPlaying,
            isBuffering: nextBuffering,
            position: nextPos,
            duration: nextDur,
            bufferedPosition: nextDur,
            clearError: true,
          );
        }
        _maybeTriggerCrossfade(nextPos, nextDur);
      },
    );
  }

  void _armBufferingStallWatchdog(int generation) {
    if (_bufferingStallTimer != null) return;
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    _bufferingStallSnapshotPos =
        engine != null ? engine.position : state.position;
    _bufferingStallTimer = Timer(
      const Duration(milliseconds: 5500),
      () => unawaited(_checkMidTrackBufferingStall(generation)),
    );
  }

  Future<void> _checkMidTrackBufferingStall(int generation) async {
    _bufferingStallTimer = null;
    final Duration? snapPos = _bufferingStallSnapshotPos;
    _bufferingStallSnapshotPos = null;
    if (!ref.mounted || generation != _loadGeneration) return;
    if (!state.isPlaying ||
        state.isPlayingOffline ||
        _isLoadingTrack ||
        state.isSwitchingMode ||
        _isRecoveringFromEngineError) {
      return;
    }

    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine == null) return;
    final bool stillBuffering = engine.isBuffering || state.isBuffering;
    final bool positionMoved = snapPos != null &&
        (engine.position - snapPos).abs().inMilliseconds >= 300;
    if (!stillBuffering || positionMoved) return;

    if (_recoveryAttemptsForGeneration >= 2) return;
    await _recoverFromEngineError(
      engine: engine,
      rawError: 'Tiempo de espera agotado al sincronizar el stream.',
      generation: generation,
    );
  }

  void _armVideoSwitchWatchdog(int generation) {
    _videoSwitchWatchdogTimer?.cancel();
    if (_useWebYouTube || state.isPlayingOffline) return;
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    final Duration snapPos = engine != null ? engine.position : state.position;
    _videoSwitchWatchdogTimer = Timer(
      const Duration(milliseconds: 3500),
      () => unawaited(_checkVideoSwitchStall(generation, snapPos)),
    );
  }

  Future<void> _checkVideoSwitchStall(
    int generation,
    Duration snapshotPosition,
  ) async {
    _videoSwitchWatchdogTimer = null;
    if (!ref.mounted || generation != _loadGeneration) return;
    if (state.mode != PlaybackMode.video ||
        state.isPlayingOffline ||
        _isLoadingTrack ||
        state.isSwitchingMode ||
        _isRecoveringFromEngineError) {
      return;
    }

    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine == null) return;

    final bool hasFrame = engine.hasRenderedVideoFrame;
    final bool isStuckBuffering = engine.isBuffering &&
        (engine.position - snapshotPosition).abs().inMilliseconds < 300;

    if (hasFrame && !isStuckBuffering) {
      if (!state.hasVideoFrame) {
        state = state.copyWith(hasVideoFrame: true);
      }
      return;
    }

    final Duration resumePosition =
        engine.position > Duration.zero ? engine.position : state.position;
    final bool shouldResumePlay = state.isPlaying;
    final DajovTrack track = state.currentTrack;

    // Primer intento: recargar el flujo de Video HD fresco con cliente alterno verificado.
    if (_videoRecoveryAttemptsForGeneration < 1) {
      _videoRecoveryAttemptsForGeneration++;
      state = state.copyWith(
        isSwitchingMode: true,
        hasVideoFrame: false,
        clearError: true,
      );
      try {
        final ResolvedMediaStreams refreshed = await _resolveTrackStreams(
          track,
          forceRefresh: true,
          preferAlternateClient: true,
          requireVideo: true,
        );
        if (!ref.mounted || generation != _loadGeneration) return;
        if (refreshed.hasVideoStream) {
          await engine.switchModeSeamlessly(
            streams: refreshed,
            targetMode: PlaybackMode.video,
            fallbackPosition: resumePosition,
            fallbackPlaying: shouldResumePlay,
            forceReload: true,
          );
          if (!ref.mounted || generation != _loadGeneration) return;
          if (engine.hasLoadedVideoFor(refreshed.videoId)) {
            _activeStreams = refreshed;
            state = state.copyWith(
              mode: PlaybackMode.video,
              position: resumePosition,
              isSwitchingMode: false,
              isBuffering: engine.isBuffering,
              hasActiveStream: true,
              hasVideoFrame: engine.hasRenderedVideoFrame,
              videoQualityLabel:
                  engine.loadedVideoQualityLabel ?? refreshed.videoQualityLabel,
              audioBitrateKbps: refreshed.audioBitrateKbps,
              clearError: true,
            );
            if (!engine.hasRenderedVideoFrame || engine.isBuffering) {
              _armVideoSwitchWatchdog(generation);
            }
            return;
          }
        }
      } catch (_) {
        if (!ref.mounted || generation != _loadGeneration) return;
      }
    }

    // Si tras recargar sigue sin pintar el video, volver limpiamente a Audio HQ
    // en el mismo segundo para que la música jamás se quede congelada.
    try {
      final ResolvedMediaStreams refreshed = await _resolveTrackStreams(
        track,
        forceRefresh: true,
        preferAlternateClient: true,
      );
      if (!ref.mounted || generation != _loadGeneration) return;
      final ResolvedMediaStreams audioOnly = ResolvedMediaStreams(
        videoId: refreshed.videoId,
        audioUrl: refreshed.audioUrl,
        videoUrl: null,
        isVideoMuxed: false,
        audioBitrateKbps: refreshed.audioBitrateKbps,
        videoQualityLabel: refreshed.videoQualityLabel,
        httpHeaders: refreshed.httpHeaders,
        expiresAt: refreshed.expiresAt,
      );
      _activeStreams = refreshed;
      await engine.loadStreams(
        streams: audioOnly,
        mode: PlaybackMode.audio,
        startPosition: resumePosition,
        autoPlay: shouldResumePlay,
      );
      if (!ref.mounted || generation != _loadGeneration) return;
      state = state.copyWith(
        mode: PlaybackMode.audio,
        position: resumePosition,
        isSwitchingMode: false,
        isBuffering: false,
        hasActiveStream: true,
        hasVideoFrame: false,
        audioBitrateKbps: refreshed.audioBitrateKbps,
        clearError: true,
      );
    } catch (_) {
      if (!ref.mounted || generation != _loadGeneration) return;
      state = state.copyWith(
        isSwitchingMode: false,
        isBuffering: false,
      );
    }
  }

  void _armPlaybackWatchdog(
    int generation, {
    required bool allowStreamRecovery,
  }) {
    _playbackWatchdogTimer?.cancel();
    _playbackWatchdogTimer = Timer(
      const Duration(seconds: 6),
      () => unawaited(
        _checkPlaybackStall(
          generation,
          allowStreamRecovery: allowStreamRecovery,
        ),
      ),
    );
  }

  Future<void> _checkPlaybackStall(
    int generation, {
    required bool allowStreamRecovery,
  }) async {
    if (!ref.mounted || generation != _loadGeneration) return;
    if (!state.isPlaying || state.errorMessage != null) return;
    if (state.position.inMilliseconds >= 600 && !state.isBuffering) return;

    if (_useWebYouTube) {
      if (state.position.inMilliseconds == 0) {
        WebYouTubeBridge.instance.nudgePlayback();
      }
      return;
    }

    if (!allowStreamRecovery) return;
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine == null) return;
    if (engine.position.inMilliseconds >= 600 && !engine.isBuffering) return;

    // Si tras 6 segundos el stream sigue congelado en 0:00 (p. ej. socket colgado
    // o pista de video incompatible), refrescar URL o bajar limpiamente a Audio HQ.
    final DajovTrack stalledTrack = state.currentTrack;
    final bool wasVideoMode = state.mode == PlaybackMode.video;
    try {
      final ResolvedMediaStreams refreshed = await _resolveTrackStreams(
        stalledTrack,
        forceRefresh: true,
      );
      if (!ref.mounted || generation != _loadGeneration || !state.isPlaying) {
        return;
      }
      final PlaybackMode recoveryMode =
          wasVideoMode ? PlaybackMode.audio : state.mode;
      final ResolvedMediaStreams safeStreams = wasVideoMode
          ? ResolvedMediaStreams(
              videoId: refreshed.videoId,
              audioUrl: refreshed.audioUrl,
              videoUrl: null,
              isVideoMuxed: false,
              audioBitrateKbps: refreshed.audioBitrateKbps,
              videoQualityLabel: refreshed.videoQualityLabel,
              httpHeaders: refreshed.httpHeaders,
              expiresAt: refreshed.expiresAt,
            )
          : refreshed;
      _activeStreams = refreshed;
      await engine.loadStreams(
        streams: safeStreams,
        mode: recoveryMode,
        startPosition: state.position,
        autoPlay: true,
      );
      if (!ref.mounted || generation != _loadGeneration) return;
      state = state.copyWith(
        mode: recoveryMode,
        isBuffering: false,
        hasActiveStream: true,
        audioBitrateKbps: refreshed.audioBitrateKbps,
        clearError: true,
      );
    } catch (_) {
      // Dejar que el reintento manual o errorStream informe si tampoco respondió.
    }
  }

  Future<void> selectTrack(
    DajovTrack track, {
    List<DajovTrack>? queue,
    PlaybackMode? preferredMode,
    Duration? fadeInDuration,
    bool recordStats = true,
  }) async {
    final int generation = ++_loadGeneration;
    _recoveryAttemptsForGeneration = 0;
    _videoRecoveryAttemptsForGeneration = 0;
    _isRecoveringFromEngineError = false;
    _recordStatsForCurrentTrack = recordStats;
    _playbackWatchdogTimer?.cancel();
    _videoSwitchWatchdogTimer?.cancel();
    _videoSwitchWatchdogTimer = null;
    _backgroundVideoWarmupTimer?.cancel();
    _backgroundVideoWarmupTimer = null;
    _bufferingStallTimer?.cancel();
    _bufferingStallTimer = null;
    _bufferingStallSnapshotPos = null;
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;
    _pendingFadeInDuration = fadeInDuration;
    if (fadeInDuration != null) {
      _applyOutputVolume(0.0);
    } else {
      _applyOutputVolume(state.isMuted ? 0.0 : state.volume);
    }
    _isLoadingTrack = !kIsWeb;
    final List<DajovTrack> nextQueue = _resolveNextQueue(track, queue);
    final PlaybackMode targetMode = preferredMode ?? PlaybackMode.audio;

    _activeStreams = null;

    state = state.copyWith(
      currentTrack: track,
      queue: nextQueue,
      mode: targetMode,
      position: Duration.zero,
      duration: track.duration,
      bufferedPosition: Duration.zero,
      isPlaying: true,
      isBuffering: ref.read(mediaEngineProvider) != null,
      isSwitchingMode: false,
      hasActiveStream: false,
      hasVideoFrame: false,
      isPlayingOffline: false,
      clearError: true,
      clearStreamMetadata: true,
    );

    unawaited(
      ref.read(ambientPaletteProvider.notifier).updateFromArtworkUrl(
            track.artworkUrl,
            fallbackDominant: Color(track.dominantColorValue),
            fallbackVibrant: Color(track.accentColorValue),
          ),
    );

    ref.read(audioHandlerProvider)?.updateNowPlaying(track);
    if (recordStats) {
      ref.read(albumsProvider.notifier).recordPlayedTrack(track);
      unawaited(
        SharedPreferences.getInstance()
            .then(
              (SharedPreferences p) => p.setString(
                _lastTrackPrefKey,
                jsonEncode(track.toJson()),
              ),
            )
            .catchError((Object _) => false),
      );
    }
    _broadcastToListenRoomIfHost();

    // 1) Si existe descarga local offline en Android/Windows:
    //    - Si el dispositivo NO tiene internet, reproduce el audio local en modo
    //      solo Audio y deshabilita la opción de Video.
    //    - Si SÍ tiene internet y está en modo Audio, arranca al instante con el
    //      archivo local y permite cambiar a Video HD online si lo desea.
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    final String? localOfflinePath = (!kIsWeb && engine != null)
        ? await ref
            .read(offlineDownloadsProvider.notifier)
            .resolveValidLocalAudioPath(track.id)
        : null;
    if (!ref.mounted || generation != _loadGeneration) return;

    if (localOfflinePath != null && engine != null) {
      final bool isOnline = await hasLiveInternetConnection();
      if (!ref.mounted || generation != _loadGeneration) return;
      try {
        await engine.loadLocalAudioFile(
          filePath: localOfflinePath,
          mediaId: track.videoId ?? track.id,
          startPosition: Duration.zero,
          autoPlay: true,
        );
        if (!ref.mounted || generation != _loadGeneration) return;
        _isLoadingTrack = false;
        ref.read(audioHandlerProvider)?.updateNowPlaying(
              track,
              resolvedDuration: engine.duration,
            );
        state = state.copyWith(
          mode: PlaybackMode.audio,
          isPlaying: engine.isPlaying,
          isBuffering: false,
          hasActiveStream: true,
          isPlayingOffline: true,
          audioBitrateKbps: 128,
          clearError: true,
        );
        _consumePendingFadeIn();
        if (isOnline) {
          _prefetchNextInQueue();
        }
        return;
      } catch (_) {
        // Si el archivo local fallara, continuar hacia streaming normal.
      }
    }

    DajovTrack playableTrack = track;
    if (!playableTrack.isStreamable &&
        (_useWebYouTube || engine != null)) {
      state = state.copyWith(isBuffering: true);
      try {
        playableTrack = await ref
            .read(mediaSourceRepositoryProvider)
            .resolvePlayableTrack(track);
        if (!ref.mounted || generation != _loadGeneration) return;
        final List<DajovTrack> updatedQueue = nextQueue
            .map((DajovTrack t) => t.id == track.id ? playableTrack : t)
            .toList(growable: false);
        state = state.copyWith(
          currentTrack: playableTrack,
          queue: List<DajovTrack>.unmodifiable(updatedQueue),
        );
      } catch (_) {
        if (!ref.mounted || generation != _loadGeneration) return;
        if (localOfflinePath != null && engine != null) {
          await engine.loadLocalAudioFile(
            filePath: localOfflinePath,
            mediaId: track.videoId ?? track.id,
            startPosition: Duration.zero,
            autoPlay: true,
          );
          if (!ref.mounted || generation != _loadGeneration) return;
          ref.read(audioHandlerProvider)?.updateNowPlaying(
                track,
                resolvedDuration: engine.duration,
              );
          state = state.copyWith(
            mode: PlaybackMode.audio,
            isBuffering: false,
            hasActiveStream: true,
            isPlayingOffline: true,
            audioBitrateKbps: 128,
            clearError: true,
          );
          return;
        }
        _isLoadingTrack = false;
        state = state.copyWith(
          isPlaying: false,
          isBuffering: false,
          hasActiveStream: false,
          errorMessage:
              'No se encontró el audio/video de "${track.title}" para reproducir.',
        );
        return;
      }
    }

    if (_useWebYouTube &&
        playableTrack.videoId != null &&
        playableTrack.videoId!.isNotEmpty) {
      _isLoadingTrack = false;
      _webHandledCompleted = false;
      _webLoadStartedAt = DateTime.now();
      WebYouTubeBridge.instance.setHighVolumeMode(state.highVolumeMode);
      WebYouTubeBridge.instance.setEqBands(
        enabled: state.eqConfig.enabled,
        bandsDb: state.eqConfig.effectiveBandsDb,
      );
      WebYouTubeBridge.instance.setVolume(
        _pendingFadeInDuration != null
            ? 0.0
            : (state.isMuted ? 0.0 : state.volume),
      );
      WebYouTubeBridge.instance.loadVideo(
        videoId: playableTrack.videoId!,
        startSeconds: 0,
        autoPlay: true,
      );
      unawaited(_attachWebAudioCorsStream(playableTrack, generation));
      state = state.copyWith(
        hasActiveStream: true,
        hasVideoFrame: true,
        isBuffering: true,
        isPlaying: true,
        videoQualityLabel: '1080p HD',
        audioBitrateKbps: 256,
        clearError: true,
      );
      _consumePendingFadeIn();
      _armPlaybackWatchdog(generation, allowStreamRecovery: false);
      return;
    }

    if (engine == null) {
      _isLoadingTrack = false;
      return;
    }

    try {
      ResolvedMediaStreams streams = await _resolveTrackStreams(playableTrack);
      if (!ref.mounted || generation != _loadGeneration) return;

      PlaybackMode effectiveMode =
          targetMode == PlaybackMode.video && !streams.hasVideoStream
              ? PlaybackMode.audio
              : targetMode;

      try {
        await engine.loadStreams(
          streams: streams,
          mode: effectiveMode,
          startPosition: Duration.zero,
          autoPlay: true,
        );
      } catch (_) {
        if (!ref.mounted || generation != _loadGeneration) return;
        streams = await _resolveTrackStreams(
          playableTrack,
          forceRefresh: true,
        );
        if (!ref.mounted || generation != _loadGeneration) return;
        effectiveMode =
            targetMode == PlaybackMode.video && !streams.hasVideoStream
                ? PlaybackMode.audio
                : targetMode;
        await engine.loadStreams(
          streams: streams,
          mode: effectiveMode,
          startPosition: Duration.zero,
          autoPlay: true,
        );
      }

      if (!ref.mounted || generation != _loadGeneration) return;
      _isLoadingTrack = false;
      _activeStreams = streams;

      final PlaybackMode resolvedMode =
          (effectiveMode == PlaybackMode.video &&
                  !engine.hasLoadedVideoFor(streams.videoId))
              ? PlaybackMode.audio
              : effectiveMode;

      ref.read(audioHandlerProvider)?.updateNowPlaying(
            playableTrack,
            resolvedDuration: engine.duration,
          );

      state = state.copyWith(
        mode: resolvedMode,
        isPlaying: engine.isPlaying,
        isBuffering: engine.isBuffering,
        hasActiveStream: true,
        hasVideoFrame: engine.hasRenderedVideoFrame,
        videoQualityLabel:
            engine.loadedVideoQualityLabel ?? streams.videoQualityLabel,
        audioBitrateKbps: streams.audioBitrateKbps,
        clearError: true,
      );
      _consumePendingFadeIn();
      _armPlaybackWatchdog(generation, allowStreamRecovery: true);
      if (resolvedMode == PlaybackMode.video &&
          (!engine.hasRenderedVideoFrame || engine.isBuffering)) {
        _armVideoSwitchWatchdog(generation);
      } else if (playableTrack.hasOfficialVideo &&
          !engine.hasLoadedVideoFor(streams.videoId)) {
        _scheduleBackgroundVideoWarmup(playableTrack, generation);
      }
      _prefetchNextInQueue();
    } catch (error) {
      if (!ref.mounted || generation != _loadGeneration) return;
      _isLoadingTrack = false;
      // Si el usuario estaba sin internet en modo Video pero tiene la canción
      // descargada localmente, reproducir el audio offline automáticamente.
      if (localOfflinePath != null) {
        try {
          await engine.loadLocalAudioFile(
            filePath: localOfflinePath,
            mediaId: playableTrack.videoId ?? playableTrack.id,
            startPosition: Duration.zero,
            autoPlay: true,
          );
          if (!ref.mounted || generation != _loadGeneration) return;
          ref.read(audioHandlerProvider)?.updateNowPlaying(
                playableTrack,
                resolvedDuration: engine.duration,
              );
          state = state.copyWith(
            mode: PlaybackMode.audio,
            isBuffering: false,
            hasActiveStream: true,
            isPlayingOffline: true,
            audioBitrateKbps: 128,
            clearError: true,
          );
          return;
        } catch (_) {
          // Mostrar error estándar si también fallara el archivo local.
        }
      }
      state = state.copyWith(
        isPlaying: false,
        isBuffering: false,
        hasActiveStream: false,
        errorMessage: 'No se pudo cargar el stream de "${track.title}".',
      );
      _cancelCrossfadeAndRestoreVolume();
    }
  }

  /// Si por un microcorte inicial una canción arrancó solo con Audio, pre-resuelve
  /// silenciosamente en segundo plano un manifiesto fresco con Video HD verificado
  /// (cliente alterno) para que al pasar a Video esté listo de inmediato.
  void _scheduleBackgroundVideoWarmup(DajovTrack track, int generation) {
    _backgroundVideoWarmupTimer?.cancel();
    if (kIsWeb || _useWebYouTube || !track.hasOfficialVideo) return;
    _backgroundVideoWarmupTimer = Timer(
      const Duration(milliseconds: 1800),
      () => unawaited(_runBackgroundVideoWarmup(track, generation)),
    );
  }

  Future<void> _runBackgroundVideoWarmup(
    DajovTrack track,
    int generation,
  ) async {
    _backgroundVideoWarmupTimer = null;
    if (!ref.mounted ||
        generation != _loadGeneration ||
        state.isPlayingOffline ||
        state.isSwitchingMode ||
        _isLoadingTrack) {
      return;
    }
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine == null || engine.hasLoadedVideoFor(track.videoId)) return;

    try {
      final ResolvedMediaStreams fresh = await _resolveTrackStreams(
        track,
        forceRefresh: true,
        preferAlternateClient: true,
        requireVideo: true,
      );
      if (!ref.mounted || generation != _loadGeneration) return;
      if (fresh.hasVideoStream) {
        _activeStreams = fresh;
      }
    } catch (_) {}
  }

  /// Resuelve en segundo plano un stream de audio con cabeceras CORS
  /// (Invidious / Piped) para enrutarlo a través de la cadena Web Audio API
  /// (`GainNode` + `DynamicsCompressorNode`) en navegadores web.
  Future<void> _attachWebAudioCorsStream(
    DajovTrack track,
    int generation,
  ) async {
    final String? videoId = track.videoId;
    if (!_useWebYouTube || videoId == null || videoId.isEmpty) return;
    try {
      final ResolvedMediaStreams streams = await _resolveTrackStreams(track);
      if (!ref.mounted || generation != _loadGeneration) return;
      if (streams.audioUrl.isEmpty) return;
      WebYouTubeBridge.instance.attachWebAudioStream(
        audioUrl: streams.audioUrl,
        videoId: videoId,
      );
    } catch (_) {
      // Si el proxy CORS no responde, el IFrame de YouTube sigue sonando al 100%.
    }
  }

  Future<void> togglePlayPause() async {
    if (_useWebYouTube) {
      if (!state.hasActiveStream) {
        await selectTrack(state.currentTrack);
        return;
      }
      if (state.isPlaying) {
        WebYouTubeBridge.instance.pause();
        state = state.copyWith(isPlaying: false, isBuffering: false);
      } else {
        _webLoadStartedAt = DateTime.now();
        WebYouTubeBridge.instance.play();
        state = state.copyWith(isPlaying: true);
      }
      _broadcastToListenRoomIfHost();
      return;
    }

    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine == null) {
      state = state.copyWith(isPlaying: !state.isPlaying);
      _broadcastToListenRoomIfHost();
      return;
    }

    if (!state.hasActiveStream) {
      await selectTrack(state.currentTrack);
      return;
    }

    final bool targetPlaying = !state.isPlaying;
    if (targetPlaying) {
      await engine.play();
    } else {
      await engine.pause();
    }
    _broadcastToListenRoomIfHost(overridePlaying: targetPlaying);
  }

  /// Establece explícitamente reproducción o pausa sin invertir el estado
  /// (usado al recibir sincronización remota de una sala colaborativa).
  Future<void> setPlayingState(bool shouldPlay) async {
    if (_useWebYouTube) {
      if (!state.hasActiveStream) {
        if (!shouldPlay) return;
        await selectTrack(state.currentTrack);
        return;
      }
      if (shouldPlay) {
        _webLoadStartedAt = DateTime.now();
        WebYouTubeBridge.instance.play();
        state = state.copyWith(isPlaying: true);
      } else {
        WebYouTubeBridge.instance.pause();
        state = state.copyWith(isPlaying: false, isBuffering: false);
      }
      return;
    }

    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine == null) {
      state = state.copyWith(isPlaying: shouldPlay);
      return;
    }

    if (!state.hasActiveStream) {
      if (!shouldPlay) return;
      await selectTrack(state.currentTrack);
      return;
    }

    if (shouldPlay) {
      await engine.play();
    } else {
      await engine.pause();
    }
  }

  /// Switch instantáneo Audio HD <-> Video HD manteniendo el mismo segundo exacto.
  Future<void> togglePlaybackMode() {
    final PlaybackMode targetMode = state.mode == PlaybackMode.audio
        ? PlaybackMode.video
        : PlaybackMode.audio;
    return setPlaybackMode(targetMode);
  }

  /// Cambia explícitamente entre Audio HD y Video HD (usado tanto por el switch
  /// superior como por el gesto horizontal deslizable en móvil).
  Future<void> setPlaybackMode(PlaybackMode targetMode) async {
    if (state.isSwitchingMode) return;
    if (state.mode == targetMode) return;
    if (targetMode == PlaybackMode.video && !state.canUseVideo) {
      return;
    }

    if (targetMode == PlaybackMode.video && !kIsWeb) {
      final bool isOnline = await hasLiveInternetConnection();
      if (!ref.mounted) return;
      if (!isOnline) {
        state = state.copyWith(
          mode: PlaybackMode.audio,
          isPlayingOffline: true,
        );
        return;
      }
    }

    // En Web el IFrame persistente mantiene el stream activo: cambio instantáneo en 0 ms.
    if (_useWebYouTube) {
      if (!state.hasActiveStream) {
        await selectTrack(state.currentTrack, preferredMode: targetMode);
        return;
      }
      state = state.copyWith(
        mode: targetMode,
        isSwitchingMode: false,
        videoQualityLabel: '1080p HD',
        clearError: true,
      );
      _broadcastToListenRoomIfHost();
      return;
    }

    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine == null) {
      state = state.copyWith(mode: targetMode);
      _broadcastToListenRoomIfHost();
      return;
    }

    // Si el motor nativo ya tiene Video HD + Audio HQ precargados en segundo plano,
    // el cambio entre Audio y Video es instantáneo (0 ms), sin recargar ni trabarse.
    if (state.hasActiveStream &&
        engine.hasLoadedVideoFor(state.currentTrack.videoId)) {
      if (targetMode == PlaybackMode.video) {
        await engine.ensureVideoTrackActive();
      } else {
        _videoSwitchWatchdogTimer?.cancel();
        _videoSwitchWatchdogTimer = null;
      }
      if (!ref.mounted) return;
      final bool hasFrame = engine.hasRenderedVideoFrame;
      state = state.copyWith(
        mode: targetMode,
        isSwitchingMode: false,
        isBuffering: hasFrame ? false : engine.isBuffering,
        hasVideoFrame: hasFrame,
        videoQualityLabel: engine.loadedVideoQualityLabel ??
            _activeStreams?.videoQualityLabel ??
            state.videoQualityLabel,
        audioBitrateKbps:
            _activeStreams?.audioBitrateKbps ?? state.audioBitrateKbps,
        clearError: true,
      );
      if (targetMode == PlaybackMode.video &&
          (!hasFrame || engine.isBuffering)) {
        _armVideoSwitchWatchdog(_loadGeneration);
      }
      _broadcastToListenRoomIfHost();
      return;
    }

    final int generation = _loadGeneration;
    final Duration savedPosition =
        engine.position > Duration.zero ? engine.position : state.position;
    final bool wasPlaying = state.hasActiveStream ? state.isPlaying : true;

    state = state.copyWith(
      mode: targetMode,
      isSwitchingMode: true,
      clearError: true,
    );

    try {
      // Si el video no había quedado cargado previamente, pedir un flujo fresco
      // con `requireVideo: true` en vez de reutilizar una URL que ya había fallado.
      final bool hadUsablePrewarmedVideo = targetMode == PlaybackMode.video &&
          _activeStreams != null &&
          !_activeStreams!.isExpired &&
          _activeStreams!.hasVideoStream &&
          !state.hasActiveStream;
      ResolvedMediaStreams streams = hadUsablePrewarmedVideo
          ? _activeStreams!
          : await _resolveTrackStreams(
              state.currentTrack,
              forceRefresh: targetMode == PlaybackMode.video,
              requireVideo: targetMode == PlaybackMode.video,
            );

      if (!ref.mounted || generation != _loadGeneration) return;

      if (targetMode == PlaybackMode.video && !streams.hasVideoStream) {
        streams = await _resolveTrackStreams(
          state.currentTrack,
          forceRefresh: true,
          preferAlternateClient: true,
          requireVideo: true,
        );
        if (!ref.mounted || generation != _loadGeneration) return;
      }

      if (targetMode == PlaybackMode.video && !streams.hasVideoStream) {
        state = state.copyWith(
          mode: PlaybackMode.audio,
          isSwitchingMode: false,
          errorMessage: 'Esta pista no dispone de flujo de video HD.',
        );
        return;
      }

      await engine.switchModeSeamlessly(
        streams: streams,
        targetMode: targetMode,
        fallbackPosition: savedPosition,
        fallbackPlaying: wasPlaying,
        forceReload: targetMode == PlaybackMode.video,
      );

      if (!ref.mounted || generation != _loadGeneration) return;

      // Si el motor cayó internamente a solo-audio con el cliente primario,
      // reintentar de inmediato con cliente alterno verificado antes de salir.
      if (targetMode == PlaybackMode.video &&
          !engine.hasLoadedVideoFor(streams.videoId)) {
        final Duration retryPos =
            engine.position > Duration.zero ? engine.position : savedPosition;
        streams = await _resolveTrackStreams(
          state.currentTrack,
          forceRefresh: true,
          preferAlternateClient: true,
          requireVideo: true,
        );
        if (!ref.mounted || generation != _loadGeneration) return;
        if (streams.hasVideoStream) {
          await engine.switchModeSeamlessly(
            streams: streams,
            targetMode: PlaybackMode.video,
            fallbackPosition: retryPos,
            fallbackPlaying: wasPlaying,
            forceReload: true,
          );
        }
      }

      if (!ref.mounted || generation != _loadGeneration) return;
      _activeStreams = streams;

      ref.read(audioHandlerProvider)?.updateNowPlaying(
            state.currentTrack,
            resolvedDuration: engine.duration,
          );

      final bool videoReadyInEngine =
          engine.hasLoadedVideoFor(streams.videoId);
      if (targetMode == PlaybackMode.video && !videoReadyInEngine) {
        // Jamás dejar la pantalla en modo Video girando infinito si la pista solo tiene audio.
        state = state.copyWith(
          mode: PlaybackMode.audio,
          position: engine.position > Duration.zero
              ? engine.position
              : savedPosition,
          isSwitchingMode: false,
          isBuffering: false,
          hasActiveStream: true,
          hasVideoFrame: false,
          audioBitrateKbps: streams.audioBitrateKbps,
          errorMessage:
              'El videoclip de esta pista no está disponible; continuando en Audio HQ.',
        );
        _broadcastToListenRoomIfHost();
        return;
      }

      state = state.copyWith(
        mode: targetMode,
        position:
            engine.position > Duration.zero ? engine.position : savedPosition,
        isSwitchingMode: false,
        hasActiveStream: true,
        hasVideoFrame: engine.hasRenderedVideoFrame,
        videoQualityLabel:
            engine.loadedVideoQualityLabel ?? streams.videoQualityLabel,
        audioBitrateKbps: streams.audioBitrateKbps,
        clearError: true,
      );
      if (targetMode == PlaybackMode.video &&
          (!engine.hasRenderedVideoFrame || engine.isBuffering)) {
        _armVideoSwitchWatchdog(generation);
      }
      _broadcastToListenRoomIfHost();
    } catch (_) {
      if (!ref.mounted || generation != _loadGeneration) return;
      state = state.copyWith(
        mode: targetMode == PlaybackMode.video
            ? PlaybackMode.audio
            : PlaybackMode.video,
        isSwitchingMode: false,
        errorMessage: 'No se pudo cambiar entre Audio y Video en este momento.',
      );
    }
  }

  Future<void> retryCurrentTrack() async {
    await selectTrack(state.currentTrack, preferredMode: state.mode);
  }

  /// Precarga silenciosamente en caché el `videoId` y las URLs de stream de una
  /// pista para que al tocarla o pasar a la siguiente arranque casi al instante.
  Future<void> prefetchTrack(DajovTrack track) async {
    if (kIsWeb || _useWebYouTube) return;
    if (_prefetchedTrackIds.contains(track.id)) return;
    if (ref.read(offlineDownloadsProvider).isTrackDownloaded(track.id)) return;

    _prefetchedTrackIds.add(track.id);
    if (_prefetchedTrackIds.length > 40) {
      _prefetchedTrackIds.remove(_prefetchedTrackIds.first);
    }

    try {
      final MediaSourceRepository repo = ref.read(mediaSourceRepositoryProvider);
      DajovTrack target = track;
      if (!target.isStreamable) {
        target = await repo.resolvePlayableTrack(track);
      }
      final String? videoId = target.videoId;
      if (videoId == null || videoId.isEmpty) return;

      final SearchSourceMode sourceMode = ref.read(
        searchControllerProvider.select((SearchState s) => s.sourceMode),
      );
      await repo.resolveStreams(
        videoId,
        preferredSource: sourceMode,
      );
    } catch (_) {
      _prefetchedTrackIds.remove(track.id);
    }
  }

  void _prefetchNextInQueue() {
    if (kIsWeb || state.queue.length < 2) return;
    final int currentIndex = state.queue.indexWhere(
      (DajovTrack t) => t.id == state.currentTrack.id,
    );
    if (currentIndex < 0) return;
    unawaited(_prefetchUpcomingAdaptive(currentIndex));
  }

  Future<void> _prefetchUpcomingAdaptive(int currentIndex) async {
    final bool isMetered =
        await AndroidBackgroundBridge.instance.isMeteredNetwork();
    if (!ref.mounted || state.queue.length < 2) return;
    // En Wi-Fi / red no medida pre-resuelve las próximas 2 pistas; en datos
    // móviles conserva ancho de banda pre-resolviendo solo la siguiente.
    final int lookahead = isMetered ? 1 : (state.queue.length > 2 ? 2 : 1);
    for (int offset = 1; offset <= lookahead; offset++) {
      final int idx = (currentIndex + offset) % state.queue.length;
      final DajovTrack candidate = state.queue[idx];
      if (candidate.id != state.currentTrack.id) {
        unawaited(prefetchTrack(candidate));
      }
    }
  }

  void seekTo(Duration position) {
    _cancelCrossfadeAndRestoreVolume();
    final int maxMs = state.effectiveDuration.inMilliseconds;
    final int clampedMs =
        maxMs > 0 ? position.inMilliseconds.clamp(0, maxMs) : 0;
    final Duration target = Duration(milliseconds: clampedMs);
    state = state.copyWith(position: target);

    if (_useWebYouTube && state.hasActiveStream) {
      WebYouTubeBridge.instance.seekTo(target.inMilliseconds / 1000.0);
    }

    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine != null && state.hasActiveStream) {
      unawaited(
        engine.seek(target).then((_) {
          if (ref.mounted) {
            ref.read(audioHandlerProvider)?.syncPlaybackState();
          }
        }),
      );
    }
    _broadcastToListenRoomIfHost();
  }

  void seekToFraction(double fraction) {
    final double clamped = fraction.clamp(0.0, 1.0);
    final int targetMs =
        (state.effectiveDuration.inMilliseconds * clamped).round();
    seekTo(Duration(milliseconds: targetMs));
  }

  Future<void> nextTrack({Duration? fadeInDuration}) async {
    if (state.queue.isEmpty) return;
    final int currentIndex = state.queue.indexWhere(
      (DajovTrack t) => t.id == state.currentTrack.id,
    );

    final int nextIndex;
    if (state.isShuffleEnabled && state.queue.length > 1) {
      int candidate = _random.nextInt(state.queue.length);
      if (candidate == currentIndex) {
        candidate = (candidate + 1) % state.queue.length;
      }
      nextIndex = candidate;
    } else {
      nextIndex =
          currentIndex < 0 ? 0 : (currentIndex + 1) % state.queue.length;
    }

    await selectTrack(
      state.queue[nextIndex],
      fadeInDuration: fadeInDuration,
    );
  }

  Future<void> previousTrack() async {
    if (state.queue.isEmpty) return;
    if (state.position.inSeconds > 4) {
      seekTo(Duration.zero);
      return;
    }
    final int currentIndex = state.queue.indexWhere(
      (DajovTrack t) => t.id == state.currentTrack.id,
    );
    final int prevIndex =
        currentIndex <= 0 ? state.queue.length - 1 : currentIndex - 1;
    await selectTrack(state.queue[prevIndex]);
  }

  void setVolume(double value) {
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;
    _pendingFadeInDuration = null;
    final double clamped = value.clamp(0.0, 1.0);
    state = state.copyWith(
      volume: clamped,
      isMuted: clamped == 0.0,
    );
    if (_useWebYouTube) {
      WebYouTubeBridge.instance.setVolume(clamped);
    }
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine != null) {
      unawaited(engine.setVolume(clamped));
    }
    unawaited(
      SharedPreferences.getInstance()
          .then((SharedPreferences p) => p.setDouble(_volumePrefKey, clamped))
          .catchError((Object _) => false),
    );
  }

  void toggleMute() {
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;
    _pendingFadeInDuration = null;
    final bool nextMuted = !state.isMuted;
    state = state.copyWith(isMuted: nextMuted);
    if (_useWebYouTube) {
      WebYouTubeBridge.instance.setVolume(nextMuted ? 0.0 : state.volume);
    }
    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine != null) {
      unawaited(engine.setVolume(nextMuted ? 0.0 : state.volume));
    }
  }

  void toggleShuffle() {
    state = state.copyWith(isShuffleEnabled: !state.isShuffleEnabled);
  }

  void cycleRepeatMode() {
    final PlaybackRepeatMode next = switch (state.repeatMode) {
      PlaybackRepeatMode.off => PlaybackRepeatMode.all,
      PlaybackRepeatMode.all => PlaybackRepeatMode.one,
      PlaybackRepeatMode.one => PlaybackRepeatMode.off,
    };
    state = state.copyWith(repeatMode: next);

    final DajovMediaEngine? engine = ref.read(mediaEngineProvider);
    if (engine != null) {
      unawaited(engine.setLoopSingle(next == PlaybackRepeatMode.one));
    }
  }

  void toggleFavorite(String trackId, {DajovTrack? track}) {
    final Set<String> updated = Set<String>.from(state.favoriteIds);
    final Map<String, DajovTrack> updatedTracks =
        Map<String, DajovTrack>.from(state.favoriteTracksById);

    if (updated.add(trackId)) {
      final DajovTrack? resolved = track ?? _lookupKnownTrack(trackId);
      if (resolved != null) {
        updatedTracks[trackId] = resolved;
      }
    } else {
      updated.remove(trackId);
      updatedTracks.remove(trackId);
    }

    state = state.copyWith(
      favoriteIds: Set<String>.unmodifiable(updated),
      favoriteTracksById: Map<String, DajovTrack>.unmodifiable(updatedTracks),
    );

    final AuthProfileState auth = ref.read(authProfileProvider);
    if (auth.profile.isCloudConnected && auth.profile.uid.isNotEmpty) {
      unawaited(
        ref.read(offlineAccountCacheProvider).saveFavoritesForUser(
              auth.profile.uid,
              favoriteIds: updated,
              tracksById: updatedTracks,
            ),
      );
    }
    if (auth.isSignedInToCloud) {
      unawaited(
        ref
            .read(firestoreLibrarySyncProvider)
            .saveFavorites(
              uid: auth.profile.uid,
              favoriteIds: updated,
              favoriteTracksById: updatedTracks,
            )
            .catchError((Object _) {}),
      );
    }
  }

  DajovTrack? _lookupKnownTrack(String trackId) {
    if (state.currentTrack.id == trackId) return state.currentTrack;
    for (final DajovTrack t in state.queue) {
      if (t.id == trackId) return t;
    }
    final SearchState searchState = ref.read(searchControllerProvider);
    for (final DajovTrack t in searchState.results) {
      if (t.id == trackId) return t;
    }
    for (final DajovTrack t in searchState.trendingTracks) {
      if (t.id == trackId) return t;
    }
    final AlbumsState albumsState = ref.read(albumsProvider);
    for (final DajovTrack t in albumsState.recentTracks) {
      if (t.id == trackId) return t;
    }
    for (final album in albumsState.allAlbums) {
      for (final DajovTrack t in album.tracks) {
        if (t.id == trackId) return t;
      }
    }
    for (final DajovTrack t in DajovFeaturedCatalog.showcase) {
      if (t.id == trackId) return t;
    }
    return null;
  }

  void _broadcastToListenRoomIfHost({bool? overridePlaying}) {
    final ListenTogetherState roomState = ref.read(listenTogetherProvider);
    if (!roomState.isInRoom) return;

    unawaited(
      ref.read(listenTogetherProvider.notifier).broadcastHostPlayback(
            track: state.currentTrack,
            isPlaying: overridePlaying ?? state.isPlaying,
            position: state.position,
            mode: state.mode,
          ),
    );
  }

  Future<void> _handleTrackCompleted() async {
    if (_recordStatsForCurrentTrack) {
      ref
          .read(listeningStatsProvider.notifier)
          .markTrackCompleted(state.currentTrack);
    }
    switch (state.repeatMode) {
      case PlaybackRepeatMode.one:
        seekTo(Duration.zero);
        if (_useWebYouTube) {
          WebYouTubeBridge.instance.play();
        } else {
          await ref.read(mediaEngineProvider)?.play();
        }
      case PlaybackRepeatMode.all:
        await nextTrack();
      case PlaybackRepeatMode.off:
        final int currentIndex = state.queue.indexWhere(
          (DajovTrack t) => t.id == state.currentTrack.id,
        );
        final bool hasMore =
            currentIndex >= 0 && currentIndex < state.queue.length - 1;
        if (hasMore || state.isShuffleEnabled) {
          await nextTrack();
        } else {
          state = state.copyWith(isPlaying: false, position: Duration.zero);
        }
    }
  }

  List<DajovTrack> _resolveNextQueue(
    DajovTrack track,
    List<DajovTrack>? providedQueue,
  ) {
    if (providedQueue != null && providedQueue.isNotEmpty) {
      return List<DajovTrack>.unmodifiable(providedQueue);
    }
    final bool existsInCurrent =
        state.queue.any((DajovTrack item) => item.id == track.id);
    if (existsInCurrent) {
      return state.queue;
    }
    return List<DajovTrack>.unmodifiable(<DajovTrack>[track, ...state.queue]);
  }

  Future<ResolvedMediaStreams> _resolveTrackStreams(
    DajovTrack track, {
    bool forceRefresh = false,
    bool preferAlternateClient = false,
    bool requireVideo = false,
  }) async {
    if (track.directAudioUrl != null && track.directAudioUrl!.isNotEmpty) {
      return ResolvedMediaStreams(
        videoId: track.videoId ?? track.id,
        audioUrl: track.directAudioUrl!,
        videoUrl: track.directVideoUrl,
        isVideoMuxed: true,
        videoQualityLabel: track.directVideoUrl != null ? 'HD' : null,
        expiresAt: DateTime.now().add(const Duration(hours: 2)),
      );
    }

    final String? videoId = track.videoId;
    if (videoId == null || videoId.isEmpty) {
      throw StateError('La pista ${track.title} no tiene un origen multimedia.');
    }

    final SearchSourceMode sourceMode = ref.read(
      searchControllerProvider.select((SearchState s) => s.sourceMode),
    );
    final MediaSourceRepository repository =
        ref.read(mediaSourceRepositoryProvider);

    return repository.resolveStreams(
      videoId,
      preferredSource: sourceMode,
      forceRefresh: forceRefresh,
      preferAlternateClient: preferAlternateClient,
      requireVideo: requireVideo,
    );
  }
}

final NotifierProvider<PlayerUiNotifier, PlayerUiState> playerUiProvider =
    NotifierProvider<PlayerUiNotifier, PlayerUiState>(
  PlayerUiNotifier.new,
);
