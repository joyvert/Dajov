import 'dart:async';

import 'package:dajov/core/firebase/firebase_bootstrap.dart';
import 'package:dajov/core/layout/widgets/dajov_brand_logo.dart';
import 'package:dajov/core/theme/dajov_colors.dart';
import 'package:dajov/core/theme/dajov_glass.dart';
import 'package:dajov/features/profile/presentation/providers/auth_profile_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Verifica si el usuario tiene sesión iniciada en la nube; si no la tiene,
/// muestra un diálogo de inicio de sesión y devuelve `true` solo si completó
/// el acceso para continuar con la acción (guardar favorita, crear álbum, etc.).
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

class GoogleAuthGateScreen extends ConsumerStatefulWidget {
  const GoogleAuthGateScreen({
    super.key,
    this.isModal = false,
    this.actionDescription,
  });

  final bool isModal;
  final String? actionDescription;

  @override
  ConsumerState<GoogleAuthGateScreen> createState() =>
      _GoogleAuthGateScreenState();
}

class _GoogleAuthGateScreenState extends ConsumerState<GoogleAuthGateScreen> {
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final TextEditingController _nameController;
  bool _showEmailForm = false;
  bool _isRegisterMode = false;

  bool get _isWindowsNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: kDajovDefaultAccountEmail);
    _passwordController = TextEditingController();
    _nameController = TextEditingController(text: 'Joyver');
    _showEmailForm = _isWindowsNative;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _submitEmail(AuthProfileNotifier notifier) {
    if (_isRegisterMode) {
      unawaited(
        notifier.registerWithEmail(
          email: _emailController.text,
          password: _passwordController.text,
          displayName: _nameController.text,
        ),
      );
    } else {
      unawaited(
        notifier.signInWithEmail(
          email: _emailController.text,
          password: _passwordController.text,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProfileState authState = ref.watch(authProfileProvider);
    final AuthProfileNotifier notifier = ref.read(authProfileProvider.notifier);

    if (widget.isModal) {
      ref.listen<bool>(
        authProfileProvider.select((AuthProfileState s) => s.isSignedInToCloud),
        (bool? prev, bool next) {
          if (next && mounted && Navigator.of(context).canPop()) {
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
          if (widget.isModal)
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
            widget.isModal
                ? 'Inicia sesión para guardar'
                : 'Inicia sesión para entrar a Dajov',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            widget.actionDescription ??
                (_isWindowsNative
                    ? 'Sincroniza tus álbumes, favoritas, dedicatorias y salas «Escuchar Juntos» con Firebase Cloud.'
                    : 'Sincroniza tus álbumes, favoritas, dedicatorias y salas «Escuchar Juntos» con tu cuenta de Google.'),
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
                                color:
                                    DajovColors.error.withValues(alpha: 0.45),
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
                        if (!_isWindowsNative) ...<Widget>[
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color:
                                      DajovColors.cyan.withValues(alpha: 0.36),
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
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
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
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: () => setState(
                              () => _showEmailForm = !_showEmailForm,
                            ),
                            child: Text(
                              _showEmailForm
                                  ? 'Ocultar correo y contraseña'
                                  : 'Usar correo y contraseña',
                            ),
                          ),
                        ],
                        if (_showEmailForm) ...<Widget>[
                          if (!_isWindowsNative) const SizedBox(height: 10),
                          if (_isRegisterMode) ...<Widget>[
                            TextField(
                              controller: _nameController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Nombre visible',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Correo electrónico',
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _passwordController,
                            obscureText: true,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submitEmail(notifier),
                            decoration: const InputDecoration(
                              labelText: 'Contraseña',
                              prefixIcon: Icon(Icons.lock_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: DajovColors.cyan,
                              foregroundColor: DajovColors.textPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: authState.isAuthenticating
                                ? null
                                : () => _submitEmail(notifier),
                            icon: authState.isAuthenticating
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: DajovColors.textPrimary,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            label: Text(
                              _isRegisterMode
                                  ? 'Crear cuenta Dajov'
                                  : 'Iniciar sesión',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              TextButton(
                                onPressed: () => setState(
                                  () => _isRegisterMode = !_isRegisterMode,
                                ),
                                child: Text(
                                  _isRegisterMode
                                      ? 'Ya tengo cuenta'
                                      : 'Crear cuenta nueva',
                                ),
                              ),
                              if (_isWindowsNative && !widget.isModal)
                                TextButton(
                                  onPressed: authState.isAuthenticating
                                      ? null
                                      : () => unawaited(notifier.signInAsGuest()),
                                  child: const Text('Entrar como invitado'),
                                ),
                            ],
                          ),
                        ],
                        if (widget.isModal) ...<Widget>[
                          const SizedBox(height: 6),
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

    if (widget.isModal) {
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
