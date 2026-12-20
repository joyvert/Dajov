import 'package:dajov/features/library/presentation/widgets/save_to_library_sheet.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Mantiene compatibilidad con los botones «Añadir a un álbum», mostrando la
/// nueva hoja desplegable estilo Spotify («Guardado en»).
Future<void> showAddToAlbumDialog(
  BuildContext context, {
  required DajovTrack track,
}) async {
  final ProviderContainer container =
      ProviderScope.containerOf(context, listen: false);
  return showSaveToLibrarySheetWithContainer(
    context,
    container: container,
    track: track,
  );
}
