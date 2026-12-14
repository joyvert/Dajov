import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/library/domain/entities/dajov_album.dart';
import 'package:dajov/features/library/presentation/providers/albums_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/screens/google_auth_gate_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

Future<DajovAlbum?> showCreateAlbumDialog(
  BuildContext context, {
  DajovTrack? preselectedTrack,
}) async {
  final bool allowed = await requireCloudSignIn(
    context,
    actionDescription:
        'Inicia sesión para crear y guardar tus álbumes en tu cuenta.',
  );
  if (!allowed || !context.mounted) return null;

  return showDialog<DajovAlbum>(
    context: context,
    builder: (BuildContext dialogContext) {
      return _CreateAlbumDialog(preselectedTrack: preselectedTrack);
    },
  );
}

class _AlbumColorPreset {
  const _AlbumColorPreset({
    required this.name,
    required this.accent,
    required this.dominant,
  });

  final String name;
  final int accent;
  final int dominant;
}

class _CreateAlbumDialog extends ConsumerStatefulWidget {
  const _CreateAlbumDialog({this.preselectedTrack});

  final DajovTrack? preselectedTrack;

  @override
  ConsumerState<_CreateAlbumDialog> createState() => _CreateAlbumDialogState();
}

class _CreateAlbumDialogState extends ConsumerState<_CreateAlbumDialog> {
  static const List<_AlbumColorPreset> _presets = <_AlbumColorPreset>[
    _AlbumColorPreset(
      name: 'Naranja Eléctrico',
      accent: 0xFFFF5E00,
      dominant: 0xFF1F0E06,
    ),
    _AlbumColorPreset(
      name: 'Esmeralda',
      accent: 0xFF2CE5A7,
      dominant: 0xFF0E2C26,
    ),
    _AlbumColorPreset(
      name: 'Índigo',
      accent: 0xFF7B8CDE,
      dominant: 0xFF1A203B,
    ),
    _AlbumColorPreset(
      name: 'Coral Neón',
      accent: 0xFFFF6B9D,
      dominant: 0xFF2E182B,
    ),
    _AlbumColorPreset(
      name: 'Ámbar',
      accent: 0xFFFFC857,
      dominant: 0xFF2E2412,
    ),
  ];

  /// Tamaño máximo (bytes) de la portada antes de re-escalarla localmente.
  static const int _maxCoverBytes = 380000;
  static const int _downscaleSide = 420;

  late final TextEditingController _titleController;
  final ImagePicker _imagePicker = ImagePicker();
  int _selectedPresetIndex = 0;
  final Set<String> _selectedTrackIds = <String>{};
  String? _validationError;
  Uint8List? _coverBytes;
  String? _coverDataUri;
  bool _isPickingCover = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    if (widget.preselectedTrack != null) {
      _selectedTrackIds.add(widget.preselectedTrack!.id);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  static String _guessMimeType(String fileName) {
    final String lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  static Future<Uint8List?> _downscaleToPng(Uint8List bytes, int maxSide) async {
    final ui.Codec codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: maxSide,
    );
    try {
      final ui.FrameInfo frame = await codec.getNextFrame();
      final ui.Image image = frame.image;
      try {
        final ByteData? data =
            await image.toByteData(format: ui.ImageByteFormat.png);
        return data?.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  Future<void> _pickCoverImage() async {
    if (_isPickingCover) return;
    setState(() => _isPickingCover = true);
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 85,
      );
      if (file == null) return;

      Uint8List bytes = await file.readAsBytes();
      String mimeType = file.mimeType ?? _guessMimeType(file.name);

      if (bytes.length > _maxCoverBytes) {
        final Uint8List? resized = await _downscaleToPng(bytes, _downscaleSide);
        if (resized != null && resized.length < bytes.length) {
          bytes = resized;
          mimeType = 'image/png';
        }
      }

      if (!mounted) return;
      setState(() {
        _coverBytes = bytes;
        _coverDataUri = 'data:$mimeType;base64,${base64Encode(bytes)}';
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: DajovColors.petrolElevated,
          content: Text(
            'No se pudo cargar la imagen seleccionada.',
            style: TextStyle(color: DajovColors.textPrimary),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isPickingCover = false);
    }
  }

  void _removeCoverImage() {
    setState(() {
      _coverBytes = null;
      _coverDataUri = null;
    });
  }

  Future<void> _submit(List<DajovTrack> availableTracks) async {
    if (_isSubmitting) return;
    final String title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _validationError = 'Escribe un nombre para tu álbum.');
      return;
    }

    setState(() => _isSubmitting = true);
    final _AlbumColorPreset preset = _presets[_selectedPresetIndex];
    final List<DajovTrack> chosenTracks = availableTracks
        .where((DajovTrack t) => _selectedTrackIds.contains(t.id))
        .toList(growable: false);

    final DajovAlbum created =
        await ref.read(albumsProvider.notifier).createAlbum(
              title: title,
              coverUrl: _coverDataUri,
              accentColorValue: preset.accent,
              dominantColorValue: preset.dominant,
              initialTracks: chosenTracks,
            );

    if (!mounted) return;
    Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    final List<DajovTrack> queue = ref.watch(
      playerUiProvider.select((PlayerUiState s) => s.queue),
    );
    final List<DajovTrack> availableTracks = <DajovTrack>[
      if (widget.preselectedTrack != null &&
          !queue.any((DajovTrack t) => t.id == widget.preselectedTrack!.id))
        widget.preselectedTrack!,
      ...queue,
    ];

    final _AlbumColorPreset activePreset = _presets[_selectedPresetIndex];
    final Color accent = Color(activePreset.accent);

    return AlertDialog(
      title: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.6)),
            ),
            child: Icon(Icons.library_add_rounded, color: accent, size: 20),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Text('Crear nuevo álbum')),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _CoverPickerRow(
                coverBytes: _coverBytes,
                accent: accent,
                dominant: Color(activePreset.dominant),
                isPicking: _isPickingCover,
                onPick: _pickCoverImage,
                onRemove: _coverBytes != null ? _removeCoverImage : null,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _titleController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(availableTracks),
                onChanged: (_) {
                  if (_validationError != null) {
                    setState(() => _validationError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: 'Nombre del álbum',
                  hintText: 'Ej. Noches de Código, Favoritas 2026...',
                  errorText: _validationError,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Color de acento',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: List<Widget>.generate(_presets.length, (int index) {
                  final _AlbumColorPreset preset = _presets[index];
                  final bool selected = index == _selectedPresetIndex;
                  return Tooltip(
                    message: preset.name,
                    child: InkWell(
                      onTap: () => setState(() => _selectedPresetIndex = index),
                      borderRadius: BorderRadius.circular(20),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(preset.accent),
                          border: Border.all(
                            color: selected
                                ? DajovColors.textPrimary
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: DajovColors.petrolDark,
                              )
                            : null,
                      ),
                    ),
                  );
                }),
              ),
              if (availableTracks.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                Text(
                  'Añadir pistas iniciales (${_selectedTrackIds.length})',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: availableTracks.length,
                    itemExtent: 62,
                    itemBuilder: (BuildContext context, int index) {
                      final DajovTrack track = availableTracks[index];
                      final bool checked = _selectedTrackIds.contains(track.id);
                      return _SelectableTrackRow(
                        track: track,
                        checked: checked,
                        onChanged: (bool value) {
                          setState(() {
                            if (value) {
                              _selectedTrackIds.add(track.id);
                            } else {
                              _selectedTrackIds.remove(track.id);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: DajovColors.cyan,
            foregroundColor: DajovColors.petrolDark,
          ),
          onPressed: _isSubmitting ? null : () => _submit(availableTracks),
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Crear álbum'),
        ),
      ],
    );
  }
}

class _CoverPickerRow extends StatelessWidget {
  const _CoverPickerRow({
    required this.coverBytes,
    required this.accent,
    required this.dominant,
    required this.isPicking,
    required this.onPick,
    required this.onRemove,
  });

  final Uint8List? coverBytes;
  final Color accent;
  final Color dominant;
  final bool isPicking;
  final VoidCallback onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    const double previewSize = 104;
    final Widget preview = coverBytes != null
        ? Image.memory(
            coverBytes!,
            width: previewSize,
            height: previewSize,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  dominant,
                  DajovColors.petrolDark,
                  accent.withValues(alpha: 0.45),
                ],
              ),
            ),
            child: Center(
              child: Icon(
                Icons.add_photo_alternate_rounded,
                size: 36,
                color: DajovColors.textPrimary.withValues(alpha: 0.85),
              ),
            ),
          );

    return Row(
      children: <Widget>[
        Tooltip(
          message: 'Elegir imagen de portada',
          child: InkWell(
            onTap: isPicking ? null : onPick,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: previewSize,
              height: previewSize,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: accent.withValues(alpha: 0.55)),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: accent.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    preview,
                    if (isPicking)
                      ColoredBox(
                        color: DajovColors.canvas.withValues(alpha: 0.6),
                        child: const Center(
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.6,
                              color: DajovColors.cyan,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Portada del álbum',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(
                coverBytes != null
                    ? 'Imagen lista. Puedes cambiarla o quitarla.'
                    : 'Sube una imagen de tu dispositivo (opcional).',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DajovColors.textSecondary,
                    ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  OutlinedButton.icon(
                    onPressed: isPicking ? null : onPick,
                    icon: Icon(
                      coverBytes != null
                          ? Icons.swap_horiz_rounded
                          : Icons.upload_rounded,
                      size: 18,
                    ),
                    label: Text(
                      coverBytes != null ? 'Cambiar' : 'Subir imagen',
                    ),
                  ),
                  if (onRemove != null)
                    TextButton.icon(
                      onPressed: onRemove,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Quitar'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SelectableTrackRow extends StatelessWidget {
  const _SelectableTrackRow({
    required this.track,
    required this.checked,
    required this.onChanged,
  });

  final DajovTrack track;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!checked),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: checked
              ? DajovColors.cyan.withValues(alpha: 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: <Widget>[
            TrackArtwork(track: track, size: 46, borderRadius: 9),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: checked
                              ? DajovColors.cyanBright
                              : DajovColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DajovColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            Checkbox(
              value: checked,
              activeColor: DajovColors.cyan,
              checkColor: DajovColors.petrolDark,
              onChanged: (bool? value) => onChanged(value ?? false),
            ),
          ],
        ),
      ),
    );
  }
}
