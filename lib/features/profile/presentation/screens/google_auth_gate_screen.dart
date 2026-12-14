import 'dart:async';

import 'package:dajov/core/layout/widgets/dajov_brand_logo.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Verifica si el usuario tiene sesión iniciada en la nube; si no la tiene,
/// muestra un diálogo de inicio de sesión con Google y devuelve `true` solo si
/// completó el acceso para continuar con la acción.
Future<bool> requireCloudSignIn(
  BuildContext context, {
  required String actionDescription,
}) async {
  final ProviderContainer container =
      ProviderScope.containerOf(context, listen: false);
  final AuthProfileState current = container.read(authProfileProvider);
  if (!current.isFirebaseConfigured || current.isSignedInToCloud) {
    return true;
  }

  final bool? signedIn = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (BuildContext dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: GoogleAuthGateScreen(
            isModal: true,
            actionDescription: actionDescription,
          ),
        ),
      );
    },
  );
  if (signedIn == true) return true;
  return container.read(authProfileProvider).isSignedInToCloud;
}

class GoogleAuthGateScreen extends ConsumerWidget {
  const GoogleAuthGateScreen({
    super.key,
    this.isModal = false,
    this.actionDescription,
  });

  final bool isModal;
  final String? actionDescription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthProfileState authState = ref.watch(authProfileProvider);
    final AuthProfileNotifier notifier = ref.read(authProfileProvider.notifier);

    if (isModal) {
      ref.listen<bool>(
        authProfileProvider.select((AuthProfileState s) => s.isSignedInToCloud),
        (bool? prev, bool next) {
          if (next && context.mounted && Navigator.of(context).canPop()) {
            Navigator.of(context).pop(true);
          }
        },
      );
    }

    final Widget card = DajovGlassContainer.panel(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (isModal)
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: 'Cerrar',
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(
                  Icons.close_rounded,
                  color: DajovColors.textSecondary,
                ),
              ),
            ),
          const Center(
            child: DajovBrandLogo(size: 50, showWordmark: true),
          ),
          const SizedBox(height: 20),
          Text(
            isModal
                ? 'Inicia sesión con Google'
                : 'Inicia sesión para entrar a Dajov',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            actionDescription ??
                'Sincroniza tus álbumes, favoritas, dedicatorias y salas «Escuchar Juntos» con tu cuenta de Google.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: DajovColors.textSecondary,
                  height: 1.4,
                ),
          ),
          if (authState.errorMessage != null) ...<Widget>[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DajovColors.error.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: DajovColors.error.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                authState.errorMessage!,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: DajovColors.textPrimary),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: DajovColors.cyan.withValues(alpha: 0.36),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: DajovColors.cyan,
                foregroundColor: DajovColors.textPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: authState.isAuthenticating
                  ? null
                  : () => unawaited(notifier.signInWithGoogle()),
              child: authState.isAuthenticating
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: DajovColors.textPrimary,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 24,
                          height: 24,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'G',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  color: DajovColors.cyanDeep,
                                  fontWeight: FontWeight.w900,
                                ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Continuar con Google',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(
                                color: DajovColors.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ),
            ),
          ),
          if (isModal) ...<Widget>[
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(
                'Ahora no, seguir escuchando',
                style: TextStyle(color: DajovColors.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );

    if (isModal) {
      return SingleChildScrollView(child: card);
    }

    return Scaffold(
      backgroundColor: DajovColors.canvas,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.0, -0.45),
                radius: 1.15,
                colors: <Color>[
                  DajovColors.cyan.withValues(alpha: 0.24),
                  DajovColors.petrol.withValues(alpha: 0.55),
                  DajovColors.canvas,
                ],
                stops: const <double>[0.0, 0.48, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: card,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
