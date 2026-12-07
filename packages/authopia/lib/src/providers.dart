import 'dart:async';

import 'package:authopia_core/authopia_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.g.dart';

/// Identifies one field of one form, for [fieldRulesProvider].
typedef FieldKey = ({AuthFormId form, String field});

/// What an `AuthScope` provides to everything below it.
final class AuthEnvironment({
  /// The flows to run. The session type is erased here; `AuthScope` and
  /// `AuthFlow` restore it at their edges.
  required final AuthConfig<Object?> config,

  /// Sends the calls.
  required final AuthTransport transport,

  /// The source of "now", for resend countdowns.
  final Clock clock = DateTime.now,

  /// The step the flow starts on.
  final AuthStep<Object?> initial = const SignInStep(),

  /// Whether a complete code submits itself.
  final bool autoSubmitCode = true,
}) {
  /// Creates an environment.
  this;
}

/// The [AuthEnvironment] of the nearest `AuthScope` (or `AuthFlow`).
///
/// Overridden by `AuthScope`; reading it outside one is an error.
@Riverpod(keepAlive: true, dependencies: [])
AuthEnvironment authEnvironment(Ref ref) => throw StateError(
  'No AuthScope found. Wrap the auth UI in an AuthFlow or AuthScope.',
);

/// Replaces the app rules of one field of one form.
///
/// `null` (the default) keeps the rules from the config. Override it in a
/// `ProviderScope`, at the root or around part of the app:
///
/// ```dart
/// ProviderScope(
///   overrides: [
///     fieldRulesProvider((form: .signUp, field: 'password'))
///         .overrideWithValue([.minLength(12), .hasDigit(), .hasSymbol()]),
///   ],
///   child: AuthFlow(config: config, skin: skin),
/// )
/// ```
///
/// Built-in rules (the field kind's type checks) always stay.
@Riverpod(dependencies: [])
List<Rule>? fieldRules(Ref ref, FieldKey key) => null;

/// The fields of [form], with [fieldRulesProvider] overrides applied.
///
/// [watch] makes the caller rebuild when an override changes.
List<FieldSpec> resolveFields(
  Ref ref,
  AuthConfig<Object?> config,
  AuthFormId form, {
  bool watch = false,
}) => [
  for (final field in config.fieldsFor(form))
    switch (watch
        ? ref.watch(fieldRulesProvider((form: form, field: field.name)))
        : ref.read(fieldRulesProvider((form: form, field: field.name)))) {
      final rules? => field.withRules(rules),
      null => field,
    },
];

/// The flow machine of the nearest `AuthScope`.
@Riverpod(keepAlive: true, dependencies: [authEnvironment, fieldRules])
AuthMachine<Object?> authMachine(Ref ref) {
  final env = ref.watch(authEnvironmentProvider);
  final machine = AuthMachine<Object?>(
    config: env.config,
    transport: env.transport,
    clock: env.clock,
    initial: env.initial,
    fields: (form) => resolveFields(ref, env.config, form),
  );
  ref.onDispose(() => unawaited(machine.dispose()));
  return machine;
}

/// The current [AuthState] of the nearest `AuthScope`, as
/// `authStateProvider`.
///
/// Watch it to react to the flow, for example to redirect with go_router;
/// send events with `ref.read(authStateProvider.notifier).dispatch(...)`.
@Riverpod(keepAlive: true, dependencies: [authMachine])
class AuthStateNotifier extends _$AuthStateNotifier {
  @override
  AuthState<Object?> build() {
    final machine = ref.watch(authMachineProvider);
    final subscription = machine.states.listen((next) => state = next);
    ref.onDispose(() => unawaited(subscription.cancel()));
    return machine.state;
  }

  /// Sends [event] to the flow.
  Future<AuthState<Object?>> dispatch(AuthEvent event) =>
      ref.read(authMachineProvider).dispatch(event);
}
