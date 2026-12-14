import 'dart:ui';

import 'package:dajov/core/layout/adaptive_scaffold.dart';
import 'package:dajov/core/layout/widgets/dajov_brand_logo.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_theme.dart';
import 'package:dajov/features/home/presentation/screens/home_screen.dart';
import 'package:dajov/features/library/presentation/screens/library_screen.dart';
import 'package:dajov/features/listen_together/presentation/screens/rooms_screen.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/profile/presentation/screens/google_auth_gate_screen.dart';
import 'package:dajov/features/search/presentation/screens/search_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DajovApp extends StatelessWidget {
  const DajovApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dajov',
      debugShowCheckedModeBanner: false,
      theme: DajovTheme.dark,
      scrollBehavior: const DajovScrollBehavior(),
      home: const _DajovAuthGate(),
    );
  }
}

class _DajovAuthGate extends ConsumerWidget {
  const _DajovAuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthProfileState authState = ref.watch(authProfileProvider);

    if (authState.isFirebaseConfigured && !authState.hasResolvedInitialAuth) {
      return const Scaffold(
        backgroundColor: DajovColors.canvas,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DajovBrandLogo(size: 56, showWordmark: true),
              SizedBox(height: 24),
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: DajovColors.cyan,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (authState.isFirebaseConfigured && !authState.isSignedInToCloud) {
      return const GoogleAuthGateScreen();
    }

    return const AdaptiveScaffold(
      pages: <Widget>[
        HomeScreen(),
        SearchScreen(),
        LibraryScreen(),
        RoomsScreen(),
      ],
    );
  }
}

class DajovScrollBehavior extends MaterialScrollBehavior {
  const DajovScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
