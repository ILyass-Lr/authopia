import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_scope.dart';
import 'auth_skin.dart';
import 'forms.dart';
import 'providers.dart';

/// The drop-in auth UI: every step of [config], drawn by [skin].
///
/// ```dart
/// AuthFlow<SessionDto>(
///   config: acmeAuth,
///   skin: AcmeSkin(),
///   onAuthenticated: (session) => goHome(session),
/// )
/// ```
///
/// The system back button goes back one step; on sign-in it leaves the
/// route as usual. Navigation between steps never pushes routes: the flow
/// shows whatever step is current.
class AuthFlow<S> extends StatelessWidget {
  /// Creates the flow.
  const AuthFlow({
    super.key,
    required this.config,
    required this.skin,
    this.onAuthenticated,
    this.transport,
    this.clock,
    this.initial,
    this.autoSubmitCode = true,
  });

  /// The flows to run.
  final AuthConfig<S> config;

  /// How they look.
  final AuthSkin skin;

  /// Called once with the session when the user is signed in.
  final ValueChanged<S>? onAuthenticated;

  /// Sends the calls; an `HttpAuthTransport` when `null`.
  final AuthTransport? transport;

  /// The source of "now", for resend countdowns.
  final Clock? clock;

  /// The step to start on (sign-in by default).
  final AuthStep<S>? initial;

  /// Whether a complete code submits itself.
  final bool autoSubmitCode;

  @override
  Widget build(BuildContext context) => AuthScope<S>(
    config: config,
    transport: transport,
    clock: clock,
    initial: initial,
    autoSubmitCode: autoSubmitCode,
    child: _AuthFlowBody<S>(skin: skin, onAuthenticated: onAuthenticated),
  );
}

class _AuthFlowBody<S> extends ConsumerWidget {
  const _AuthFlowBody({required this.skin, required this.onAuthenticated});

  final AuthSkin skin;
  final ValueChanged<S>? onAuthenticated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(authStateProvider, (previous, next) {
      if (next.step case Authenticated(:final session)
          when previous?.step is! Authenticated) {
        onAuthenticated?.call(session as S);
      }
    });
    final step = ref.watch(authStateProvider.select((state) => state.step));
    final hasBack = switch (step) {
      SignInStep() || Authenticated() => false,
      _ => true,
    };
    return PopScope<Object?>(
      canPop: !hasBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          ref.read(authStateProvider.notifier).dispatch(const .back()).ignore();
        }
      },
      child: KeyedSubtree(
        key: ValueKey(step.runtimeType),
        child: switch (step) {
          SignInStep() => SignInForm(skin: skin),
          SignUpStep() => SignUpForm(skin: skin),
          ForgotPasswordStep() => ForgotPasswordForm(skin: skin),
          OtpStep() => OtpForm(skin: skin),
          NewPasswordStep() => NewPasswordForm(skin: skin),
          // The app leaves the flow in onAuthenticated.
          Authenticated() => const SizedBox.shrink(),
        },
      ),
    );
  }
}
