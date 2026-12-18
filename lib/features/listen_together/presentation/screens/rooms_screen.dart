import 'dart:async';

import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/layout/widgets/track_artwork.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/core/utils/duration_formatter.dart';
import 'package:dajov/features/listen_together/domain/entities/listen_room_models.dart';
import 'package:dajov/features/listen_together/presentation/providers/listen_together_provider.dart';
import 'package:dajov/features/listen_together/presentation/widgets/floating_reactions_overlay.dart';
import 'package:dajov/features/player/presentation/providers/player_ui_provider.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/profile/presentation/screens/google_auth_gate_screen.dart';
import 'package:dajov/features/profile/presentation/widgets/profile_auth_sheet.dart';
import 'package:dajov/features/profile/presentation/widgets/user_profile_avatar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class RoomsScreen extends ConsumerStatefulWidget {
  const RoomsScreen({super.key});

  @override
  ConsumerState<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends ConsumerState<RoomsScreen> {
  static const List<String> _reactionEmojis = <String>[
    '❤️‍🔥',
    '😍',
    '🥹',
    '🎧',
    '💃',
    '🪩',
    '🙌',
    '⚡',
  ];

  late final TextEditingController _roomCodeController;

  @override
  void initState() {
    super.initState();
    _roomCodeController = TextEditingController();
  }

  @override
  void dispose() {
    _roomCodeController.dispose();
    super.dispose();
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: DajovColors.petrolElevated,
        content: Text(
          'Código "$code" copiado al portapapeles.',
          style: const TextStyle(color: DajovColors.textPrimary),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ListenTogetherState roomState = ref.watch(listenTogetherProvider);
    final AuthProfileState authState = ref.watch(authProfileProvider);

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isMobile =
                constraints.maxWidth < AppBreakpoints.mobileMaxWidth;

            return ListView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                isMobile ? 16 : 28,
                isMobile ? 16 : 24,
                isMobile ? 16 : 28,
                28,
              ),
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Escuchar Juntos',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Salas en tiempo real sincronizadas con Firebase Realtime Database y reacciones flotantes.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _AccountSyncPill(
                      authState: authState,
                      onTap: () => unawaited(showProfileAuthSheet(context)),
                    ),
                  ],
                ),
                if (roomState.errorMessage != null) ...<Widget>[
                  const SizedBox(height: 14),
                  DajovGlassContainer(
                    style: GlassStyle(
                      blurSigma: 14,
                      tintColor: DajovColors.error.withValues(alpha: 0.16),
                      borderColor: DajovColors.error.withValues(alpha: 0.45),
                      borderRadius: const BorderRadius.all(Radius.circular(14)),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: DajovColors.error,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            roomState.errorMessage!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: DajovColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                if (roomState.isInRoom)
                  _ActiveRoomDashboard(
                    room: roomState.activeRoom!,
                    isHost: roomState.isHost,
                    isCloud: roomState.isRealtimeCloud,
                    reactionEmojis: _reactionEmojis,
                    onCopyCode: () => _copyCode(roomState.activeRoom!.code),
                    onLeave: () => unawaited(
                      ref.read(listenTogetherProvider.notifier).leaveRoom(),
                    ),
                    onReact: (String emoji) => unawaited(
                      ref
                          .read(listenTogetherProvider.notifier)
                          .sendReaction(emoji),
                    ),
                  )
                else
                  _RoomLobbyCards(
                    codeController: _roomCodeController,
                    isConnecting: roomState.isConnecting,
                    isCloud: roomState.isRealtimeCloud,
                    onCreateRoom: () => unawaited(() async {
                      final bool allowed = await requireCloudSignIn(
                        context,
                        actionDescription:
                            'Inicia sesión para crear una sala «Escuchar Juntos».',
                      );
                      if (allowed) {
                        await ref
                            .read(listenTogetherProvider.notifier)
                            .createRoom();
                      }
                    }()),
                    onJoinRoom: () => unawaited(() async {
                      final bool allowed = await requireCloudSignIn(
                        context,
                        actionDescription:
                            'Inicia sesión para unirte a una sala «Escuchar Juntos».',
                      );
                      if (allowed) {
                        await ref
                            .read(listenTogetherProvider.notifier)
                            .joinRoom(_roomCodeController.text);
                      }
                    }()),
                  ),
              ],
            );
          },
        ),
        const FloatingReactionsOverlay(),
      ],
    );
  }
}

class _AccountSyncPill extends StatelessWidget {
  const _AccountSyncPill({
    required this.authState,
    required this.onTap,
  });

  final AuthProfileState authState;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isCloud = authState.isSignedInToCloud;
    return Tooltip(
      message: 'Cuenta y sincronización Firebase (${authState.profile.email})',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: DajovGlassContainer.pill(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCloud ? DajovColors.success : DajovColors.cyan,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                authState.profile.displayName,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: DajovColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomLobbyCards extends StatelessWidget {
  const _RoomLobbyCards({
    required this.codeController,
    required this.isConnecting,
    required this.isCloud,
    required this.onCreateRoom,
    required this.onJoinRoom,
  });

  final TextEditingController codeController;
  final bool isConnecting;
  final bool isCloud;
  final VoidCallback onCreateRoom;
  final VoidCallback onJoinRoom;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: DajovGlassContainer.panel(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            gradient: DajovColors.cyanGlowGradient,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.podcasts_rounded,
                            color: DajovColors.petrolDark,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: DajovColors.petrolDark,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: DajovColors.glassBorder),
                          ),
                          child: Text(
                            isCloud ? 'RTDB En Vivo' : 'Modo Local',
                            style:
                                Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: isCloud
                                          ? DajovColors.success
                                          : DajovColors.cyanBright,
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Crear sala en vivo',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Genera un código instantáneo para sincronizar play, pausa, seek, switch Audio/Video y reacciones.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: DajovColors.cyan,
                        foregroundColor: DajovColors.petrolDark,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: isConnecting ? null : onCreateRoom,
                      icon: isConnecting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: DajovColors.petrolDark,
                              ),
                            )
                          : const Icon(Icons.bolt_rounded),
                      label: const Text('Iniciar nueva sala'),
                    ),
                  ],
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: DajovGlassContainer.panel(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: DajovColors.petrolElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: DajovColors.glassBorder),
                      ),
                      child: const Icon(
                        Icons.vpn_key_outlined,
                        color: DajovColors.cyanBright,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Unirse con código',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Introduce el código de invitación (ej. DAJOV-842K) para sincronizarte al segundo exacto.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: codeController,
                            textCapitalization: TextCapitalization.characters,
                            onSubmitted: (_) => onJoinRoom(),
                            decoration: const InputDecoration(
                              hintText: 'Ej. DAJOV-842K',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: DajovColors.cyanBright,
                            side: const BorderSide(color: DajovColors.cyan),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 15,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: isConnecting ? null : onJoinRoom,
                          child: const Text('Entrar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ActiveRoomDashboard extends ConsumerWidget {
  const _ActiveRoomDashboard({
    required this.room,
    required this.isHost,
    required this.isCloud,
    required this.reactionEmojis,
    required this.onCopyCode,
    required this.onLeave,
    required this.onReact,
  });

  final ListenRoom room;
  final bool isHost;
  final bool isCloud;
  final List<String> reactionEmojis;
  final VoidCallback onCopyCode;
  final VoidCallback onLeave;
  final ValueChanged<String> onReact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlayerUiState playerState = ref.watch(playerUiProvider);
    final PlayerUiNotifier playerNotifier = ref.read(playerUiProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Cabecera de sala con código copiable
        DajovGlassContainer.panel(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: DajovColors.cyan,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: DajovColors.cyan.withValues(alpha: 0.7),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'SALA ACTIVA • ${isHost ? 'ANFITRIÓN' : 'INVITADO'}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: DajovColors.cyanBright,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            room.code,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(letterSpacing: 1.6),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Copiar código',
                            visualDensity: VisualDensity.compact,
                            onPressed: onCopyCode,
                            icon: const Icon(
                              Icons.copy_rounded,
                              size: 18,
                              color: DajovColors.cyan,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: DajovColors.petrolDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: DajovColors.glassBorder),
                    ),
                    child: Text(
                      isCloud ? 'Firebase RTDB' : 'Simulación local',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: isCloud
                                ? DajovColors.success
                                : DajovColors.cyanBright,
                          ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DajovColors.error,
                      side: BorderSide(
                        color: DajovColors.error.withValues(alpha: 0.5),
                      ),
                    ),
                    onPressed: onLeave,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: Text(isHost ? 'Cerrar sala' : 'Salir'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Tarjeta de reproducción sincronizada
        DajovGlassContainer.panel(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  TrackArtwork(
                    track: room.track,
                    size: 72,
                    borderRadius: 16,
                    showAmbientGlow: true,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          room.track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${room.track.artist} • ${DurationFormatter.format(playerState.position)} / ${DurationFormatter.format(playerState.effectiveDuration)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: <Widget>[
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: DajovColors.cyan,
                                foregroundColor: DajovColors.petrolDark,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: () =>
                                  unawaited(playerNotifier.togglePlayPause()),
                              icon: Icon(
                                playerState.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 18,
                              ),
                              label: Text(
                                playerState.isPlaying
                                    ? 'Pausar sala'
                                    : 'Reproducir sala',
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  unawaited(playerNotifier.nextTrack()),
                              icon: const Icon(
                                Icons.skip_next_rounded,
                                size: 18,
                              ),
                              label: const Text('Siguiente'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => ref
                                  .read(navigationProvider.notifier)
                                  .setPlayerExpanded(true),
                              icon: const Icon(
                                Icons.open_in_full_rounded,
                                size: 16,
                              ),
                              label: const Text('Reproductor inmersivo'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Divider(color: DajovColors.hairlineBorder, height: 1),
              const SizedBox(height: 14),
              Text(
                'Reacciones en vivo',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: reactionEmojis.map((String emoji) {
                  return InkWell(
                    onTap: () => onReact(emoji),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: DajovColors.petrolElevated.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: DajovColors.glassBorder),
                      ),
                      child: Text(
                        emoji,
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
                  );
                }).toList(growable: false),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Participantes conectados (tarjetas modernas glassmorphism con foto grande)
        DajovGlassContainer.panel(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Participantes conectados (${room.participants.length})',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Sala colaborativa • Todos pueden controlar la música en vivo',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: DajovColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final bool isCompact = box.maxWidth < 520;
                  final double cardWidth = isCompact
                      ? box.maxWidth
                      : ((box.maxWidth - 14) / 2).clamp(240.0, 340.0);

                  return Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: room.participants.map((RoomParticipant member) {
                      final String currentUid =
                          ref.watch(authProfileProvider).profile.uid;
                      final bool isSelf = member.uid == currentUid;
                      return _ParticipantGlassCard(
                        participant: member,
                        width: cardWidth,
                        isSelf: isSelf,
                        isRoomPlaying: room.isPlaying,
                      );
                    }).toList(growable: false),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ParticipantGlassCard extends StatelessWidget {
  const _ParticipantGlassCard({
    required this.participant,
    required this.width,
    required this.isSelf,
    required this.isRoomPlaying,
  });

  final RoomParticipant participant;
  final double width;
  final bool isSelf;
  final bool isRoomPlaying;

  @override
  Widget build(BuildContext context) {
    final bool isHost = participant.isHost;

    return SizedBox(
      width: width,
      child: DajovGlassContainer(
        style: GlassStyle(
          blurSigma: 22,
          tintColor: isHost
              ? DajovColors.cyan.withValues(alpha: 0.11)
              : DajovColors.textPrimary.withValues(alpha: 0.05),
          borderColor: isHost
              ? DajovColors.cyan.withValues(alpha: 0.55)
              : DajovColors.textPrimary.withValues(alpha: 0.14),
          borderRadius: const BorderRadius.all(Radius.circular(22)),
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                UserProfileAvatar(
                  initials: participant.initials,
                  photoUrl: participant.photoUrl,
                  size: 68,
                  borderColor: isHost
                      ? DajovColors.cyanBright
                      : DajovColors.textPrimary.withValues(alpha: 0.28),
                  borderWidth: isHost ? 2.2 : 1.6,
                ),
                Positioned(
                  right: 1,
                  bottom: 1,
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: DajovColors.success,
                      border: Border.all(
                        color: DajovColors.petrolDark,
                        width: 2.2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          participant.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (isSelf) ...<Widget>[
                        const SizedBox(width: 6),
                        Text(
                          '(Tú)',
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                color: DajovColors.cyanBright,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ],
                  ),
                  if (participant.email != null &&
                      participant.email!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      participant.email!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: DajovColors.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isHost
                              ? DajovColors.cyan.withValues(alpha: 0.2)
                              : DajovColors.petrolElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isHost
                                ? DajovColors.cyan.withValues(alpha: 0.55)
                                : DajovColors.hairlineBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              isHost
                                  ? Icons.star_rounded
                                  : Icons.headphones_rounded,
                              size: 12,
                              color: DajovColors.cyanBright,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isHost ? 'Anfitrión' : 'Invitado',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: DajovColors.cyanBright,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: DajovColors.petrolDark.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: DajovColors.hairlineBorder),
                        ),
                        child: Text(
                          isRoomPlaying ? 'En vivo' : 'En pausa',
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                color: isRoomPlaying
                                    ? DajovColors.success
                                    : DajovColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
