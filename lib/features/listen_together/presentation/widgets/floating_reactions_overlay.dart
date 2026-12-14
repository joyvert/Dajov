import 'dart:math' as math;

import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/listen_together/domain/entities/listen_room_models.dart';
import 'package:dajov/features/listen_together/presentation/providers/listen_together_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class FloatingReactionsOverlay extends ConsumerWidget {
  const FloatingReactionsOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<FloatingReaction> reactions = ref.watch(
      listenTogetherProvider
          .select((ListenTogetherState s) => s.floatingReactions),
    );

    if (reactions.isEmpty) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return Stack(
              fit: StackFit.expand,
              children: reactions.map((FloatingReaction reaction) {
                return _FloatingReactionParticle(
                  key: ValueKey<String>(reaction.id),
                  reaction: reaction,
                  areaWidth: constraints.maxWidth,
                  areaHeight: constraints.maxHeight,
                );
              }).toList(growable: false),
            );
          },
        ),
      ),
    );
  }
}

class _FloatingReactionParticle extends StatelessWidget {
  const _FloatingReactionParticle({
    super.key,
    required this.reaction,
    required this.areaWidth,
    required this.areaHeight,
  });

  final FloatingReaction reaction;
  final double areaWidth;
  final double areaHeight;

  @override
  Widget build(BuildContext context) {
    final double baseLeft = (areaWidth * reaction.horizontalAlignment)
        .clamp(24.0, math.max(24.0, areaWidth - 96.0));
    final double travelDistance = (areaHeight * 0.65).clamp(160.0, 420.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 2450),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double t, Widget? child) {
        final double swayX = math.sin(t * math.pi * 2.5) * 18.0;
        final double bottomOffset = 48.0 + (travelDistance * t);
        final double opacity = t < 0.14
            ? (t / 0.14)
            : (t > 0.72 ? ((1.0 - t) / 0.28).clamp(0.0, 1.0) : 1.0);
        final double scale = t < 0.2 ? (0.65 + (t / 0.2) * 0.45) : 1.05;

        return Positioned(
          left: baseLeft + swayX,
          bottom: bottomOffset,
          child: Opacity(
            opacity: opacity,
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            reaction.emoji,
            style: const TextStyle(fontSize: 32),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: DajovColors.petrolDark.withValues(alpha: 0.84),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: DajovColors.cyan.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              reaction.senderName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: DajovColors.cyanBright,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
