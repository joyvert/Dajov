import 'package:dajov/core/utils/duration_formatter.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/library/presentation/widgets/album_cover_card.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/search/domain/entities/search_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DurationFormatter', () {
    test('formats minutes, seconds and hours cleanly', () {
      expect(DurationFormatter.format(const Duration(seconds: -5)), '0:00');
      expect(DurationFormatter.format(const Duration(seconds: 9)), '0:09');
      expect(
        DurationFormatter.format(const Duration(minutes: 3, seconds: 42)),
        '3:42',
      );
      expect(
        DurationFormatter.format(
          const Duration(hours: 1, minutes: 4, seconds: 7),
        ),
        '1:04:07',
      );
    });
  });

  group('PlayerUiNotifier Audio/Video switch & queue', () {
    test('preserves exact position when toggling Audio <-> Video mode',
        () async {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      final PlayerUiNotifier notifier =
          container.read(playerUiProvider.notifier);

      const Duration targetTimestamp = Duration(minutes: 1, seconds: 27);
      notifier.seekTo(targetTimestamp);
      expect(container.read(playerUiProvider).position, targetTimestamp);
      expect(container.read(playerUiProvider).mode, PlaybackMode.audio);

      await notifier.togglePlaybackMode();
      expect(container.read(playerUiProvider).mode, PlaybackMode.video);
      expect(container.read(playerUiProvider).position, targetTimestamp);

      await notifier.togglePlaybackMode();
      expect(container.read(playerUiProvider).mode, PlaybackMode.audio);
      expect(container.read(playerUiProvider).position, targetTimestamp);
    });

    test('selectTrack updates current track and favorite toggle works',
        () async {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      final PlayerUiNotifier notifier =
          container.read(playerUiProvider.notifier);
      final DajovTrack secondTrack = DajovFeaturedCatalog.showcase[1];

      await notifier.selectTrack(secondTrack);
      expect(container.read(playerUiProvider).currentTrack, secondTrack);
      expect(container.read(playerUiProvider).isPlaying, isTrue);

      notifier.toggleFavorite(secondTrack.id);
      expect(container.read(playerUiProvider).isCurrentFavorite, isTrue);
    });
  });

  group('ResolvedMediaStreams', () {
    test('reports expiration and video availability accurately', () {
      final ResolvedMediaStreams valid = ResolvedMediaStreams(
        videoId: 'abc12345678',
        audioUrl: 'https://example.com/audio.webm',
        videoUrl: 'https://example.com/video.mp4',
        isVideoMuxed: false,
        videoQualityLabel: '1080p',
        expiresAt: DateTime.now().add(const Duration(minutes: 30)),
      );
      expect(valid.hasVideoStream, isTrue);
      expect(valid.isExpired, isFalse);

      final ResolvedMediaStreams expired = ResolvedMediaStreams(
        videoId: 'abc12345678',
        audioUrl: 'https://example.com/audio.webm',
        expiresAt: DateTime.now().subtract(const Duration(seconds: 5)),
      );
      expect(expired.hasVideoStream, isFalse);
      expect(expired.isExpired, isTrue);
    });
  });

  group('AlbumsNotifier custom album CRUD', () {
    test('creates, populates, removes tracks from, and deletes custom album',
        () async {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      final AlbumsNotifier notifier = container.read(albumsProvider.notifier);
      final DajovTrack first = DajovFeaturedCatalog.showcase[0];
      final DajovTrack second = DajovFeaturedCatalog.showcase[1];

      const String sampleDataUri =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
      final DajovAlbum created = await notifier.createAlbum(
        title: 'Noches Dajov',
        coverUrl: sampleDataUri,
        initialTracks: <DajovTrack>[first],
      );

      expect(created.isUserCreated, isTrue);
      expect(created.hasCustomCoverImage, isTrue);
      expect(created.effectiveCoverUrl, sampleDataUri);
      expect(AlbumCoverBytesCache.resolve(sampleDataUri), isNotNull);
      expect(container.read(albumsProvider).userAlbums.length, 1);

      final bool added = await notifier.addTrackToAlbum(
        albumId: created.id,
        track: second,
      );
      expect(added, isTrue);
      expect(
        container.read(albumsProvider).userAlbums.first.tracks.length,
        2,
      );

      await notifier.removeTrackFromAlbum(
        albumId: created.id,
        trackId: first.id,
      );
      expect(
        container.read(albumsProvider).userAlbums.first.tracks.length,
        1,
      );

      await notifier.deleteAlbum(created.id);
      expect(container.read(albumsProvider).userAlbums, isEmpty);
    });
  });
}
