import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/widgets.dart';

import 'auth_controller.dart';
import 'auth_scope.dart';
import 'auth_skin.dart';
import 'forms.dart';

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
///
/// Create [config] once (a top-level `final`, or a field), not inside a
/// `build` method: a different config object starts a new flow, so the
/// user would lose what they typed whenever the parent rebuilds.
class AuthFlow<S> extends StatelessWidget {
  /// Creates the flow, with a controller it owns.
  const AuthFlow({
    super.key,
    required AuthConfig<S> this.config,
    required this.skin,
    this.onAuthenticated,
    this.onSignedIn,
    this.transport,
    this.clock,
    this.initial,
    this.autoSubmitCode = true,
  }) : controller = null;

  /// Creates the flow over a [controller] you own (and dispose), for
  /// example one your router also listens to.
  const AuthFlow.controller({
    super.key,
    required AuthController<S> this.controller,
    required this.skin,
    this.onAuthenticated,
    this.onSignedIn,
  }) : config = null,
       transport = null,
       clock = null,
       initial = null,
       autoSubmitCode = true;

  /// The flows to run, unless a [controller] is given.
  final AuthConfig<S>? config;

  /// A controller owned by the app.
  final AuthController<S>? controller;

  /// How they look.
  final AuthSkin skin;

  /// Called once with the session when the user is signed in.
  final ValueChanged<S>? onAuthenticated;

  /// Called once when the user is signed in, with the session and what
  /// they entered ([Authenticated.credentials]): for remember-me, or to
  /// offer biometric sign-in. The password is in there; store it only in
  /// secure storage.
  final ValueChanged<Authenticated<S>>? onSignedIn;

  /// Sends the calls; an `HttpAuthTransport` when `null`.
  final AuthTransport? transport;

  /// The source of "now", for resend countdowns.
  final Clock? clock;

  /// The step to start on (sign-in by default).
  final AuthStep<S>? initial;

  /// Whether a complete code submits itself.
  final bool autoSubmitCode;

  @override
  Widget build(BuildContext context) {
    final body = _AuthFlowBody<S>(
      skin: skin,
      onAuthenticated: onAuthenticated,
      onSignedIn: onSignedIn,
    );
    return switch (controller) {
      final controller? => AuthScope<S>.controller(
        controller: controller,
        child: body,
      ),
      null => AuthScope<S>(
        config: config!,
        transport: transport,
        clock: clock,
        initial: initial,
        autoSubmitCode: autoSubmitCode,
        child: body,
      ),
    };
  }
}

class _AuthFlowBody<S> extends StatefulWidget {
  const _AuthFlowBody({
    required this.skin,
    required this.onAuthenticated,
    required this.onSignedIn,
  });

  final AuthSkin skin;
  final ValueChanged<S>? onAuthenticated;
  final ValueChanged<Authenticated<S>>? onSignedIn;

  @override
  State<_AuthFlowBody<S>> createState() => _AuthFlowBodyState<S>();
}

class _AuthFlowBodyState<S> extends State<_AuthFlowBody<S>> {
  AuthController<Object?>? _auth;
  bool _wasAuthenticated = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = AuthScope.of(context);
    if (identical(auth, _auth)) return;
    _auth?.removeListener(_onChange);
    _auth = auth..addListener(_onChange);
    _wasAuthenticated = auth.value.step is Authenticated;
  }

  void _onChange() {
    final step = _auth!.value.step;
    if (step case final Authenticated<Object?> signedIn
        when !_wasAuthenticated) {
      widget.onAuthenticated?.call(signedIn.session as S);
      widget.onSignedIn?.call(
        Authenticated<S>(
          signedIn.session as S,
          credentials: signedIn.credentials,
        ),
      );
    }
    _wasAuthenticated = step is Authenticated;
  }

  @override
  void dispose() {
    _auth?.removeListener(_onChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = AuthScope.stateOf(context).step;
    final skin = widget.skin;
    final hasBack = switch (step) {
      SignInStep() || Authenticated() => false,
      _ => true,
    };
    return PopScope<Object?>(
      canPop: !hasBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) AuthScope.of(context).dispatch(const .back()).ignore();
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
