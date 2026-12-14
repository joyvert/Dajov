import 'package:material_ui/material_ui.dart';

enum AppDestination {
  home(
    label: 'Inicio',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  search(
    label: 'Buscar',
    icon: Icons.search_rounded,
    selectedIcon: Icons.manage_search_rounded,
  ),
  library(
    label: 'Biblioteca',
    icon: Icons.library_music_outlined,
    selectedIcon: Icons.library_music_rounded,
  ),
  rooms(
    label: 'Escuchar Juntos',
    icon: Icons.group_outlined,
    selectedIcon: Icons.group_rounded,
  );

  const AppDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
