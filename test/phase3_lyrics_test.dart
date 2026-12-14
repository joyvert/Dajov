import 'package:dajov/core/theme/dajov_theme.dart';
import 'package:dajov/features/lyrics/data/parsers/lrc_parser.dart';
import 'package:dajov/features/lyrics/domain/entities/lyric_line.dart';
import 'package:dajov/features/lyrics/domain/repositories/lyrics_repository.dart';
import 'package:dajov/features/lyrics/presentation/providers/lyrics_provider.dart';
import 'package:dajov/features/lyrics/presentation/widgets/synced_lyrics_view.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeLyricsRepository implements LyricsRepository {
  _FakeLyricsRepository(this.sampleLyrics);

  final TrackLyrics sampleLyrics;

  @override
  Future<TrackLyrics?> fetchLyricsForTrack(
    DajovTrack track, {
    String? customQuery,
    bool forceRefresh = false,
  }) async {
    return sampleLyrics;
  }

  @override
  TrackLyrics? getCachedLyrics(String trackId) => sampleLyrics;
}

void main() {
  group('LrcParser', () {
    test('parses centiseconds, milliseconds, multi-tag lines, and offset', () {
      const String sample = '''
[ar:Cartoon]
[offset:500]
[00:10.25] Hold me close tonight
[00:15.500][01:02.00] We go on and on
[00:05.00] Intro line
''';

      final List<LyricLine> lines = LrcParser.parse(sample);
      expect(lines.length, 4);
      expect(lines[0].text, 'Intro line');
      expect(lines[0].timestamp, const Duration(milliseconds: 5500));
      expect(lines[1].text, 'Hold me close tonight');
      expect(lines[1].timestamp, const Duration(milliseconds: 10750));
      expect(lines[2].text, 'We go on and on');
      expect(lines[2].timestamp, const Duration(milliseconds: 16000));
      expect(lines[3].text, 'We go on and on');
      expect(lines[3].timestamp, const Duration(milliseconds: 62500));
    });
  });

  group('TrackTitleCleaner', () {
    test('cleans YouTube title noise and extracts Artist - Track', () {
      final CleanedTrackMetadata cleaned = TrackTitleCleaner.clean(
        rawTitle:
            'Cartoon - On & On (feat. Daniel Levi) [NCS Release] (Official Video)',
        rawArtist: 'NoCopyrightSounds',
      );
      expect(cleaned.artistName, 'Cartoon');
      expect(cleaned.trackName, 'On & On');
    });
  });

  group('TrackLyrics.activeLineIndexAt', () {
    test('locates exact active line in O(log n)', () {
      const TrackLyrics lyrics = TrackLyrics(
        trackId: 't1',
        lines: <LyricLine>[
          LyricLine(timestamp: Duration(seconds: 5), text: 'Line 1'),
          LyricLine(timestamp: Duration(seconds: 12), text: 'Line 2'),
          LyricLine(timestamp: Duration(seconds: 24), text: 'Line 3'),
        ],
      );

      expect(lyrics.activeLineIndexAt(const Duration(seconds: 2)), -1);
      expect(lyrics.activeLineIndexAt(const Duration(seconds: 5)), 0);
      expect(lyrics.activeLineIndexAt(const Duration(seconds: 11)), 0);
      expect(lyrics.activeLineIndexAt(const Duration(seconds: 12)), 1);
      expect(lyrics.activeLineIndexAt(const Duration(seconds: 50)), 2);
    });
  });

  group('SyncedLyricsView widget interaction', () {
    testWidgets('tapping a synced line seeks player to that exact timestamp', (
      WidgetTester tester,
    ) async {
      const TrackLyrics sample = TrackLyrics(
        trackId: 'yt-K4DyBUG242c',
        lines: <LyricLine>[
          LyricLine(timestamp: Duration(seconds: 8), text: 'Primera línea'),
          LyricLine(
            timestamp: Duration(seconds: 21),
            text: 'Segunda línea sincronizada',
          ),
          LyricLine(timestamp: Duration(seconds: 35), text: 'Tercera línea'),
        ],
      );

      final ProviderContainer container = ProviderContainer(
        overrides: [
          lyricsRepositoryProvider.overrideWithValue(
            _FakeLyricsRepository(sample),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: DajovTheme.dark,
            home: const Scaffold(
              body: SizedBox(
                width: 420,
                height: 640,
                child: SyncedLyricsView(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Karaoke • LRCLIB'), findsOneWidget);
      expect(find.text('Segunda línea sincronizada'), findsOneWidget);

      await tester.tap(find.text('Segunda línea sincronizada'));
      await tester.pumpAndSettle();

      expect(
        container.read(playerUiProvider).position,
        const Duration(seconds: 21),
      );
    });
  });
}
