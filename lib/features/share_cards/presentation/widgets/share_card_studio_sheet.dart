import 'dart:async';

import 'package:dajov/core/theme/ambient_palette_provider.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/lyrics/domain/entities/lyric_line.dart';
import 'package:dajov/features/lyrics/presentation/providers/lyrics_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/share_cards/data/services/share_card_exporter.dart';
import 'package:dajov/features/share_cards/domain/entities/share_card_config.dart';
import 'package:dajov/features/share_cards/presentation/widgets/visual_share_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showShareCardStudioSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return const FractionallySizedBox(
        heightFactor: 0.92,
        child: ShareCardStudioSheet(),
      );
    },
  );
}

class ShareCardStudioSheet extends ConsumerStatefulWidget {
  const ShareCardStudioSheet({super.key});

  @override
  ConsumerState<ShareCardStudioSheet> createState() =>
      _ShareCardStudioSheetState();
}

class _ShareCardStudioSheetState extends ConsumerState<ShareCardStudioSheet> {
  static const int _maxSelectedLines = 4;

  final GlobalKey _cardBoundaryKey = GlobalKey();
  late final TextEditingController _customQuoteController;

  ShareCardThemePreset _themePreset = ShareCardThemePreset.ambient;
  ShareCardAspectRatio _aspectRatio = ShareCardAspectRatio.post4x5;
  final List<int> _selectedIndices = <int>[];
  bool _includeDedication = false;
  bool _isExporting = false;
  bool _initializedDefaults = false;

  @override
  void initState() {
    super.initState();
    _customQuoteController = TextEditingController();
  }

  @override
  void dispose() {
    _customQuoteController.dispose();
    super.dispose();
  }

  List<String> _extractCandidateLines(LyricsState lyricsState) {
    final TrackLyrics? lyrics = lyricsState.lyrics;
    if (lyrics == null) return const <String>[];
    if (lyrics.isSynced) {
      return lyrics.lines
          .map((LyricLine l) => l.text.trim())
          .where((String s) => s.isNotEmpty)
          .toList(growable: false);
    }
    if (lyrics.hasPlainLyrics) {
      return lyrics.plainLyrics!
          .split(RegExp(r'\r?\n'))
          .map((String s) => s.trim())
          .where((String s) => s.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }

  void _seedDefaultSelection(
    List<String> candidateLines,
    LyricsState lyricsState,
    Duration position,
  ) {
    if (_initializedDefaults || candidateLines.isEmpty) return;
    _initializedDefaults = true;

    int startIndex = 0;
    final TrackLyrics? lyrics = lyricsState.lyrics;
    if (lyrics != null && lyrics.isSynced) {
      final int active = lyrics.activeLineIndexAt(position);
      if (active >= 0) {
        startIndex = active;
      }
    }

    final int endIndex = (startIndex + 2).clamp(0, candidateLines.length);
    for (int i = startIndex; i < endIndex; i++) {
      _selectedIndices.add(i);
    }
  }

  void _toggleLineIndex(int index) {
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
      } else {
        if (_selectedIndices.length >= _maxSelectedLines) {
          _selectedIndices.removeAt(0);
        }
        _selectedIndices.add(index);
        _selectedIndices.sort();
      }
    });
  }

  List<String> _resolveDisplayLines(List<String> candidateLines) {
    final String customText = _customQuoteController.text.trim();
    if (customText.isNotEmpty) {
      return customText
          .split(RegExp(r'\r?\n'))
          .map((String s) => s.trim())
          .where((String s) => s.isNotEmpty)
          .take(_maxSelectedLines)
          .toList(growable: false);
    }

    return _selectedIndices
        .where((int i) => i >= 0 && i < candidateLines.length)
        .map((int i) => candidateLines[i])
        .toList(growable: false);
  }

  Future<void> _exportAndShare(DajovTrack track) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final RenderObject? box = context.findRenderObject();
      final Rect? shareOrigin = box is RenderBox
          ? (box.localToGlobal(Offset.zero) & box.size)
          : null;

      await ShareCardExporter.shareCard(
        boundaryKey: _cardBoundaryKey,
        track: track,
        shareOrigin: shareOrigin,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: DajovColors.petrolElevated,
            content: Text(
              'No se pudo compartir la tarjeta: $error',
              style: const TextStyle(color: DajovColors.textPrimary),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _savePngLocally(DajovTrack track) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final ShareCardExportResult result = await ShareCardExporter.saveCardPng(
        boundaryKey: _cardBoundaryKey,
        track: track,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: DajovColors.petrolElevated,
            content: Text(
              'Tarjeta HD guardada en: ${result.filePath}',
              style: const TextStyle(color: DajovColors.textPrimary),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: DajovColors.petrolElevated,
            content: Text(
              'Error al guardar PNG: $error',
              style: const TextStyle(color: DajovColors.textPrimary),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final DajovTrack track = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.currentTrack),
    );
    final Duration position = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.position),
    );
    final AmbientPalette palette = ref.watch(ambientPaletteProvider);
    final LyricsState lyricsState = ref.watch(lyricsProvider);
    final TrackDedication? dedication = ref.watch(
      dedicationsProvider.select(
        (Map<String, TrackDedication> map) => map[track.id],
      ),
    );

    final List<String> candidateLines = _extractCandidateLines(lyricsState);
    _seedDefaultSelection(candidateLines, lyricsState, position);
    final List<String> displayLines = _resolveDisplayLines(candidateLines);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: DajovColors.canvas,
          border: Border(top: BorderSide(color: DajovColors.glassBorder)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: <Widget>[
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: DajovColors.textPrimary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 16, 10),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.auto_fix_high_rounded,
                      color: DajovColors.cyan,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Tarjeta visual HD',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            'Exporta portada HD y tu fragmento favorito en PNG 3×',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(color: DajovColors.hairlineBorder, height: 1),
              Expanded(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints box) {
                    final bool isWide = box.maxWidth >= 820;

                    final Widget previewCard = Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: _aspectRatio == ShareCardAspectRatio.story9x16
                              ? 265
                              : 330,
                          maxHeight: isWide ? 470 : 390,
                        ),
                        child: VisualShareCard(
                          boundaryKey: _cardBoundaryKey,
                          track: track,
                          selectedLyrics: displayLines,
                          palette: palette,
                          themePreset: _themePreset,
                          aspectRatio: _aspectRatio,
                          dedicationNote:
                              _includeDedication ? dedication?.message : null,
                        ),
                      ),
                    );

                    final Widget controlsColumn = _buildControls(
                      context: context,
                      track: track,
                      candidateLines: candidateLines,
                      dedication: dedication,
                    );

                    if (isWide) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Row(
                          children: <Widget>[
                            Expanded(flex: 5, child: previewCard),
                            const SizedBox(width: 28),
                            Expanded(
                              flex: 6,
                              child: SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                child: controlsColumn,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          previewCard,
                          const SizedBox(height: 22),
                          controlsColumn,
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControls({
    required BuildContext context,
    required DajovTrack track,
    required List<String> candidateLines,
    required TrackDedication? dedication,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Estilo visual', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ShareCardThemePreset.values.map((ShareCardThemePreset p) {
            return ChoiceChip(
              label: Text(p.label),
              selected: _themePreset == p,
              onSelected: (_) => setState(() => _themePreset = p),
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: 16),
        Text('Formato', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ShareCardAspectRatio.values.map((ShareCardAspectRatio r) {
            return ChoiceChip(
              label: Text(r.label),
              selected: _aspectRatio == r,
              onSelected: (_) => setState(() => _aspectRatio = r),
            );
          }).toList(growable: false),
        ),
        if (dedication != null) ...<Widget>[
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: DajovColors.cyan,
            value: _includeDedication,
            title: const Text('Incluir nota de dedicatoria'),
            subtitle: Text(
              dedication.message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onChanged: (bool value) =>
                setState(() => _includeDedication = value),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              'Fragmento de letra (${_selectedIndices.length}/$_maxSelectedLines)',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            if (_selectedIndices.isNotEmpty)
              TextButton(
                onPressed: () => setState(_selectedIndices.clear),
                child: const Text('Limpiar'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (candidateLines.isNotEmpty)
          DajovGlassContainer.panel(
            padding: const EdgeInsets.all(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 175),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: candidateLines.length,
                itemBuilder: (BuildContext context, int index) {
                  final bool isSelected = _selectedIndices.contains(index);
                  return InkWell(
                    onTap: () => _toggleLineIndex(index),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? DajovColors.cyan.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? DajovColors.cyan
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            isSelected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 16,
                            color: isSelected
                                ? DajovColors.cyanBright
                                : DajovColors.textMuted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              candidateLines[index],
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: isSelected
                                        ? DajovColors.textPrimary
                                        : DajovColors.textSecondary,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          )
        else
          Text(
            'Aún no hay letras cargadas para esta pista; puedes escribir una frase abajo.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _customQuoteController,
          maxLines: 2,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'O escribe tu propia frase (opcional)',
            hintText: 'Reemplaza el fragmento en la tarjeta...',
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: DajovColors.cyan,
                  foregroundColor: DajovColors.petrolDark,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _isExporting
                    ? null
                    : () => unawaited(_exportAndShare(track)),
                icon: _isExporting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: DajovColors.petrolDark,
                        ),
                      )
                    : const Icon(Icons.share_rounded, size: 18),
                label: const Text('Compartir PNG'),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: DajovColors.cyanBright,
                side: const BorderSide(color: DajovColors.cyan),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _isExporting
                  ? null
                  : () => unawaited(_savePngLocally(track)),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Guardar PNG'),
            ),
          ],
        ),
      ],
    );
  }
}
