import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/features/dedications/domain/entities/track_dedication.dart';
import 'package:dajov/features/dedications/presentation/providers/dedications_provider.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dajov/features/profile/presentation/screens/google_auth_gate_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showDedicationViewerSheet(
  BuildContext context, {
  required DajovTrack track,
  required TrackDedication dedication,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return _DedicationViewerSheet(
        track: track,
        dedication: dedication,
      );
    },
  );
}

Future<TrackDedication?> showDedicationEditorSheet(
  BuildContext context, {
  required DajovTrack track,
  TrackDedication? existing,
}) async {
  final bool allowed = await requireCloudSignIn(
    context,
    actionDescription:
        'Inicia sesión para guardar dedicatorias ocultas en tus canciones.',
  );
  if (!allowed || !context.mounted) return null;

  return showModalBottomSheet<TrackDedication>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      return _DedicationEditorSheet(
        track: track,
        existing: existing,
      );
    },
  );
}

class _DedicationViewerSheet extends ConsumerWidget {
  const _DedicationViewerSheet({
    required this.track,
    required this.dedication,
  });

  final DajovTrack track;
  final TrackDedication dedication;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: DajovColors.petrolDark,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(track.dominantColorValue).withValues(alpha: 0.92),
              DajovColors.petrolDark,
              DajovColors.canvas,
            ],
          ),
          border: const Border(
            top: BorderSide(color: DajovColors.cyan, width: 1.2),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: DajovColors.textPrimary.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: DajovColors.cyanGlowGradient,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: DajovColors.petrolDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Dedicatoria oculta',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${track.title} • ${track.artist}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: DajovColors.cyanBright),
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
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (dedication.recipientName != null &&
                        dedication.recipientName!.trim().isNotEmpty)
                      _MetaBadge(
                        icon: Icons.favorite_rounded,
                        label: 'Para: ${dedication.recipientName!.trim()}',
                      ),
                    if (dedication.specialDateLabel != null &&
                        dedication.specialDateLabel!.trim().isNotEmpty)
                      _MetaBadge(
                        icon: Icons.calendar_today_rounded,
                        label: dedication.specialDateLabel!.trim(),
                      ),
                  ],
                ),
                if (dedication.hasImage) ...<Widget>[
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      height: 180,
                      width: double.infinity,
                      child: CachedNetworkImage(
                        imageUrl: dedication.imageUrl!.trim(),
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          color: DajovColors.petrolElevated,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.broken_image_outlined,
                            color: DajovColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                DajovGlassContainer.panel(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    '“${dedication.message}”',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: DajovColors.textPrimary,
                          height: 1.55,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: DajovColors.cyanBright,
                          side: const BorderSide(color: DajovColors.cyan),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          unawaited(
                            showDedicationEditorSheet(
                              context,
                              track: track,
                              existing: dedication,
                            ),
                          );
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Editar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DajovColors.error,
                        side: BorderSide(
                          color: DajovColors.error.withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () async {
                        await ref
                            .read(dedicationsProvider.notifier)
                            .deleteDedication(track.id);
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Eliminar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DedicationEditorSheet extends ConsumerStatefulWidget {
  const _DedicationEditorSheet({
    required this.track,
    this.existing,
  });

  final DajovTrack track;
  final TrackDedication? existing;

  @override
  ConsumerState<_DedicationEditorSheet> createState() =>
      _DedicationEditorSheetState();
}

class _DedicationEditorSheetState
    extends ConsumerState<_DedicationEditorSheet> {
  late final TextEditingController _recipientController;
  late final TextEditingController _messageController;
  late final TextEditingController _dateController;
  late final TextEditingController _imageUrlController;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _recipientController = TextEditingController(
      text: widget.existing?.recipientName ?? '',
    );
    _messageController = TextEditingController(
      text: widget.existing?.message ?? '',
    );
    _dateController = TextEditingController(
      text: widget.existing?.specialDateLabel ?? _formatToday(),
    );
    _imageUrlController = TextEditingController(
      text: widget.existing?.imageUrl ?? '',
    );
  }

  @override
  void dispose() {
    _recipientController.dispose();
    _messageController.dispose();
    _dateController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }

  String _formatToday() {
    final DateTime now = DateTime.now();
    const List<String> months = <String>[
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    return '${now.day} ${months[now.month - 1]} ${now.year}';
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(1990),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    const List<String> months = <String>[
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    setState(() {
      _dateController.text =
          '${picked.day} ${months[picked.month - 1]} ${picked.year}';
    });
  }

  Future<void> _save() async {
    final String message = _messageController.text.trim();
    if (message.isEmpty) {
      setState(
        () => _validationError = 'Escribe el mensaje de tu dedicatoria.',
      );
      return;
    }

    final TrackDedication dedication = TrackDedication(
      trackId: widget.track.id,
      trackTitle: widget.track.title,
      trackArtist: widget.track.artist,
      message: message,
      recipientName: _recipientController.text.trim().isEmpty
          ? null
          : _recipientController.text.trim(),
      specialDateLabel: _dateController.text.trim().isEmpty
          ? null
          : _dateController.text.trim(),
      imageUrl: _imageUrlController.text.trim().isEmpty
          ? null
          : _imageUrlController.text.trim(),
      updatedAtMillis: DateTime.now().millisecondsSinceEpoch,
    );

    await ref.read(dedicationsProvider.notifier).saveDedication(dedication);
    if (!mounted) return;
    Navigator.of(context).pop(dedication);
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: DajovColors.petrolDark,
            border: Border(top: BorderSide(color: DajovColors.glassBorder)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: DajovColors.textPrimary.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.existing == null
                        ? 'Adjuntar dedicatoria oculta'
                        : 'Editar dedicatoria',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.track.title} • ${widget.track.artist}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: DajovColors.cyanBright),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _messageController,
                    maxLines: 3,
                    onChanged: (_) {
                      if (_validationError != null) {
                        setState(() => _validationError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Nota personal',
                      hintText:
                          'Escribe el recuerdo o mensaje oculto para esta canción...',
                      errorText: _validationError,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _recipientController,
                          decoration: const InputDecoration(
                            labelText: 'Para (opcional)',
                            prefixIcon: Icon(Icons.favorite_outline_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _dateController,
                          readOnly: true,
                          onTap: () => unawaited(_pickDate()),
                          decoration: const InputDecoration(
                            labelText: 'Fecha especial',
                            prefixIcon: Icon(Icons.calendar_today_rounded),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _imageUrlController,
                    decoration: const InputDecoration(
                      labelText: 'URL de imagen recuerdo (opcional)',
                      hintText: 'https://...',
                      prefixIcon: Icon(Icons.image_outlined),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: DajovColors.cyan,
                      foregroundColor: DajovColors.petrolDark,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => unawaited(_save()),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Guardar dedicatoria'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: DajovColors.petrolElevated.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DajovColors.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: DajovColors.cyanBright),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: DajovColors.textPrimary,
                ),
          ),
        ],
      ),
    );
  }
}
