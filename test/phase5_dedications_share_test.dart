import 'dart:typed_data';

import 'package:dajov/core/theme/ambient_palette_provider.dart';
import 'package:dajov/core/theme/dajov_theme.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/share_cards/data/services/share_card_exporter.dart';
import 'package:dajov/features/share_cards/domain/entities/share_card_config.dart';
import 'package:dajov/features/share_cards/presentation/widgets/visual_share_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  group('DedicationsNotifier CRUD & serialization', () {
    test('saves, serializes, and deletes a hidden dedication cleanly', () async {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      final DedicationsNotifier notifier =
          container.read(dedicationsProvider.notifier);

      const TrackDedication dedication = TrackDedication(
        trackId: 'custom-track-99',
        trackTitle: 'Midnight Cyan',
        trackArtist: 'Dajov Artist',
        message: 'Recuerdo de esta noche inolvidable.',
        recipientName: 'Joyver',
        specialDateLabel: '13 Dic 2026',
        imageUrl: 'https://example.com/photo.jpg',
        updatedAtMillis: 1700000000000,
      );

      final TrackDedication roundTrip =
          TrackDedication.fromJson(dedication.toJson());
      expect(roundTrip, dedication);

      await notifier.saveDedication(dedication);
      expect(container.read(dedicationsProvider)['custom-track-99'], dedication);

      await notifier.deleteDedication('custom-track-99');
      expect(container.read(dedicationsProvider)['custom-track-99'], isNull);
    });
  });

  group('VisualShareCard & RepaintBoundary PNG export', () {
    testWidgets('renders card cleanly and captures valid PNG bytes', (
      WidgetTester tester,
    ) async {
      final GlobalKey boundaryKey = GlobalKey();
      const DajovTrack track = DajovTrack(
        id: 'card-test-1',
        title: 'Cyan Horizon',
        artist: 'Kaelen Vance',
        album: 'Dajov Sessions',
        duration: Duration(minutes: 3, seconds: 20),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: DajovTheme.dark,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 340,
                child: VisualShareCard(
                  boundaryKey: boundaryKey,
                  track: track,
                  selectedLyrics: const <String>[
                    'Brilla el cian en la ciudad',
                    'Mientras suena en 120 FPS',
                  ],
                  palette: AmbientPalette.dajovDefault,
                  themePreset: ShareCardThemePreset.cyanDajov,
                  aspectRatio: ShareCardAspectRatio.post4x5,
                  dedicationNote: '13 Dic 2026',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Cyan Horizon'), findsOneWidget);
      expect(find.text('Kaelen Vance'), findsOneWidget);
      expect(find.text('Brilla el cian en la ciudad'), findsOneWidget);
      expect(find.text('DAJOV CARD'), findsOneWidget);

      final Uint8List? pngBytes = await tester.runAsync<Uint8List>(
        () => ShareCardExporter.capturePngBytes(boundaryKey, pixelRatio: 1.5),
      );

      expect(pngBytes, isNotNull);
      expect(pngBytes!.length, greaterThan(100));
      // Cabecera mágica estándar de PNG: 0x89 0x50 0x4E 0x47 (\x89PNG)
      expect(pngBytes.sublist(0, 4), <int>[137, 80, 78, 71]);
    });
  });
}
