import 'dart:async';

import 'package:authopia_core/authopia_core.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import 'form_controller.dart';
import 'otp_controller.dart';

/// Identifies one field of one form, for rule overrides.
typedef FieldKey = ({AuthFormId form, String field});

/// Runs the auth flows of a config for the UI: the flow machine, one
/// [AuthFormController] per form and the [OtpController].
///
/// A [ValueListenable] of the current [AuthState]: listen to it to react to
/// the flow, or hand it to go_router as `refreshListenable`.
///
/// `AuthScope` and `AuthFlow` create one for you. Create it yourself when
/// something above the auth UI needs it (routing, a splash screen); then
/// you dispose it.
///
/// ```dart
/// final auth = AuthController(config: config, transport: HttpAuthTransport());
/// final router = GoRouter(
///   refreshListenable: auth,
///   redirect: (_, _) => auth.value.step is Authenticated ? '/home' : null,
///   ...
/// );
/// ```
class AuthController<S> extends ChangeNotifier
    implements ValueListenable<AuthState<S>> {
  /// Creates a controller over [config].
  AuthController({
    required this.config,
    required AuthTransport transport,
    this.clock = DateTime.now,
    AuthStep<S> initial = const SignInStep(),
    this.autoSubmitCode = true,
    Map<FieldKey, String> initialValues = const {},
  }) : initialValues = Map.unmodifiable(initialValues) {
    _machine = AuthMachine<S>(
      config: config,
      transport: transport,
      clock: clock,
      initial: initial,
      fields: fieldsFor,
    );
    _subscription = _machine.states.listen((_) => notifyListeners());
  }

  /// The flows being run.
  final AuthConfig<S> config;

  /// The source of "now", for resend countdowns.
  final Clock clock;

  /// Whether a complete code submits itself.
  final bool autoSubmitCode;

  /// Values fields start with, by form and field (`'true'` for a ticked
  /// checkbox, ISO for a date), for example a remembered email read from
  /// storage before creating the controller. A sign-in `prefill` wins over
  /// the identifier's initial value.
  final Map<FieldKey, String> initialValues;

  late final AuthMachine<S> _machine;
  late final StreamSubscription<AuthState<S>> _subscription;
  final Map<AuthFormId, AuthFormController> _forms = {};
  OtpController? _otp;
  Map<FieldKey, List<Rule>> _ruleOverrides = const {};
  bool _disposed = false;

  /// The current state of the flows.
  @override
  AuthState<S> get value => _machine.state;

  /// Sends [event] to the flows.
  Future<AuthState<S>> dispatch(AuthEvent event) => _machine.dispatch(event);

  /// Abandons any flow and returns to sign-in (for example after sign-out).
  void restart() => _machine.restart();

  /// Rules that replace a field's app rules, by form and field. Built-in
  /// rules are kept. Set by `AuthScope` from the nearest `AuthRuleOverrides`.
  Map<FieldKey, List<Rule>> get ruleOverrides => _ruleOverrides;

  set ruleOverrides(Map<FieldKey, List<Rule>> overrides) {
    if (const DeepCollectionEquality().equals(overrides, _ruleOverrides)) {
      return;
    }
    _ruleOverrides = Map.unmodifiable(overrides);
    for (final form in _forms.values) {
      form.refreshFields();
    }
  }

  /// The fields of [form], with [ruleOverrides] applied.
  List<FieldSpec> fieldsFor(AuthFormId form) => [
    for (final field in config.fieldsFor(form))
      switch (_ruleOverrides[(form: form, field: field.name)]) {
        final rules? => field.withRules(rules),
        null => field,
      },
  ];

  /// The controller of [form], kept for the life of this controller so
  /// going back finds the form as the user left it.
  AuthFormController form(AuthFormId form) =>
      _forms.putIfAbsent(form, () => AuthFormController(this, form));

  /// The controller of the code input.
  OtpController get otp => _otp ??= OtpController(this);

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_subscription.cancel());
    for (final form in _forms.values) {
      form.dispose();
    }
    _otp?.dispose();
    unawaited(_machine.dispose());
    super.dispose();
  }
}
