import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Runs the auth flows of [config] for everything below it, without
/// drawing anything.
///
/// `AuthFlow` uses it and draws through a skin. Use it directly to build
/// your own screens with the form builders, or to drive routing: watch
/// `authStateProvider` (for example in a go_router redirect) and show the
/// screen for each step.
///
/// It needs a `ProviderScope` above it only for rule overrides; without one
/// it creates its own.
class AuthScope<S> extends StatefulWidget {
  /// Creates a scope.
  const AuthScope({
    super.key,
    required this.config,
    this.transport,
    this.clock,
    this.initial,
    this.autoSubmitCode = true,
    required this.child,
  });

  /// The flows to run.
  final AuthConfig<S> config;

  /// Sends the calls; an `HttpAuthTransport` (closed with the scope) when
  /// `null`.
  final AuthTransport? transport;

  /// The source of "now", for resend countdowns.
  final Clock? clock;

  /// The step to start on (sign-in by default).
  final AuthStep<S>? initial;

  /// Whether a complete code submits itself.
  final bool autoSubmitCode;

  /// The auth UI.
  final Widget child;

  @override
  State<AuthScope<S>> createState() => _AuthScopeState<S>();
}

class _AuthScopeState<S> extends State<AuthScope<S>> {
  HttpAuthTransport? _ownTransport;
  late AuthEnvironment _environment = _build();

  AuthEnvironment _build() {
    _ownTransport?.close();
    _ownTransport = widget.transport == null ? HttpAuthTransport() : null;
    return AuthEnvironment(
      config: widget.config,
      transport: widget.transport ?? _ownTransport!,
      clock: widget.clock ?? DateTime.now,
      initial: widget.initial ?? const SignInStep(),
      autoSubmitCode: widget.autoSubmitCode,
    );
  }

  @override
  void didUpdateWidget(AuthScope<S> old) {
    super.didUpdateWidget(old);
    if (old.config != widget.config ||
        old.transport != widget.transport ||
        old.autoSubmitCode != widget.autoSubmitCode) {
      // A different flow: start over with a new machine.
      _environment = _build();
    }
  }

  @override
  void dispose() {
    _ownTransport?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [authEnvironmentProvider.overrideWithValue(_environment)],
    child: widget.child,
  );
}
