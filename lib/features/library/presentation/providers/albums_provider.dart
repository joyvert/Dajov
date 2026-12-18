import 'dart:async';

import 'package:dajov/features/library/data/datasources/albums_local_storage.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/profile/data/datasources/offline_account_cache.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<AlbumsLocalStorage> albumsLocalStorageProvider =
    Provider<AlbumsLocalStorage>((Ref ref) => AlbumsLocalStorage());

@immutable
class AlbumsState {
  const AlbumsState({
    required this.dailyMixes,
    required this.recommendedAlbums,
    required this.userAlbums,
    required this.recentTracks,
    this.isLoaded = false,
  });

  final List<DajovAlbum> dailyMixes;
  final List<DajovAlbum> recommendedAlbums;
  final List<DajovAlbum> userAlbums;
  final List<DajovTrack> recentTracks;
  final bool isLoaded;

  List<DajovAlbum> get allAlbums => <DajovAlbum>[
        ...userAlbums,
        ...dailyMixes,
        ...recommendedAlbums,
      ];

  AlbumsState copyWith({
    List<DajovAlbum>? dailyMixes,
    List<DajovAlbum>? recommendedAlbums,
    List<DajovAlbum>? userAlbums,
    List<DajovTrack>? recentTracks,
    bool? isLoaded,
  }) {
    return AlbumsState(
      dailyMixes: dailyMixes ?? this.dailyMixes,
      recommendedAlbums: recommendedAlbums ?? this.recommendedAlbums,
      userAlbums: userAlbums ?? this.userAlbums,
      recentTracks: recentTracks ?? this.recentTracks,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AlbumsState &&
        listEquals(other.dailyMixes, dailyMixes) &&
        listEquals(other.recommendedAlbums, recommendedAlbums) &&
        listEquals(other.userAlbums, userAlbums) &&
        listEquals(other.recentTracks, recentTracks) &&
        other.isLoaded == isLoaded;
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(dailyMixes),
        Object.hashAll(recommendedAlbums),
        Object.hashAll(userAlbums),
        Object.hashAll(recentTracks),
        isLoaded,
      );
}

class AlbumsNotifier extends Notifier<AlbumsState> {
  @override
  AlbumsState build() {
    unawaited(_hydrateUserAlbums());
    return AlbumsState(
      dailyMixes: DajovCuratedAlbums.dailyMixes,
      recommendedAlbums: DajovCuratedAlbums.recommendedAlbums,
      userAlbums: const <DajovAlbum>[],
      recentTracks: DajovFeaturedCatalog.showcase,
    );
  }

  Future<void> _hydrateUserAlbums() async {
    final AuthProfileState auth = ref.read(authProfileProvider);
    if (!auth.isSignedInToCloud) {
      final cachedProfile =
          await ref.read(offlineAccountCacheProvider).loadCachedProfile();
      if (!ref.mounted) return;
      if (cachedProfile != null) {
        await loadLocalForUser(cachedProfile.uid);
        return;
      }
      state = state.copyWith(isLoaded: true);
      return;
    }
    await loadLocalForUser(auth.profile.uid);
    if (!ref.mounted) return;
    await syncWithCloudUser(auth.profile.uid);
  }

  /// Carga instantáneamente los álbumes guardados localmente para la cuenta [uid]
  /// (funciona 100% sin internet).
  Future<void> loadLocalForUser(String uid) async {
    if (uid.isEmpty) return;
    final List<DajovAlbum> cached =
        await ref.read(offlineAccountCacheProvider).loadAlbumsForUser(uid);
    if (!ref.mounted) return;
    if (cached.isEmpty) {
      state = state.copyWith(isLoaded: true);
      return;
    }
    final Set<String> seenIds = <String>{};
    final List<DajovAlbum> merged = <DajovAlbum>[
      for (final DajovAlbum a in state.userAlbums)
        if (seenIds.add(a.id)) a,
      for (final DajovAlbum a in cached)
        if (seenIds.add(a.id)) a,
    ];
    state = state.copyWith(
      userAlbums: List<DajovAlbum>.unmodifiable(merged),
      isLoaded: true,
    );
  }

  Future<void> syncWithCloudUser(String uid) async {
    await loadLocalForUser(uid);
    if (!ref.mounted) return;
    final List<DajovAlbum> current = List<DajovAlbum>.from(state.userAlbums);
    for (final DajovAlbum album in current) {
      await ref
          .read(firestoreLibrarySyncProvider)
          .upsertAlbum(uid: uid, album: album)
          .catchError((Object _) {});
    }
    try {
      final List<DajovAlbum> remote = await ref
          .read(firestoreLibrarySyncProvider)
          .fetchUserAlbums(uid);
      if (!ref.mounted) return;
      final Set<String> seenIds = <String>{};
      final List<DajovAlbum> merged = <DajovAlbum>[
        for (final DajovAlbum a in current)
          if (seenIds.add(a.id)) a,
        for (final DajovAlbum a in remote)
          if (seenIds.add(a.id)) a,
      ];
      state = state.copyWith(
        userAlbums: List<DajovAlbum>.unmodifiable(merged),
        isLoaded: true,
      );
      await ref
          .read(offlineAccountCacheProvider)
          .saveAlbumsForUser(uid, merged);
      return;
    } catch (_) {
      // Conservar álbumes cargados desde caché local si falla red.
    }
    if (!ref.mounted) return;
    state = state.copyWith(isLoaded: true);
  }

  void resetForGuest() {
    state = state.copyWith(
      userAlbums: const <DajovAlbum>[],
      isLoaded: true,
    );
  }

  Future<DajovAlbum> createAlbum({
    required String title,
    String subtitle = '',
    String description = '',
    String? coverUrl,
    int accentColorValue = 0xFFFF5E00,
    int dominantColorValue = 0xFF160C07,
    List<DajovTrack> initialTracks = const <DajovTrack>[],
  }) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    final String cleanTitle = title.trim();
    final String resolvedSubtitle = subtitle.trim().isEmpty
        ? 'Álbum personal • ${initialTracks.length} pistas'
        : subtitle.trim();

    final DajovAlbum created = DajovAlbum(
      id: 'user-album-$now',
      title: cleanTitle,
      subtitle: resolvedSubtitle,
      description: description.trim(),
      coverUrl: (coverUrl != null && coverUrl.isNotEmpty) ? coverUrl : null,
      category: AlbumCategory.userAlbum,
      tracks: List<DajovTrack>.unmodifiable(initialTracks),
      accentColorValue: accentColorValue,
      dominantColorValue: dominantColorValue,
      badgeLabel: 'Tu álbum',
      createdAtMillis: now,
    );

    final List<DajovAlbum> updated = <DajovAlbum>[created, ...state.userAlbums];
    state = state.copyWith(userAlbums: updated);
    await _persistUserAlbums(updated);
    _syncAlbumToFirestoreIfSignedIn(created);
    return created;
  }

  Future<bool> addTrackToAlbum({
    required String albumId,
    required DajovTrack track,
  }) async {
    final int index =
        state.userAlbums.indexWhere((DajovAlbum a) => a.id == albumId);
    if (index < 0) return false;

    final DajovAlbum target = state.userAlbums[index];
    final bool alreadyExists =
        target.tracks.any((DajovTrack t) => t.id == track.id);
    if (alreadyExists) return false;

    final List<DajovTrack> nextTracks = <DajovTrack>[...target.tracks, track];
    final DajovAlbum updatedAlbum = target.copyWith(
      tracks: nextTracks,
      subtitle: 'Álbum personal • ${nextTracks.length} pistas',
    );

    final List<DajovAlbum> updatedList = List<DajovAlbum>.from(state.userAlbums)
      ..[index] = updatedAlbum;
    state = state.copyWith(userAlbums: updatedList);
    await _persistUserAlbums(updatedList);
    _syncAlbumToFirestoreIfSignedIn(updatedAlbum);
    return true;
  }

  Future<void> removeTrackFromAlbum({
    required String albumId,
    required String trackId,
  }) async {
    final int index =
        state.userAlbums.indexWhere((DajovAlbum a) => a.id == albumId);
    if (index < 0) return;

    final DajovAlbum target = state.userAlbums[index];
    final List<DajovTrack> nextTracks = target.tracks
        .where((DajovTrack t) => t.id != trackId)
        .toList(growable: false);

    final DajovAlbum updatedAlbum = target.copyWith(
      tracks: nextTracks,
      subtitle: 'Álbum personal • ${nextTracks.length} pistas',
    );

    final List<DajovAlbum> updatedList = List<DajovAlbum>.from(state.userAlbums)
      ..[index] = updatedAlbum;
    state = state.copyWith(userAlbums: updatedList);
    await _persistUserAlbums(updatedList);
    _syncAlbumToFirestoreIfSignedIn(updatedAlbum);
  }

  Future<void> deleteAlbum(String albumId) async {
    final List<DajovAlbum> updatedList = state.userAlbums
        .where((DajovAlbum a) => a.id != albumId)
        .toList(growable: false);
    state = state.copyWith(userAlbums: updatedList);
    await _persistUserAlbums(updatedList);

    final AuthProfileState auth = ref.read(authProfileProvider);
    if (auth.isSignedInToCloud) {
      unawaited(
        ref
            .read(firestoreLibrarySyncProvider)
            .deleteAlbum(uid: auth.profile.uid, albumId: albumId)
            .catchError((Object _) {}),
      );
    }
  }

  Future<void> _persistUserAlbums(List<DajovAlbum> albums) async {
    await ref.read(albumsLocalStorageProvider).saveUserAlbums(albums);
    final AuthProfileState auth = ref.read(authProfileProvider);
    if (auth.profile.isCloudConnected && auth.profile.uid.isNotEmpty) {
      await ref
          .read(offlineAccountCacheProvider)
          .saveAlbumsForUser(auth.profile.uid, albums);
    }
  }

  void _syncAlbumToFirestoreIfSignedIn(DajovAlbum album) {
    final AuthProfileState auth = ref.read(authProfileProvider);
    if (!auth.isSignedInToCloud) return;
    unawaited(
      ref
          .read(firestoreLibrarySyncProvider)
          .upsertAlbum(uid: auth.profile.uid, album: album)
          .catchError((Object _) {}),
    );
  }

  void recordPlayedTrack(DajovTrack track) {
    final List<DajovTrack> next = <DajovTrack>[
      track,
      ...state.recentTracks.where((DajovTrack t) => t.id != track.id),
    ].take(14).toList(growable: false);
    state = state.copyWith(recentTracks: next);
  }
}

final NotifierProvider<AlbumsNotifier, AlbumsState> albumsProvider =
    NotifierProvider<AlbumsNotifier, AlbumsState>(
  AlbumsNotifier.new,
);
