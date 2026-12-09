import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/widgets.dart';

import 'auth_controller.dart';
import 'auth_scope.dart';
import 'auth_skin.dart';
import 'back_confirmation.dart';
import 'forms.dart';

/// How `AuthFlow` shows a code step.
enum CodePresentation {
  /// In place of the form that sent the code, like any other step.
  page,

  /// Over the form that sent the code, which stays visible underneath (a
  /// bottom sheet, for example). The skin's `layout` draws the sheet for
  /// [OtpStep]s.
  overlay,
}

/// Shows an [AuthFailure] as a side effect (a snackbar, for example).
typedef FailureCallback = void Function(
  BuildContext context,
  AuthFailure failure,
);

/// Shows an [AuthNotice] as a side effect (a dialog, for example).
typedef NoticeCallback = void Function(BuildContext context, AuthNotice notice);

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
    this.onFailure,
    this.onNotice,
    this.confirmBack,
    this.codePresentation = CodePresentation.page,
    this.overlayBarrierColor = const Color(0x66000000),
    this.transport,
    this.clock,
    this.initial,
    this.initialValues = const {},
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
    this.onFailure,
    this.onNotice,
    this.confirmBack,
    this.codePresentation = CodePresentation.page,
    this.overlayBarrierColor = const Color(0x66000000),
  }) : config = null,
       transport = null,
       clock = null,
       initial = null,
       initialValues = const {},
       autoSubmitCode = true;

  /// The flows to run, unless a [controller] is given.
  final AuthConfig<S>? config;

  /// A controller owned by the app.
  final AuthController<S>? controller;

  /// How they look.
  final AuthSkin skin;

  /// Called once with the session when the user is signed in.
  final ValueChanged<S>? onAuthenticated;

  /// Called once when the user is signed in, with the session and who
  /// signed in ([Authenticated.credentials]: identifier and form, never the
  /// password), for remember-me and similar.
  final ValueChanged<Authenticated<S>>? onSignedIn;

  /// Called once per failure, to show it as a side effect (a snackbar).
  /// The skin's inline `failure` part is still built; return an empty
  /// widget there if this callback is enough.
  final FailureCallback? onFailure;

  /// Called once per notice, to show it as a side effect (a dialog).
  final NoticeCallback? onNotice;

  /// Asked before going back (back link, "already have an account" link,
  /// system back), for "discard what you typed?" dialogs.
  final ConfirmBack? confirmBack;

  /// Whether code steps replace the form that sent them or sit over it.
  final CodePresentation codePresentation;

  /// The color between the form and a code step shown as an overlay.
  final Color overlayBarrierColor;

  /// Sends the calls; an `HttpAuthTransport` when `null`.
  final AuthTransport? transport;

  /// The source of "now", for resend countdowns.
  final Clock? clock;

  /// The step to start on (sign-in by default).
  final AuthStep<S>? initial;

  /// Values fields start with. See [AuthController.initialValues].
  final Map<FieldKey, String> initialValues;

  /// Whether a complete code submits itself.
  final bool autoSubmitCode;

  @override
  Widget build(BuildContext context) {
    Widget body = _AuthFlowBody<S>(flow: this);
    if (confirmBack case final confirm?) {
      body = AuthBackConfirmation(confirm: confirm, child: body);
    }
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
        initialValues: initialValues,
        autoSubmitCode: autoSubmitCode,
        child: body,
      ),
    };
  }
}

class _AuthFlowBody<S> extends StatefulWidget {
  const _AuthFlowBody({required this.flow});

  final AuthFlow<S> flow;

  @override
  State<_AuthFlowBody<S>> createState() => _AuthFlowBodyState<S>();
}

class _AuthFlowBodyState<S> extends State<_AuthFlowBody<S>> {
  AuthController<Object?>? _auth;
  AuthState<Object?>? _last;

  // The last step that was not a code step: what a code overlay sits on.
  AuthStep<Object?>? _page;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = AuthScope.of(context);
    if (identical(auth, _auth)) return;
    _auth?.removeListener(_onChange);
    _auth = auth..addListener(_onChange);
    _last = auth.value;
  }

  void _onChange() {
    final flow = widget.flow;
    final previous = _last;
    final next = _auth!.value;
    _last = next;
    if (!mounted) return;

    if (next.step case final Authenticated<Object?> signedIn
        when previous?.step is! Authenticated) {
      flow.onAuthenticated?.call(signedIn.session as S);
      flow.onSignedIn?.call(
        Authenticated<S>(
          signedIn.session as S,
          credentials: signedIn.credentials,
        ),
      );
    }
    // Once per failure or notice, not again when the state changes around
    // it (busy, field errors).
    if (next.failure case final failure?
        when !identical(failure, previous?.failure)) {
      flow.onFailure?.call(context, failure);
    }
    if (next.notice case final notice?
        when !identical(notice, previous?.notice)) {
      flow.onNotice?.call(context, notice);
    }
  }

  @override
  void dispose() {
    _auth?.removeListener(_onChange);
    super.dispose();
  }

  Widget _screen(AuthStep<Object?> step) {
    final skin = widget.flow.skin;
    return KeyedSubtree(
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = AuthScope.stateOf(context).step;
    if (step is! OtpStep) _page = step;
    final hasBack = switch (step) {
      SignInStep() || Authenticated() => false,
      _ => true,
    };
    final page = _page;
    final overlay =
        widget.flow.codePresentation == CodePresentation.overlay &&
        step is OtpStep &&
        page != null;

    return PopScope<Object?>(
      canPop: !hasBack,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        AuthBackConfirmation.goBack(
          context,
          AuthScope.of(context),
          const .back(),
        ).ignore();
      },
      child: overlay
          ? Stack(
              fit: StackFit.expand,
              children: [
                ExcludeFocus(child: _screen(page)),
                ModalBarrier(
                  color: widget.flow.overlayBarrierColor,
                  dismissible: false,
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: _SlideUp(child: _screen(step)),
                ),
              ],
            )
          : _screen(step),
    );
  }
}

/// Slides its child up from the bottom edge when it first appears.
class _SlideUp extends StatelessWidget {
  const _SlideUp({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Offset>(
    tween: Tween(begin: const Offset(0, 1), end: Offset.zero),
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOutCubic,
    builder: (context, offset, child) =>
        FractionalTranslation(translation: offset, child: child),
    child: child,
  );
}
