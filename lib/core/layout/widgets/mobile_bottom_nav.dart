import 'package:dajov/app/navigation/app_destination.dart';
import 'package:dajov/app/navigation/navigation_provider.dart';
import 'package:dajov/core/constants/app_breakpoints.dart';
import 'package:dajov/core/constants/app_durations.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MobileBottomNav extends ConsumerWidget {
  const MobileBottomNav({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppDestination activeDestination = ref.watch(
      navigationProvider.select((NavigationState s) => s.destination),
    );
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return DajovGlassContainer.dock(
      height: AppBreakpoints.mobileBottomNavHeight + bottomInset,
      padding: EdgeInsets.fromLTRB(8, 6, 8, 6 + bottomInset),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: AppDestination.values.map((AppDestination destination) {
          final bool isSelected = destination == activeDestination;
          final String shortLabel = destination == AppDestination.rooms
              ? 'Salas'
              : destination.label;

          return Expanded(
            child: InkWell(
              onTap: () => ref
                  .read(navigationProvider.notifier)
                  .setDestination(destination),
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: AppDurations.fast,
                curve: AppDurations.curveStandard,
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                decoration: BoxDecoration(
                  color: isSelected
                      ? DajovColors.cyan.withValues(alpha: 0.14)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      isSelected
                          ? destination.selectedIcon
                          : destination.icon,
                      size: 22,
                      color: isSelected
                          ? DajovColors.cyanBright
                          : DajovColors.textSecondary,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      shortLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: isSelected
                                ? DajovColors.cyanBright
                                : DajovColors.textSecondary,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}
