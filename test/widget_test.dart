import 'dart:ui';

import 'package:dajov/app/dajov_app.dart';
import 'package:dajov/core/layout/widgets/desktop_now_playing_panel.dart';
import 'package:dajov/core/layout/widgets/desktop_player_bar.dart';
import 'package:dajov/core/layout/widgets/desktop_sidebar.dart';
import 'package:dajov/core/layout/widgets/mobile_bottom_nav.dart';
import 'package:dajov/core/layout/widgets/mobile_mini_player.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DajovApp adapts cleanly across Desktop, Tablet and Mobile', (
    WidgetTester tester,
  ) async {
    // 1. Desktop (1366x768) -> Sidebar + Home carousels + Right Now Playing panel
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: DajovApp(),
      ),
    );
    await tester.pump();

    expect(find.byType(DesktopSidebar), findsOneWidget);
    expect(find.byType(DesktopPlayerBar), findsOneWidget);
    expect(find.byType(DesktopNowPlayingPanel), findsOneWidget);
    expect(find.text('DAJOV'), findsOneWidget);
    expect(find.text('Tus mixes más escuchados'), findsOneWidget);

    // 2. Tablet (800x600) -> Compact sidebar, right panel auto-hidden
    tester.view.physicalSize = const Size(800, 600);
    await tester.pump();

    expect(find.byType(DesktopSidebar), findsOneWidget);
    expect(find.byType(DesktopPlayerBar), findsOneWidget);
    expect(find.byType(DesktopNowPlayingPanel), findsNothing);

    // 3. Mobile (390x844) -> Bottom nav + mini player
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();

    expect(find.byType(MobileBottomNav), findsOneWidget);
    expect(find.byType(MobileMiniPlayer), findsOneWidget);
    expect(find.text('DAJOV'), findsOneWidget);
  });
}
