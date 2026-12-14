import 'dart:ui';

import 'package:dajov/core/layout/adaptive_scaffold.dart';
import 'package:dajov/core/theme/dajov_theme.dart';
import 'package:dajov/features/home/presentation/screens/home_screen.dart';
import 'package:dajov/features/library/presentation/screens/library_screen.dart';
import 'package:dajov/features/listen_together/presentation/screens/rooms_screen.dart';
import 'package:dajov/features/search/presentation/screens/search_screen.dart';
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
      home: const AdaptiveScaffold(
        pages: <Widget>[
          HomeScreen(),
          SearchScreen(),
          LibraryScreen(),
          RoomsScreen(),
        ],
      ),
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
