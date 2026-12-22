import 'dart:async';

import 'package:dajov/app/navigation/app_destination.dart';
import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/constants/app_durations.dart';
import 'package:dajov/core/layout/widgets/desktop_now_playing_panel.dart';
import 'package:dajov/core/layout/widgets/desktop_player_bar.dart';
import 'package:dajov/core/layout/widgets/desktop_sidebar.dart';
import 'package:dajov/core/layout/widgets/expanded_player_sheet.dart';
import 'package:dajov/core/layout/widgets/mobile_bottom_nav.dart';
import 'package:dajov/core/layout/widgets/mobile_mini_player.dart';
import 'package:dajov/core/layout/widgets/web_youtube_persistent_overlay.dart';
import 'package:dajov/core/platform/android_background_bridge.dart';
import 'package:dajov/core/theme/ambient_palette_provider.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AdaptiveScaffold extends ConsumerStatefulWidget {
  const AdaptiveScaffold({
    super.key,
    required this.pages,
  });

  /// Páginas indexadas en el mismo orden que [AppDestination.values].
  final List<Widget> pages;

  @override
  ConsumerState<AdaptiveScaffold> createState() => _AdaptiveScaffoldState();
}

class _AdaptiveScaffoldState extends ConsumerState<AdaptiveScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _expandController;

  @override
  void initState() {
    super.initState();
    _expandController = AnimationController(
      vsync: this,
      duration: AppDurations.sheet,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_ensureAndroidMediaNotificationPermission());
    });
  }

  Future<void> _ensureAndroidMediaNotificationPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final bool alreadyEnabled =
        await AndroidBackgroundBridge.instance.areNotificationsEnabled();
    if (alreadyEnabled) return;

    final bool granted =
        await AndroidBackgroundBridge.instance.requestNotificationPermission();
    if (granted || !mounted) return;

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 7),
        behavior: SnackBarBehavior.floating,
        content: const Text(
          'Activa las notificaciones de Dajov para controlar la música desde la barra de notificaciones.',
        ),
        action: SnackBarAction(
          label: 'Activar',
          onPressed: () {
            unawaited(
              AndroidBackgroundBridge.instance.openNotificationSettings(),
            );
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _expandController.dispose();
    super.dispose();
  }

  void _syncExpandAnimation(bool shouldExpand) {
    if (shouldExpand &&
        _expandController.status != AnimationStatus.forward &&
        _expandController.value < 1.0) {
      _expandController.forward();
    } else if (!shouldExpand &&
        _expandController.status != AnimationStatus.reverse &&
        _expandController.value > 0.0) {
      _expandController.reverse();
    }
  }

  void _handleDragUpdate(DragUpdateDetails details, double viewportHeight) {
    if (viewportHeight <= 0) return;
    final double delta = -(details.primaryDelta ?? 0.0) / (viewportHeight * 0.72);
    _expandController.value = (_expandController.value + delta).clamp(0.0, 1.0);
  }

  void _handleDragEnd(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0.0;
    final bool shouldOpen;
    if (velocity < -360) {
      shouldOpen = true;
    } else if (velocity > 360) {
      shouldOpen = false;
    } else {
      shouldOpen = _expandController.value >= 0.45;
    }

    ref.read(navigationProvider.notifier).setPlayerExpanded(shouldOpen);
    if (shouldOpen) {
      _expandController.forward();
    } else {
      _expandController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      navigationProvider.select((NavigationState s) => s.isPlayerExpanded),
      (_, bool isExpanded) => _syncExpandAnimation(isExpanded),
    );

    final NavigationState navState = ref.watch(navigationProvider);
    final Widget activeContent = IndexedStack(
      index: navState.destination.index,
      children: widget.pages,
    );

    final bool isAndroidNative =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    return PopScope(
      canPop: !navState.isPlayerExpanded && !isAndroidNative,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if (navState.isPlayerExpanded) {
          ref.read(navigationProvider.notifier).setPlayerExpanded(false);
          return;
        }
        if (isAndroidNative) {
          unawaited(AndroidBackgroundBridge.instance.moveToBackground());
        }
      },
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final LayoutMode mode =
              AppBreakpoints.fromWidth(constraints.maxWidth);

          if (mode == LayoutMode.mobile) {
            return _MobileShell(
              content: activeContent,
              expandController: _expandController,
              viewportHeight: constraints.maxHeight,
              onOpenPlayer: () =>
                  ref.read(navigationProvider.notifier).setPlayerExpanded(true),
              onClosePlayer: () => ref
                  .read(navigationProvider.notifier)
                  .setPlayerExpanded(false),
              onDragUpdate: (DragUpdateDetails d) =>
                  _handleDragUpdate(d, constraints.maxHeight),
              onDragEnd: _handleDragEnd,
            );
          }

          final bool isCompactSidebar = mode == LayoutMode.tablet ||
              constraints.maxWidth < 1100 ||
              navState.isSidebarCompact;
          final bool showNowPlayingPanel =
              constraints.maxWidth >= 1260 && navState.isNowPlayingPanelOpen;

          return _DesktopShell(
            content: activeContent,
            isCompactSidebar: isCompactSidebar,
            showNowPlayingPanel: showNowPlayingPanel,
            expandController: _expandController,
            onClosePlayer: () =>
                ref.read(navigationProvider.notifier).setPlayerExpanded(false),
          );
        },
      ),
    );
  }
}

class _DesktopShell extends StatelessWidget {
  const _DesktopShell({
    required this.content,
    required this.isCompactSidebar,
    required this.showNowPlayingPanel,
    required this.expandController,
    required this.onClosePlayer,
  });

  final Widget content;
  final bool isCompactSidebar;
  final bool showNowPlayingPanel;
  final AnimationController expandController;
  final VoidCallback onClosePlayer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DajovColors.canvas,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AnimatedBuilder(
            animation: expandController,
            builder: (BuildContext context, Widget? shellChild) {
              if (expandController.value >= 0.995) {
                return const SizedBox.shrink();
              }
              return Opacity(
                opacity: (1.0 - expandController.value).clamp(0.0, 1.0),
                child: shellChild,
              );
            },
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                const AmbientBackdrop(intensity: 0.78),
                Column(
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          DesktopSidebar(isCompact: isCompactSidebar),
                          Expanded(
                            child: SafeArea(
                              left: false,
                              right: !showNowPlayingPanel,
                              bottom: false,
                              child: content,
                            ),
                          ),
                          if (showNowPlayingPanel)
                            const DesktopNowPlayingPanel(),
                        ],
                      ),
                    ),
                    const DesktopPlayerBar(),
                  ],
                ),
              ],
            ),
          ),
          AnimatedBuilder(
            animation: expandController,
            builder: (BuildContext context, Widget? child) {
              if (expandController.value == 0.0) {
                return const SizedBox.shrink();
              }
              final double curved =
                  AppDurations.curveEmphasized.transform(expandController.value);
              return FractionalTranslation(
                translation: Offset(0, 1.0 - curved),
                child: Opacity(
                  opacity: curved.clamp(0.0, 1.0),
                  child: child,
                ),
              );
            },
            child: ExpandedPlayerSheet(onCollapse: onClosePlayer),
          ),
          const WebYouTubePersistentOverlay(),
        ],
      ),
    );
  }
}

class _MobileShell extends StatelessWidget {
  const _MobileShell({
    required this.content,
    required this.expandController,
    required this.viewportHeight,
    required this.onOpenPlayer,
    required this.onClosePlayer,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final Widget content;
  final AnimationController expandController;
  final double viewportHeight;
  final VoidCallback onOpenPlayer;
  final VoidCallback onClosePlayer;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final double safeBottom = MediaQuery.paddingOf(context).bottom;
    final double bottomClearance = AppBreakpoints.mobileBottomNavHeight +
        AppBreakpoints.mobileMiniPlayerHeight +
        safeBottom +
        18;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AnimatedBuilder(
            animation: expandController,
            builder: (BuildContext context, Widget? shellChild) {
              if (expandController.value >= 0.995) {
                return const SizedBox.shrink();
              }
              return Opacity(
                opacity: (1.0 - expandController.value).clamp(0.0, 1.0),
                child: shellChild,
              );
            },
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                const AmbientBackdrop(intensity: 0.85),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: bottomClearance),
                    child: content,
                  ),
                ),
              ],
            ),
          ),
          AnimatedBuilder(
            animation: expandController,
            builder: (BuildContext context, Widget? _) {
              final double t = expandController.value;
              final double navSlide = (t * 1.4).clamp(0.0, 1.0);
              final double miniFade = (1.0 - (t * 2.8)).clamp(0.0, 1.0);
              final double sheetProgress =
                  AppDurations.curveEmphasized.transform(t);

              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (miniFade > 0.01)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: AppBreakpoints.mobileBottomNavHeight +
                          safeBottom +
                          8 +
                          (t * 24),
                      child: Opacity(
                        opacity: miniFade,
                        child: MobileMiniPlayer(
                          onTap: onOpenPlayer,
                          onVerticalDragUpdate: onDragUpdate,
                          onVerticalDragEnd: onDragEnd,
                        ),
                      ),
                    ),
                  if (navSlide < 0.99)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: FractionalTranslation(
                        translation: Offset(0, navSlide),
                        child: const MobileBottomNav(),
                      ),
                    ),
                  if (t > 0.0)
                    FractionalTranslation(
                      translation: Offset(0, 1.0 - sheetProgress),
                      child: ExpandedPlayerSheet(
                        onCollapse: onClosePlayer,
                        onVerticalDragUpdate: onDragUpdate,
                        onVerticalDragEnd: onDragEnd,
                      ),
                    ),
                ],
              );
            },
          ),
          const WebYouTubePersistentOverlay(),
        ],
      ),
    );
  }
}
