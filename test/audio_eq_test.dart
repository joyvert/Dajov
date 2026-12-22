import 'package:dajov/features/player/domain/entities/dajov_eq_preset.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DajovAudioEqConfig & 5-band lavfi filter builder', () {
    test('defaults to Studio Clarity preset enabled with 5 valid bands', () {
      const DajovAudioEqConfig def = DajovAudioEqConfig();
      expect(def.enabled, isTrue);
      expect(def.preset, DajovEqPresetId.studioClarity);
      expect(def.effectiveBandsDb.length, 5);
      final String filter = def.toMpvLavfiFilter();
      expect(filter, startsWith('lavfi=['));
      expect(filter, contains('equalizer=f=60:t=q:w=1.1:g=1.80'));
      expect(filter, contains('equalizer=f=230:t=q:w=1.1:g=-1.20'));
      expect(filter, contains('equalizer=f=3600:t=q:w=1.1:g=1.60'));
      expect(filter, contains('equalizer=f=14000:t=q:w=0.9:g=1.80'));
    });

    test('returns empty filter when disabled or flat', () {
      const DajovAudioEqConfig disabled = DajovAudioEqConfig(enabled: false);
      expect(disabled.toMpvLavfiFilter(), isEmpty);

      final DajovAudioEqConfig flat = DajovAudioEqConfig(
        enabled: true,
        preset: DajovEqPresetId.flat,
        bandsDb: DajovEqPresetId.flat.gainsDb,
      );
      expect(flat.toMpvLavfiFilter(), isEmpty);
      expect(flat.softwareHeadroomMultiplier, 1.0);
    });

    test('applies protective software headroom trim on high bass boost', () {
      final DajovAudioEqConfig bass = DajovAudioEqConfig(
        enabled: true,
        preset: DajovEqPresetId.headphonesBass,
        bandsDb: DajovEqPresetId.headphonesBass.gainsDb,
      );
      expect(bass.maxPositiveBoostDb, 4.0);
      expect(bass.softwareHeadroomMultiplier, lessThan(0.90));
      expect(bass.softwareHeadroomMultiplier, greaterThanOrEqualTo(0.72));
    });

    test('PlayerUiNotifier switches presets and custom band gains cleanly',
        () async {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      final PlayerUiNotifier notifier =
          container.read(playerUiProvider.notifier);

      await notifier.selectEqPreset(DajovEqPresetId.headphonesBass);
      expect(
        container.read(playerUiProvider).eqConfig.preset,
        DajovEqPresetId.headphonesBass,
      );

      await notifier.setEqBandGain(0, 5.5);
      final DajovAudioEqConfig custom =
          container.read(playerUiProvider).eqConfig;
      expect(custom.preset, DajovEqPresetId.custom);
      expect(custom.effectiveBandsDb[0], 5.5);

      await notifier.setEqEnabled(false);
      expect(container.read(playerUiProvider).eqConfig.enabled, isFalse);
      expect(
        container.read(playerUiProvider).eqConfig.toMpvLavfiFilter(),
        isEmpty,
      );
    });

    test('High Volume Mode computes +5.8 dB target vs 100% baseline and toggles live',
        () async {
      const DajovAudioEqConfig studio = DajovAudioEqConfig();
      expect(studio.targetMpvMaxPercent(highVolumeMode: false), 100.0);
      expect(studio.targetMpvMaxPercent(highVolumeMode: true), 125.0);

      const DajovAudioEqConfig heavyBass = DajovAudioEqConfig(
        enabled: true,
        preset: DajovEqPresetId.custom,
        bandsDb: <double>[6.0, 0.0, 0.0, 0.0, 0.0],
      );
      expect(
        heavyBass.targetMpvMaxPercent(highVolumeMode: true),
        inInclusiveRange(119.0, 122.0),
      );

      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);
      final PlayerUiNotifier notifier =
          container.read(playerUiProvider.notifier);

      expect(container.read(playerUiProvider).highVolumeMode, isTrue);
      await notifier.setHighVolumeMode(false);
      expect(container.read(playerUiProvider).highVolumeMode, isFalse);
      await notifier.setHighVolumeMode(true);
      expect(container.read(playerUiProvider).highVolumeMode, isTrue);
    });
  });
}
