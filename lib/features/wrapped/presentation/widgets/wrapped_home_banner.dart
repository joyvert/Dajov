import 'dart:async';

import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:dajov/features/wrapped/domain/entities/listening_stats.dart';
import 'package:dajov/features/wrapped/presentation/providers/listening_stats_provider.dart';
import 'package:dajov/features/wrapped/presentation/widgets/wrapped_stories_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Aviso especial en Inicio que aparece durante la temporada anual de Wrapped
/// (del 10 al 31 de diciembre, o mientras esté activo el modo de prueba).
class WrappedHomeBanner extends ConsumerStatefulWidget {
  const WrappedHomeBanner({super.key, this.compact = false});

  final bool compact;

  @override
  ConsumerState<WrappedHomeBanner> createState() => _WrappedHomeBannerState();
}

class _WrappedHomeBannerState extends ConsumerState<WrappedHomeBanner> {
  bool _dismissedForSession = false;

  @override
  Widget build(BuildContext context) {
    final bool isSignedIn = ref.watch(
      authProfileProvider.select(
        (AuthProfileState s) => s.profile.isSignedInAccount,
      ),
    );
    if (!isSignedIn || _dismissedForSession || !isDajovWrappedSeasonActive()) {
      return const SizedBox.shrink();
    }

    final ListeningStats stats = ref.watch(listeningStatsProvider);

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => unawaited(showDajovWrappedSheet(context)),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 14 : 18,
              vertical: widget.compact ? 12 : 14,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  DajovColors.cyan.withValues(alpha: 0.24),
                  DajovColors.petrolElevated.withValues(alpha: 0.92),
                  DajovColors.cyanDeep.withValues(alpha: 0.28),
                ],
              ),
              border: Border.all(
                color: DajovColors.cyan.withValues(alpha: 0.50),
                width: 1.2,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: DajovColors.cyan.withValues(alpha: 0.16),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: widget.compact ? 42 : 46,
                  height: widget.compact ? 42 : 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: DajovColors.cyanGlowGradient,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: DajovColors.cyan.withValues(alpha: 0.45),
                        blurRadius: 14,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: DajovColors.petrolDark,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: DajovColors.cyan.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'ESPECIAL ANUAL • 10–31 DIC',
                              style: TextStyle(
                                color: DajovColors.cyanBright,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '¡Ya llegó tu Dajov Wrapped ${stats.year}!',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: DajovColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stats.hasEnoughDataForWrapped
                            ? '${stats.totalMinutes} min escuchados • ${stats.totalPlays} reproducciones. Toca para revivir tu año.'
                            : 'Escucha al menos $kMinUniqueTracksForWrapped canciones en tu cuenta para desbloquear tu Wrapped (${stats.uniqueTracksCount}/$kMinUniqueTracksForWrapped).',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: DajovColors.textSecondary,
                              fontSize: 11.8,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: DajovColors.cyanGlowGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Ver',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: DajovColors.petrolDark,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                const SizedBox(width: 2),
                IconButton(
                  tooltip: 'Ocultar aviso por ahora',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _dismissedForSession = true),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: DajovColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
