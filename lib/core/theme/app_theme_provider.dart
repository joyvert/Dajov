import 'dart:async';

import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DajovThemePreset {
  electricOrange(
    id: 'electric_orange',
    label: 'Naranja Eléctrico',
    primary: Color(0xFFFF5E00),
    bright: Color(0xFFFF9248),
    deep: Color(0xFFD94400),
    highlight: Color(0xFF281F1B),
    glassBorder: Color(0x42FF5E00),
  ),
  neonPurple(
    id: 'neon_purple',
    label: 'Morado Neón',
    primary: Color(0xFF9D4EDD),
    bright: Color(0xFFC77DFF),
    deep: Color(0xFF7B2CBF),
    highlight: Color(0xFF22182D),
    glassBorder: Color(0x4D9D4EDD),
  ),
  vibrantPink(
    id: 'vibrant_pink',
    label: 'Rosado Vibrante',
    primary: Color(0xFFFF4D8D),
    bright: Color(0xFFFF85B3),
    deep: Color(0xFFD81B60),
    highlight: Color(0xFF2B1721),
    glassBorder: Color(0x4DFF4D8D),
  ),
  appleGreen(
    id: 'apple_green',
    label: 'Verde Manzana',
    primary: Color(0xFF7CE830),
    bright: Color(0xFFA8F568),
    deep: Color(0xFF58B818),
    highlight: Color(0xFF1B2816),
    glassBorder: Color(0x477CE830),
  ),
  skyBlue(
    id: 'sky_blue',
    label: 'Azul Cielo',
    primary: Color(0xFF28DAFA),
    bright: Color(0xFF7CEBFF),
    deep: Color(0xFF00A8CC),
    highlight: Color(0xFF132B2E),
    glassBorder: Color(0x4728DAFA),
  ),
  darkObsidian(
    id: 'dark_obsidian',
    label: 'Oscuro Sobrio',
    primary: Color(0xFF4A7C9B),
    bright: Color(0xFF78A7C4),
    deep: Color(0xFF2E5268),
    highlight: Color(0xFF151C22),
    glassBorder: Color(0x424A7C9B),
  );

  const DajovThemePreset({
    required this.id,
    required this.label,
    required this.primary,
    required this.bright,
    required this.deep,
    required this.highlight,
    required this.glassBorder,
  });

  final String id;
  final String label;
  final Color primary;
  final Color bright;
  final Color deep;
  final Color highlight;
  final Color glassBorder;

  static DajovThemePreset fromId(String? raw) {
    for (final DajovThemePreset preset in DajovThemePreset.values) {
      if (preset.id == raw) return preset;
    }
    return DajovThemePreset.electricOrange;
  }
}

class AppThemeNotifier extends Notifier<DajovThemePreset> {
  static const String _prefKey = 'dajov_theme_preset_v1';

  @override
  DajovThemePreset build() {
    unawaited(_loadSavedPreset());
    return DajovColors.activePreset;
  }

  Future<void> _loadSavedPreset() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? savedId = prefs.getString(_prefKey);
      if (!ref.mounted || savedId == null) return;
      final DajovThemePreset resolved = DajovThemePreset.fromId(savedId);
      DajovColors.applyPreset(resolved);
      state = resolved;
    } catch (_) {}
  }

  Future<void> selectPreset(DajovThemePreset preset) async {
    DajovColors.applyPreset(preset);
    state = preset;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, preset.id);
    } catch (_) {}
  }
}

final NotifierProvider<AppThemeNotifier, DajovThemePreset> appThemeProvider =
    NotifierProvider<AppThemeNotifier, DajovThemePreset>(
  AppThemeNotifier.new,
);
