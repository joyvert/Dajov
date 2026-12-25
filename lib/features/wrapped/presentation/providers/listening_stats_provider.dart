import 'dart:async';
import 'dart:convert';

import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/wrapped/domain/entities/listening_stats.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Registra el historial de escucha anual **aislado estrictamente por cuenta (`uid`)**
/// (con soporte offline local y sincronización en Cloud Firestore por usuario) para alimentar:
/// 1. Las recomendaciones personalizadas en Inicio («Para ti») de esa cuenta.
/// 2. La experiencia interactiva anual «Dajov Wrapped» con datos 100 % reales.
class ListeningStatsNotifier extends Notifier<ListeningStats> {
  static const int _minSecondsToCountPlay = 20;
  static const int _maxStoredTracks = 80;
  static const int _maxStoredArtists = 50;

  final Map<String, WrappedTrackStat> _tracks = <String, WrappedTrackStat>{};
  final Map<String, WrappedArtistStat> _artists = <String, WrappedArtistStat>{};
  final List<int> _hourBuckets = <int>[0, 0, 0, 0];

  int _totalPlays = 0;
  int _totalSeconds = 0;
  int _year = DateTime.now().year;

  String _activeUid = 'local-guest';
  bool _canSyncCloud = false;
  bool _isSignedInAccount = false;
  int _hydrateGeneration = 0;

  String? _sessionTrackId;
  double _sessionSecondsAccum = 0.0;
  bool _sessionPlayCounted = false;
  double _unsavedSeconds = 0.0;
  DateTime _lastPersistAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastCloudSyncAt = DateTime.fromMillisecondsSinceEpoch(0);

  String _scopedPrefsKeyFor(String uid) =>
      'dajov_wrapped_stats_v2_${_year}_$uid';
  String get _legacyGlobalPrefsKey => 'dajov_wrapped_stats_v1_$_year';

  @override
  ListeningStats build() {
    final ({String uid, String email, bool isSignedIn, bool canSyncCloud})
        account = ref.watch(
      authProfileProvider.select(
        (AuthProfileState s) => (
          uid: s.profile.uid.trim().isEmpty
              ? 'local-guest'
              : s.profile.uid.trim(),
          email: s.profile.email.trim().toLowerCase(),
          isSignedIn: s.profile.isSignedInAccount,
          canSyncCloud: s.isSignedInToCloud && !s.profile.isAnonymous,
        ),
      ),
    );

    _year = DateTime.now().year;
    _activeUid = account.uid;
    _isSignedInAccount = account.isSignedIn;
    _canSyncCloud = account.canSyncCloud;
    _resetInMemoryCounters();

    if (!account.isSignedIn) {
      return ListeningStats.empty(_year);
    }

    final int generation = ++_hydrateGeneration;
    unawaited(
      _hydrateForAccount(
        uid: account.uid,
        email: account.email,
        canSyncCloud: account.canSyncCloud,
        generation: generation,
      ),
    );
    return ListeningStats.empty(_year);
  }

  void _resetInMemoryCounters() {
    _tracks.clear();
    _artists.clear();
    for (int i = 0; i < 4; i++) {
      _hourBuckets[i] = 0;
    }
    _totalPlays = 0;
    _totalSeconds = 0;
    _sessionTrackId = null;
    _sessionSecondsAccum = 0.0;
    _sessionPlayCounted = false;
    _unsavedSeconds = 0.0;
    _lastPersistAt = DateTime.fromMillisecondsSinceEpoch(0);
    _lastCloudSyncAt = DateTime.fromMillisecondsSinceEpoch(0);
  }

  void _applyLoadedStats(ListeningStats loaded) {
    _totalPlays = loaded.totalPlays;
    _totalSeconds = loaded.totalSeconds;
    for (int i = 0; i < 4; i++) {
      _hourBuckets[i] =
          i < loaded.hourBuckets.length ? loaded.hourBuckets[i] : 0;
    }
    _tracks.clear();
    for (final WrappedTrackStat t in loaded.topTracks) {
      if (t.trackId.isEmpty) continue;
      final String k = ListeningStats.canonicalTrackKey(
        trackId: t.trackId,
        title: t.title,
        artist: t.artist,
      );
      final WrappedTrackStat? existing = _tracks[k];
      if (existing == null) {
        _tracks[k] = t;
      } else {
        final String preferredId =
            existing.trackId.startsWith('yt-') ? existing.trackId : t.trackId;
        _tracks[k] = WrappedTrackStat(
          trackId: preferredId,
          title: existing.title.length >= t.title.length
              ? existing.title
              : t.title,
          artist: existing.artist,
          artworkUrl: existing.artworkUrl.isNotEmpty
              ? existing.artworkUrl
              : t.artworkUrl,
          playCount: existing.playCount + t.playCount,
          totalSeconds: existing.totalSeconds + t.totalSeconds,
          album: existing.album.isNotEmpty ? existing.album : t.album,
          genre: existing.genre.isNotEmpty ? existing.genre : t.genre,
        );
      }
    }
    _artists.clear();
    for (final WrappedArtistStat a in loaded.topArtists) {
      final String k = _artistKey(a.artist);
      if (k.isNotEmpty) {
        _artists[k] = a;
      }
    }
  }

  /// Verifica si esta cuenta ya era propietaria de biblioteca en este dispositivo
  /// antes de la migración a claves por `uid`, evitando que cuentas recién creadas
  /// hereden el historial global anterior.
  bool _canClaimLegacyDeviceStats(
    SharedPreferences prefs, {
    required String uid,
    required String email,
  }) {
    if (uid.isEmpty || uid == 'local-guest') return false;
    if (email.startsWith('joyvert')) return true;

    final String? cachedAlbums = prefs.getString('dajov_cached_albums_v1_$uid');
    if (cachedAlbums != null && cachedAlbums.trim().length > 4) {
      return true;
    }

    final String? cachedFavs =
        prefs.getString('dajov_cached_favorites_v1_$uid');
    if (cachedFavs != null && cachedFavs.contains('"yt-')) {
      return true;
    }
    return false;
  }

  Future<void> _hydrateForAccount({
    required String uid,
    required String email,
    required bool canSyncCloud,
    required int generation,
  }) async {
    ListeningStats localStats = ListeningStats.empty(_year);
    bool migratedLegacy = false;

    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (!ref.mounted ||
          generation != _hydrateGeneration ||
          _activeUid != uid) {
        return;
      }

      final String scopedKey = _scopedPrefsKeyFor(uid);
      String? raw = prefs.getString(scopedKey);

      if ((raw == null || raw.isEmpty) &&
          _canClaimLegacyDeviceStats(prefs, uid: uid, email: email)) {
        final String? legacyRaw = prefs.getString(_legacyGlobalPrefsKey);
        if (legacyRaw != null && legacyRaw.isNotEmpty) {
          raw = legacyRaw;
          migratedLegacy = true;
          await prefs.setString(scopedKey, legacyRaw);
          await prefs.remove(_legacyGlobalPrefsKey);
        }
      }

      if (raw != null && raw.isNotEmpty) {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          localStats = ListeningStats.fromJson(decoded, fallbackYear: _year);
        }
      }

      if (!ref.mounted ||
          generation != _hydrateGeneration ||
          _activeUid != uid) {
        return;
      }

      if (localStats.hasRealData) {
        _applyLoadedStats(localStats);
        _emitState();
      }
    } catch (_) {
      // Continuar con estado limpio si la lectura local fallara.
    }

    if (!canSyncCloud || uid == 'local-guest') return;

    try {
      final ListeningStats? remoteStats = await ref
          .read(firestoreLibrarySyncProvider)
          .fetchWrappedStats(uid: uid, year: _year);
      if (!ref.mounted ||
          generation != _hydrateGeneration ||
          _activeUid != uid) {
        return;
      }

      final ListeningStats currentInMemory = state;
      final ListeningStats baseLocal =
          ListeningStats.merge(localStats, currentInMemory);
      final ListeningStats merged = remoteStats != null
          ? ListeningStats.merge(baseLocal, remoteStats)
          : baseLocal;

      if (merged.hasRealData) {
        _applyLoadedStats(merged);
        _emitState();
        await _persistLocalForUid(uid, state);

        final bool shouldPushCloud = migratedLegacy ||
            remoteStats == null ||
            merged.totalPlays > remoteStats.totalPlays ||
            merged.totalSeconds > remoteStats.totalSeconds;
        if (shouldPushCloud) {
          _lastCloudSyncAt = DateTime.now();
          unawaited(
            ref
                .read(firestoreLibrarySyncProvider)
                .saveWrappedStats(uid: uid, stats: state)
                .catchError((Object _) {}),
          );
        }
      }
    } catch (_) {
      // Mantener estadísticas locales si el dispositivo está sin conexión.
    }
  }

  void recordListeningProgress({
    required DajovTrack track,
    required Duration delta,
  }) {
    if (!_isSignedInAccount || track.id.isEmpty || delta <= Duration.zero) {
      return;
    }
    final double sec = delta.inMilliseconds / 1000.0;
    if (sec <= 0 || sec > 6.0) return;

    final String canonicalKey = ListeningStats.canonicalTrackKey(
      trackId: track.id,
      title: track.title,
      artist: track.artist,
    );
    if (_sessionTrackId != canonicalKey) {
      _sessionTrackId = canonicalKey;
      _sessionSecondsAccum = 0.0;
      _sessionPlayCounted = false;
    }

    _sessionSecondsAccum += sec;
    _unsavedSeconds += sec;

    final int wholeSecs = _unsavedSeconds.floor();
    if (wholeSecs >= 1) {
      _unsavedSeconds -= wholeSecs;
      _addSeconds(track, wholeSecs);
      _emitState();
    }

    if (!_sessionPlayCounted && _sessionSecondsAccum >= _minSecondsToCountPlay) {
      _sessionPlayCounted = true;
      _registerPlay(track);
      unawaited(_persist(force: true, allowCloudPush: true));
      return;
    }

    if (DateTime.now().difference(_lastPersistAt).inSeconds >= 18) {
      unawaited(_persist(force: false, allowCloudPush: false));
    }
  }

  void markTrackCompleted(DajovTrack track) {
    if (!_isSignedInAccount || track.id.isEmpty) return;
    final String canonicalKey = ListeningStats.canonicalTrackKey(
      trackId: track.id,
      title: track.title,
      artist: track.artist,
    );
    if (_sessionTrackId != canonicalKey || !_sessionPlayCounted) {
      _sessionTrackId = canonicalKey;
      _sessionPlayCounted = true;
      _registerPlay(track);
    }
    unawaited(_persist(force: true, allowCloudPush: true));
  }

  void _addSeconds(DajovTrack track, int seconds) {
    _totalSeconds += seconds;
    final String art = track.artworkUrl ?? '';
    final String canonicalKey = ListeningStats.canonicalTrackKey(
      trackId: track.id,
      title: track.title,
      artist: track.artist,
    );

    final WrappedTrackStat? existingTrack = _tracks[canonicalKey];
    _tracks[canonicalKey] = existingTrack == null
        ? WrappedTrackStat(
            trackId: track.id,
            title: track.title,
            artist: track.artist,
            artworkUrl: art,
            album: track.album,
            genre: track.genre,
            playCount: 0,
            totalSeconds: seconds,
          )
        : WrappedTrackStat(
            trackId: track.id.startsWith('yt-')
                ? track.id
                : existingTrack.trackId,
            title: track.title,
            artist: track.artist,
            artworkUrl: art.isNotEmpty ? art : existingTrack.artworkUrl,
            album: track.album.isNotEmpty ? track.album : existingTrack.album,
            genre: track.genre.isNotEmpty ? track.genre : existingTrack.genre,
            playCount: existingTrack.playCount,
            totalSeconds: existingTrack.totalSeconds + seconds,
          );

    final String aKey = _artistKey(track.artist);
    if (aKey.isNotEmpty) {
      final String displayArtist = _primaryArtistName(track.artist);
      final WrappedArtistStat? existingArtist = _artists[aKey];
      _artists[aKey] = existingArtist == null
          ? WrappedArtistStat(
              artist: displayArtist,
              playCount: 0,
              totalSeconds: seconds,
              artworkUrl: art,
              topSongTitle: track.title,
            )
          : existingArtist.copyWith(
              totalSeconds: existingArtist.totalSeconds + seconds,
              artworkUrl: existingArtist.artworkUrl.isNotEmpty
                  ? existingArtist.artworkUrl
                  : art,
              topSongTitle: existingArtist.topSongTitle.isNotEmpty
                  ? existingArtist.topSongTitle
                  : track.title,
            );
    }
  }

  void _registerPlay(DajovTrack track) {
    _totalPlays += 1;
    final String art = track.artworkUrl ?? '';
    final int bucket = DateTime.now().hour ~/ 6;
    if (bucket >= 0 && bucket < 4) {
      _hourBuckets[bucket] += 1;
    }

    final String canonicalKey = ListeningStats.canonicalTrackKey(
      trackId: track.id,
      title: track.title,
      artist: track.artist,
    );
    final WrappedTrackStat? existingTrack = _tracks[canonicalKey];
    _tracks[canonicalKey] = existingTrack == null
        ? WrappedTrackStat(
            trackId: track.id,
            title: track.title,
            artist: track.artist,
            artworkUrl: art,
            album: track.album,
            genre: track.genre,
            playCount: 1,
            totalSeconds: _sessionSecondsAccum.round(),
          )
        : WrappedTrackStat(
            trackId: track.id.startsWith('yt-')
                ? track.id
                : existingTrack.trackId,
            title: existingTrack.title,
            artist: existingTrack.artist,
            artworkUrl: art.isNotEmpty ? art : existingTrack.artworkUrl,
            album: track.album.isNotEmpty ? track.album : existingTrack.album,
            genre: track.genre.isNotEmpty ? track.genre : existingTrack.genre,
            playCount: existingTrack.playCount + 1,
            totalSeconds: existingTrack.totalSeconds,
          );

    final String aKey = _artistKey(track.artist);
    if (aKey.isNotEmpty) {
      final String displayArtist = _primaryArtistName(track.artist);
      final WrappedArtistStat? existingArtist = _artists[aKey];
      _artists[aKey] = existingArtist == null
          ? WrappedArtistStat(
              artist: displayArtist,
              playCount: 1,
              totalSeconds: _sessionSecondsAccum.round(),
              artworkUrl: art,
              topSongTitle: track.title,
            )
          : existingArtist.copyWith(
              playCount: existingArtist.playCount + 1,
              artworkUrl: existingArtist.artworkUrl.isNotEmpty
                  ? existingArtist.artworkUrl
                  : art,
              topSongTitle: track.title,
            );
    }

    _emitState();
  }

  void _emitState() {
    if (!ref.mounted) return;
    final List<WrappedTrackStat> sortedTracks = _tracks.values.toList()
      ..sort((WrappedTrackStat a, WrappedTrackStat b) {
        final int bySeconds = b.totalSeconds.compareTo(a.totalSeconds);
        if (bySeconds != 0) return bySeconds;
        return b.playCount.compareTo(a.playCount);
      });

    final List<WrappedArtistStat> sortedArtists = _artists.values.toList()
      ..sort((WrappedArtistStat a, WrappedArtistStat b) {
        final int bySeconds = b.totalSeconds.compareTo(a.totalSeconds);
        if (bySeconds != 0) return bySeconds;
        return b.playCount.compareTo(a.playCount);
      });

    state = ListeningStats(
      year: _year,
      totalPlays: _totalPlays,
      totalSeconds: _totalSeconds,
      hourBuckets: List<int>.from(_hourBuckets),
      topTracks: sortedTracks.take(_maxStoredTracks).toList(growable: false),
      topArtists: sortedArtists.take(_maxStoredArtists).toList(growable: false),
    );
  }

  Future<void> _persistLocalForUid(String uid, ListeningStats snapshot) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _scopedPrefsKeyFor(uid),
        jsonEncode(snapshot.toJson()),
      );
    } catch (_) {
      // Silencioso en caso de restricción de almacenamiento.
    }
  }

  Future<void> _persist({
    required bool force,
    required bool allowCloudPush,
  }) async {
    final DateTime now = DateTime.now();
    if (!force && now.difference(_lastPersistAt).inSeconds < 15) {
      return;
    }
    _lastPersistAt = now;
    final String uid = _activeUid;
    final ListeningStats snapshot = state;
    await _persistLocalForUid(uid, snapshot);

    if (allowCloudPush &&
        _canSyncCloud &&
        uid != 'local-guest' &&
        now.difference(_lastCloudSyncAt).inSeconds >= 40) {
      _lastCloudSyncAt = now;
      unawaited(
        ref
            .read(firestoreLibrarySyncProvider)
            .saveWrappedStats(uid: uid, stats: snapshot)
            .catchError((Object _) {}),
      );
    }
  }

  static String _primaryArtistName(String raw) {
    final String first = raw
        .split(
          RegExp(r'[,•&/]|\bft\.?\b|\bfeat\.?\b|\bx\b', caseSensitive: false),
        )
        .first
        .trim();
    return first.isEmpty ? raw.trim() : first;
  }

  static String _artistKey(String raw) {
    final String name = _primaryArtistName(raw).toLowerCase().trim();
    if (name.length < 2 || name == 'artista' || name == 'dajov hd') return '';
    return name;
  }
}

final NotifierProvider<ListeningStatsNotifier, ListeningStats>
    listeningStatsProvider =
    NotifierProvider<ListeningStatsNotifier, ListeningStats>(
  ListeningStatsNotifier.new,
);
