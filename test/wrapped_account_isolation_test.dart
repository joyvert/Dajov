import 'dart:convert';

import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/profile/domain/entities/dajov_user_profile.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/wrapped/domain/entities/listening_stats.dart';
import 'package:dajov/features/wrapped/presentation/providers/listening_stats_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthProfileNotifier extends AuthProfileNotifier {
  AuthProfileState _current = const AuthProfileState(
    profile: DajovUserProfile(
      uid: 'uid-nuevo-correo',
      email: 'cuenta.nueva@gmail.com',
      displayName: 'Cuenta Nueva',
      isAnonymous: false,
      isCloudConnected: true,
    ),
    isFirebaseConfigured: false,
  );

  @override
  AuthProfileState build() => _current;

  void switchUser({
    required String uid,
    required String email,
    required String name,
  }) {
    _current = AuthProfileState(
      profile: DajovUserProfile(
        uid: uid,
        email: email,
        displayName: name,
        isAnonymous: false,
        isCloudConnected: true,
      ),
      isFirebaseConfigured: false,
    );
    state = _current;
  }

  void switchToGuest() {
    _current = const AuthProfileState(
      profile: DajovUserProfile.localDefault,
      isFirebaseConfigured: false,
    );
    state = _current;
  }
}

void main() {
  group('Wrapped account isolation & threshold rules', () {
    test(
        'new account does NOT inherit legacy personal stats and starts insufficient, while personal account preserves them',
        () async {
      final int year = DateTime.now().year;
      final ListeningStats personalLegacy = ListeningStats(
        year: year,
        totalPlays: 18,
        totalSeconds: 54 * 60,
        hourBuckets: const <int>[2, 4, 5, 7],
        topTracks: const <WrappedTrackStat>[
          WrappedTrackStat(
            trackId: 'yt-1',
            title: 'Blinding Lights',
            artist: 'The Weeknd',
            artworkUrl: '',
            playCount: 8,
            totalSeconds: 1600,
          ),
          WrappedTrackStat(
            trackId: 'yt-2',
            title: 'DÁKITI',
            artist: 'Bad Bunny',
            artworkUrl: '',
            playCount: 6,
            totalSeconds: 1000,
          ),
          WrappedTrackStat(
            trackId: 'yt-3',
            title: 'PROVENZA',
            artist: 'KAROL G',
            artworkUrl: '',
            playCount: 4,
            totalSeconds: 640,
          ),
        ],
        topArtists: const <WrappedArtistStat>[
          WrappedArtistStat(
            artist: 'The Weeknd',
            playCount: 8,
            totalSeconds: 1600,
          ),
        ],
      );

      SharedPreferences.setMockInitialValues(<String, Object>{
        'dajov_wrapped_stats_v1_$year': jsonEncode(personalLegacy.toJson()),
      });

      final _TestAuthProfileNotifier fakeAuth = _TestAuthProfileNotifier();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          authProfileProvider.overrideWith(() => fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      // Keep provider alive across account switches
      final ProviderSubscription<ListeningStats> sub = container.listen(
        listeningStatsProvider,
        (_, __) {},
      );
      addTearDown(sub.close);

      await Future<void>.delayed(const Duration(milliseconds: 40));

      // 1) New email sees 0 plays and is blocked from viewing Wrapped
      final ListeningStats newAccountStats =
          container.read(listeningStatsProvider);
      expect(newAccountStats.totalPlays, 0);
      expect(newAccountStats.uniqueTracksCount, 0);
      expect(newAccountStats.hasRealData, isFalse);
      expect(newAccountStats.hasEnoughDataForWrapped, isFalse);

      // 2) Switch to personal email -> claims legacy v1 stats and unlocks Wrapped
      fakeAuth.switchUser(
        uid: 'uid-personal-joyvert',
        email: 'joyvertr@gmail.com',
        name: 'Joyvert',
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));

      final ListeningStats personalStats =
          container.read(listeningStatsProvider);
      expect(personalStats.totalPlays, 18);
      expect(personalStats.uniqueTracksCount, 3);
      expect(personalStats.hasEnoughDataForWrapped, isTrue);

      // 3) Switch back to new email -> stays completely empty (0 plays)
      fakeAuth.switchUser(
        uid: 'uid-nuevo-correo',
        email: 'cuenta.nueva@gmail.com',
        name: 'Cuenta Nueva',
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));

      final ListeningStats backToNew = container.read(listeningStatsProvider);
      expect(backToNew.totalPlays, 0);
      expect(backToNew.hasEnoughDataForWrapped, isFalse);

      // 4) Record plays on new account and verify threshold unlocking (3 tracks & 5 plays)
      final ListeningStatsNotifier statsNotifier =
          container.read(listeningStatsProvider.notifier);
      for (int i = 0; i < 3; i++) {
        statsNotifier.markTrackCompleted(DajovFeaturedCatalog.showcase[i]);
      }
      // 3 unique tracks, 3 plays -> still < 5 plays
      expect(container.read(listeningStatsProvider).uniqueTracksCount, 3);
      expect(container.read(listeningStatsProvider).totalPlays, 3);
      expect(
        container.read(listeningStatsProvider).hasEnoughDataForWrapped,
        isFalse,
      );

      statsNotifier.markTrackCompleted(DajovFeaturedCatalog.showcase[3]);
      statsNotifier.markTrackCompleted(DajovFeaturedCatalog.showcase[4]);
      expect(container.read(listeningStatsProvider).totalPlays, 5);
      expect(
        container.read(listeningStatsProvider).hasEnoughDataForWrapped,
        isTrue,
      );
    });

    test('ListeningStats.merge is idempotent and never inflates play counts',
        () {
      const ListeningStats sample = ListeningStats(
        year: 2026,
        totalPlays: 10,
        totalSeconds: 1800,
        hourBuckets: <int>[1, 2, 3, 4],
        topTracks: <WrappedTrackStat>[
          WrappedTrackStat(
            trackId: 't1',
            title: 'Song 1',
            artist: 'Artist 1',
            artworkUrl: 'https://example.com/1.jpg',
            playCount: 10,
            totalSeconds: 1800,
          ),
        ],
        topArtists: <WrappedArtistStat>[
          WrappedArtistStat(
            artist: 'Artist 1',
            playCount: 10,
            totalSeconds: 1800,
          ),
        ],
      );

      final ListeningStats mergedSame = ListeningStats.merge(sample, sample);
      expect(mergedSame.totalPlays, 10);
      expect(mergedSame.totalSeconds, 1800);
      expect(mergedSame.topTracks.first.playCount, 10);
    });

    test('ranks tracks by real listening time (totalSeconds) and unifies duplicate IDs',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final _TestAuthProfileNotifier fakeAuth = _TestAuthProfileNotifier();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          authProfileProvider.overrideWith(() => fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      final ProviderSubscription<ListeningStats> sub = container.listen(
        listeningStatsProvider,
        (_, __) {},
      );
      addTearDown(sub.close);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final ListeningStatsNotifier stats =
          container.read(listeningStatsProvider.notifier);

      // Blinding Lights: 6 short plays of 22s = 132s total
      final DajovTrack blinding = DajovFeaturedCatalog.showcase.first;
      for (int i = 0; i < 6; i++) {
        stats.recordListeningProgress(
          track: blinding,
          delta: const Duration(seconds: 5),
        );
        stats.recordListeningProgress(
          track: blinding,
          delta: const Duration(seconds: 5),
        );
        stats.recordListeningProgress(
          track: blinding,
          delta: const Duration(seconds: 5),
        );
        stats.recordListeningProgress(
          track: blinding,
          delta: const Duration(seconds: 5),
        );
        stats.recordListeningProgress(
          track: blinding,
          delta: const Duration(seconds: 2),
        );
        stats.markTrackCompleted(DajovFeaturedCatalog.showcase[1]);
      }

      // Another track played twice across iTunes ID and YouTube ID for 600s total
      const DajovTrack dakitiItunes = DajovTrack(
        id: 'itunes-999',
        title: 'DÁKITI',
        artist: 'Bad Bunny & Jhay Cortez',
        album: 'El Último Tour del Mundo',
        duration: Duration(minutes: 3, seconds: 34),
      );
      const DajovTrack dakitiYt = DajovTrack(
        id: 'yt-TmKh7lAwnBI',
        videoId: 'TmKh7lAwnBI',
        title: 'DÁKITI (Official Video)',
        artist: 'Bad Bunny',
        album: 'El Último Tour del Mundo',
        duration: Duration(minutes: 3, seconds: 34),
      );

      for (int i = 0; i < 60; i++) {
        stats.recordListeningProgress(
          track: dakitiItunes,
          delta: const Duration(seconds: 5),
        );
      }
      for (int i = 0; i < 60; i++) {
        stats.recordListeningProgress(
          track: dakitiYt,
          delta: const Duration(seconds: 5),
        );
      }

      final ListeningStats result = container.read(listeningStatsProvider);
      expect(result.topTracks.first.title, contains('DÁKITI'));
      expect(result.topTracks.first.totalSeconds, greaterThanOrEqualTo(600));
      expect(result.topTracks.first.trackId, 'yt-TmKh7lAwnBI');
      expect(
        result.topTracks
            .where((WrappedTrackStat t) => t.title.contains('DÁKITI'))
            .length,
        1,
      );
    });

    test('guest accounts have isSignedInAccount == false and never accumulate Wrapped stats',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final _TestAuthProfileNotifier fakeAuth = _TestAuthProfileNotifier();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          authProfileProvider.overrideWith(() => fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      // Initialize notifier first, then switch to guest
      container.read(authProfileProvider);
      fakeAuth.switchToGuest();

      final ProviderSubscription<ListeningStats> sub = container.listen(
        listeningStatsProvider,
        (_, __) {},
      );
      addTearDown(sub.close);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(
        container.read(authProfileProvider).profile.isSignedInAccount,
        isFalse,
      );

      final ListeningStatsNotifier stats =
          container.read(listeningStatsProvider.notifier);
      for (int i = 0; i < 5; i++) {
        stats.markTrackCompleted(DajovFeaturedCatalog.showcase[i]);
      }

      final ListeningStats guestResult = container.read(listeningStatsProvider);
      expect(guestResult.totalPlays, 0);
      expect(guestResult.uniqueTracksCount, 0);
      expect(guestResult.hasEnoughDataForWrapped, isFalse);
    });
  });
}
