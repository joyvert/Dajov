import 'dart:async';
import 'dart:convert';

import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/wrapped/domain/entities/listening_stats.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Registra de forma ligera y 100 % local (compatible offline) el historial de
/// escucha anual del usuario para alimentar:
/// 1. Las recomendaciones personalizadas en Inicio («Para ti»).
/// 2. La experiencia interactiva anual «Dajov Wrapped».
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

  String? _sessionTrackId;
  double _sessionSecondsAccum = 0.0;
  bool _sessionPlayCounted = false;
  double _unsavedSeconds = 0.0;
  DateTime _lastPersistAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _hydrated = false;

  String get _prefsKey => 'dajov_wrapped_stats_v1_$_year';

  @override
  ListeningStats build() {
    _year = DateTime.now().year;
    unawaited(_hydrate());
    return ListeningStats.empty(_year);
  }

  Future<void> _hydrate() async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_prefsKey);
      if (!ref.mounted || raw == null || raw.isEmpty) return;
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final ListeningStats loaded =
          ListeningStats.fromJson(decoded, fallbackYear: _year);
      _totalPlays = loaded.totalPlays;
      _totalSeconds = loaded.totalSeconds;
      for (int i = 0; i < 4; i++) {
        _hourBuckets[i] = i < loaded.hourBuckets.length ? loaded.hourBuckets[i] : 0;
      }
      _tracks.clear();
      for (final WrappedTrackStat t in loaded.topTracks) {
        _tracks[t.trackId] = t;
      }
      _artists.clear();
      for (final WrappedArtistStat a in loaded.topArtists) {
        _artists[_artistKey(a.artist)] = a;
      }
      _emitState();
    } catch (_) {
      // Continuar con contadores vacíos si los datos previos no son legibles.
    }
  }

  void recordListeningProgress({
    required DajovTrack track,
    required Duration delta,
  }) {
    if (track.id.isEmpty || delta <= Duration.zero) return;
    final double sec = delta.inMilliseconds / 1000.0;
    if (sec <= 0 || sec > 6.0) return;

    if (_sessionTrackId != track.id) {
      _sessionTrackId = track.id;
      _sessionSecondsAccum = 0.0;
      _sessionPlayCounted = false;
    }

    _sessionSecondsAccum += sec;
    _unsavedSeconds += sec;

    final int wholeSecs = _unsavedSeconds.floor();
    if (wholeSecs >= 1) {
      _unsavedSeconds -= wholeSecs;
      _addSeconds(track, wholeSecs);
    }

    if (!_sessionPlayCounted && _sessionSecondsAccum >= _minSecondsToCountPlay) {
      _sessionPlayCounted = true;
      _registerPlay(track);
      unawaited(_persist(force: true));
      return;
    }

    if (DateTime.now().difference(_lastPersistAt).inSeconds >= 18) {
      _emitState();
      unawaited(_persist(force: false));
    }
  }

  void markTrackCompleted(DajovTrack track) {
    if (track.id.isEmpty) return;
    if (_sessionTrackId != track.id || !_sessionPlayCounted) {
      _sessionTrackId = track.id;
      _sessionPlayCounted = true;
      _registerPlay(track);
    }
    unawaited(_persist(force: true));
  }

  void _addSeconds(DajovTrack track, int seconds) {
    _totalSeconds += seconds;
    final String art = track.artworkUrl ?? '';

    final WrappedTrackStat? existingTrack = _tracks[track.id];
    _tracks[track.id] = existingTrack == null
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
        : existingTrack.copyWith(
            title: track.title,
            artist: track.artist,
            album: track.album.isNotEmpty ? track.album : existingTrack.album,
            genre: track.genre.isNotEmpty ? track.genre : existingTrack.genre,
            artworkUrl: art.isNotEmpty ? art : existingTrack.artworkUrl,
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

    final WrappedTrackStat? existingTrack = _tracks[track.id];
    _tracks[track.id] = existingTrack == null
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
        : existingTrack.copyWith(
            playCount: existingTrack.playCount + 1,
            album: track.album.isNotEmpty ? track.album : existingTrack.album,
            genre: track.genre.isNotEmpty ? track.genre : existingTrack.genre,
            artworkUrl: art.isNotEmpty ? art : existingTrack.artworkUrl,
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
        final int byPlays = b.playCount.compareTo(a.playCount);
        if (byPlays != 0) return byPlays;
        return b.totalSeconds.compareTo(a.totalSeconds);
      });

    final List<WrappedArtistStat> sortedArtists = _artists.values.toList()
      ..sort((WrappedArtistStat a, WrappedArtistStat b) {
        final int byPlays = b.playCount.compareTo(a.playCount);
        if (byPlays != 0) return byPlays;
        return b.totalSeconds.compareTo(a.totalSeconds);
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

  Future<void> _persist({required bool force}) async {
    if (!force && DateTime.now().difference(_lastPersistAt).inSeconds < 15) {
      return;
    }
    _lastPersistAt = DateTime.now();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(state.toJson()));
    } catch (_) {
      // Silencioso en caso de restricción de almacenamiento.
    }
  }

  static String _primaryArtistName(String raw) {
    final String first = raw
        .split(RegExp(r'[,•&/]|\bft\.?\b|\bfeat\.?\b|\bx\b', caseSensitive: false))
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
