import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/features/player/data/engine/web_youtube_bridge.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Notificador ligero con el rectángulo global donde debe posicionarse el video
/// de YouTube en Web cuando `ExpandedPlayerSheet` está abierto en modo Video HD.
final ValueNotifier<Rect?> webVideoStageRectNotifier =
    ValueNotifier<Rect?>(null);

/// Sincroniza la posición del contenedor DOM `#dajov-yt-shell` (siempre 320x180
/// activo en segundo plano para Audio, o sobre el viewport 16:9 en Video HD)
/// sin desmontar nunca el IFrame ni perder el segundo exacto.
class WebYouTubePersistentOverlay extends ConsumerWidget {
  const WebYouTubePersistentOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!kIsWeb) return const SizedBox.shrink();

    final bool isExpanded = ref.watch(
      navigationProvider.select((NavigationState s) => s.isPlayerExpanded),
    );
    final PlaybackMode mode = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.mode),
    );
    final bool hasStream = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.hasActiveStream),
    );
    final bool hasOfficialVideo = ref.watch(
      playerUiProvider
          .select((PlayerUiState s) => s.currentTrack.hasOfficialVideo),
    );
    final bool isTopRoute = ModalRoute.of(context)?.isCurrent ?? true;
    final bool showVisibleVideo =
        isTopRoute && isExpanded && mode == PlaybackMode.video && hasStream;
    final bool showBackdrop = isExpanded && hasStream && hasOfficialVideo;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      WebYouTubeBridge.instance.setBackdropVisible(showBackdrop);
    });

    return ValueListenableBuilder<Rect?>(
      valueListenable: webVideoStageRectNotifier,
      builder: (BuildContext context, Rect? rect, Widget? _) {
        final bool visible = showVisibleVideo &&
            rect != null &&
            rect.width > 40 &&
            rect.height > 40;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          WebYouTubeBridge.instance.setStageRect(rect, visible: visible);
        });

        return const SizedBox.shrink();
      },
    );
  }
}
