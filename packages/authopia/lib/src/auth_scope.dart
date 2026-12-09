import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/widgets.dart';

import 'auth_controller.dart';
import 'rule_overrides.dart';

/// Runs the auth flows for everything below it, without drawing anything.
///
/// `AuthFlow` uses it and draws through a skin. Use it directly to build
/// your own screens with the form builders. Below it,
/// [AuthScope.of] returns the [AuthController].
///
/// It applies the rule overrides of the nearest `AuthRuleOverrides`.
///
/// Create [config] once (a top-level `final`, or a field), not inside a
/// `build` method: a different config object starts a new flow, so the
/// user would lose what they typed whenever the parent rebuilds.
class AuthScope<S> extends StatefulWidget {
  /// Creates a scope that owns its controller, over [config].
  const AuthScope({
    super.key,
    required AuthConfig<S> this.config,
    this.transport,
    this.clock,
    this.initial,
    this.initialValues = const {},
    this.autoSubmitCode = true,
    required this.child,
  }) : controller = null;

  /// Creates a scope over a [controller] you own (and dispose), for example
  /// one your router also listens to.
  const AuthScope.controller({
    super.key,
    required AuthController<S> this.controller,
    required this.child,
  }) : config = null,
       transport = null,
       clock = null,
       initial = null,
       initialValues = const {},
       autoSubmitCode = true;

  /// The flows to run, unless a [controller] is given.
  final AuthConfig<S>? config;

  /// Sends the calls; an `HttpAuthTransport` (closed with the scope) when
  /// `null`.
  final AuthTransport? transport;

  /// The source of "now", for resend countdowns.
  final Clock? clock;

  /// The step to start on (sign-in by default).
  final AuthStep<S>? initial;

  /// Whether a complete code submits itself.
  final bool autoSubmitCode;

  /// Values fields start with. See [AuthController.initialValues].
  final Map<FieldKey, String> initialValues;

  /// A controller owned by the app, used instead of creating one.
  final AuthController<S>? controller;

  /// The auth UI.
  final Widget child;

  /// The controller of the nearest scope. Does not rebuild [context] when
  /// the state changes: listen to the controller for that, or use
  /// [stateOf].
  static AuthController<Object?> of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<_InheritedAuth>();
    if (scope == null) {
      throw FlutterError(
        'No AuthScope found. Wrap the auth UI in an AuthFlow or AuthScope.',
      );
    }
    return scope.notifier!;
  }

  /// The current state of the nearest scope; [context] rebuilds whenever it
  /// changes.
  static AuthState<Object?> stateOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_InheritedAuth>();
    if (scope == null) {
      throw FlutterError(
        'No AuthScope found. Wrap the auth UI in an AuthFlow or AuthScope.',
      );
    }
    return scope.notifier!.value;
  }

  @override
  State<AuthScope<S>> createState() => _AuthScopeState<S>();
}

class _AuthScopeState<S> extends State<AuthScope<S>> {
  HttpAuthTransport? _ownTransport;
  AuthController<S>? _ownController;

  AuthController<S> get _controller => widget.controller ?? _ownController!;

  @override
  void initState() {
    super.initState();
    _create();
  }

  void _create() {
    if (widget.controller != null) return;
    _ownTransport = widget.transport == null ? HttpAuthTransport() : null;
    _ownController = AuthController<S>(
      config: widget.config!,
      transport: widget.transport ?? _ownTransport!,
      clock: widget.clock ?? DateTime.now,
      initial: widget.initial ?? const SignInStep(),
      initialValues: widget.initialValues,
      autoSubmitCode: widget.autoSubmitCode,
    );
  }

  void _release() {
    _ownController?.dispose();
    _ownController = null;
    _ownTransport?.close();
    _ownTransport = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.ruleOverrides = AuthRuleOverrides.of(context);
  }

  @override
  void didUpdateWidget(AuthScope<S> old) {
    super.didUpdateWidget(old);
    if (old.config != widget.config ||
        old.transport != widget.transport ||
        old.controller != widget.controller ||
        old.autoSubmitCode != widget.autoSubmitCode) {
      // A different flow: start over.
      _release();
      _create();
      _controller.ruleOverrides = AuthRuleOverrides.of(context);
    }
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _InheritedAuth(notifier: _controller, child: widget.child);
}

class _InheritedAuth extends InheritedNotifier<AuthController<Object?>> {
  const _InheritedAuth({required super.notifier, required super.child});
}
