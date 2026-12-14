import 'dart:async';

import 'package:dajov/features/dedications/data/datasources/dedications_storage.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<DedicationsLocalStorage> dedicationsLocalStorageProvider =
    Provider<DedicationsLocalStorage>((Ref ref) => DedicationsLocalStorage());

final Provider<FirestoreDedicationsDatasource>
    firestoreDedicationsDatasourceProvider =
    Provider<FirestoreDedicationsDatasource>(
  (Ref ref) => FirestoreDedicationsDatasource(),
);

class DedicationsNotifier extends Notifier<Map<String, TrackDedication>> {
  final Set<String> _mutatedTrackIds = <String>{};

  @override
  Map<String, TrackDedication> build() {
    unawaited(_hydrate());
    return _seedInitialShowcaseDedications();
  }

  Map<String, TrackDedication> _seedInitialShowcaseDedications() {
    final Map<String, TrackDedication> seeded = <String, TrackDedication>{};
    for (final DajovTrack track in DajovFeaturedCatalog.showcase) {
      if (track.hasDedication &&
          track.dedicationPreview != null &&
          track.dedicationPreview!.trim().isNotEmpty) {
        seeded[track.id] = TrackDedication(
          trackId: track.id,
          trackTitle: track.title,
          trackArtist: track.artist,
          message: track.dedicationPreview!,
          recipientName: 'Recuerdo especial',
          specialDateLabel: '13 Dic 2026',
          updatedAtMillis: 0,
        );
      }
    }
    return Map<String, TrackDedication>.unmodifiable(seeded);
  }

  Future<void> _hydrate() async {
    final Map<String, TrackDedication> stored =
        await ref.read(dedicationsLocalStorageProvider).loadAll();
    if (!ref.mounted) return;

    final Map<String, TrackDedication> merged =
        Map<String, TrackDedication>.from(state);
    stored.forEach((String trackId, TrackDedication value) {
      if (!_mutatedTrackIds.contains(trackId)) {
        merged[trackId] = value;
      }
    });

    final AuthProfileState auth = ref.read(authProfileProvider);
    if (auth.isSignedInToCloud) {
      try {
        final Map<String, TrackDedication> remote = await ref
            .read(firestoreDedicationsDatasourceProvider)
            .fetchAll(auth.profile.uid);
        if (!ref.mounted) return;
        remote.forEach((String trackId, TrackDedication value) {
          if (!_mutatedTrackIds.contains(trackId)) {
            merged[trackId] = value;
          }
        });
      } catch (_) {
        // Conservar dedicatorias locales si falla red.
      }
    }

    state = Map<String, TrackDedication>.unmodifiable(merged);
  }

  Future<void> saveDedication(TrackDedication dedication) async {
    _mutatedTrackIds.add(dedication.trackId);
    final Map<String, TrackDedication> updated =
        Map<String, TrackDedication>.from(state)
          ..[dedication.trackId] = dedication;

    state = Map<String, TrackDedication>.unmodifiable(updated);
    await ref.read(dedicationsLocalStorageProvider).saveAll(updated);

    final AuthProfileState auth = ref.read(authProfileProvider);
    if (auth.isSignedInToCloud) {
      unawaited(
        ref
            .read(firestoreDedicationsDatasourceProvider)
            .upsert(uid: auth.profile.uid, dedication: dedication)
            .catchError((Object _) {}),
      );
    }
  }

  Future<void> deleteDedication(String trackId) async {
    _mutatedTrackIds.add(trackId);
    final Map<String, TrackDedication> updated =
        Map<String, TrackDedication>.from(state)..remove(trackId);

    state = Map<String, TrackDedication>.unmodifiable(updated);
    await ref.read(dedicationsLocalStorageProvider).saveAll(updated);

    final AuthProfileState auth = ref.read(authProfileProvider);
    if (auth.isSignedInToCloud) {
      unawaited(
        ref
            .read(firestoreDedicationsDatasourceProvider)
            .delete(uid: auth.profile.uid, trackId: trackId)
            .catchError((Object _) {}),
      );
    }
  }
}

final NotifierProvider<DedicationsNotifier, Map<String, TrackDedication>>
    dedicationsProvider =
    NotifierProvider<DedicationsNotifier, Map<String, TrackDedication>>(
  DedicationsNotifier.new,
);
