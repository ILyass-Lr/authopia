import 'dart:async';

import 'package:collection/collection.dart';

import '../config/auth_config.dart';
import '../config/auth_endpoints.dart';
import '../config/axes.dart';
import '../config/endpoint.dart';
import '../config/field_spec.dart';
import '../config/form_validation.dart';
import '../config/identifier.dart';
import '../config/requests.dart';
import '../transport/auth_transport.dart';
import '../transport/default_failure.dart';
import '../validation/field_error.dart';
import '../validation/form_snapshot.dart';
import '../validation/rule.dart';
import '../values/otp_code.dart';
import 'auth_event.dart';
import 'auth_failure.dart';
import 'auth_state.dart';
import 'auth_step.dart';

/// Returns the fields of a form. Lets the Flutter layer apply per-form rule
/// overrides; defaults to `AuthConfig.fieldsFor`.
typedef FieldsResolver = List<FieldSpec> Function(AuthFormId form);

/// Runs the auth flows of an [AuthConfig]: validates forms, calls the
/// endpoints through an [AuthTransport] and moves between [AuthStep]s.
///
/// Pure Dart and UI-free. The view renders [state] and sends user actions
/// to [dispatch]; it never navigates on its own, so it cannot reach a step
/// no transition leads to.
///
/// ```dart
/// final machine = AuthMachine(config: config, transport: HttpAuthTransport());
/// machine.states.listen(render);
/// await machine.dispatch(.submit({'email': email, 'password': password}));
/// ```
final class AuthMachine<S>({
  /// The flows to run.
  required final AuthConfig<S> config,

  /// Sends the HTTP calls.
  required final AuthTransport transport,
  FieldsResolver? fields,

  /// The source of "now", for resend cooldowns.
  final Clock clock = DateTime.now,
  AuthStep<S> initial = const SignInStep(),
}) {
  /// Creates a machine on [initial] (sign-in by default). [fields] defaults
  /// to the config's own fields.
  this;

  /// The fields of each form, overrides included.
  final FieldsResolver fields = fields ?? config.fieldsFor;

  final StreamController<AuthState<S>> _states = StreamController.broadcast(
    sync: true,
  );

  AuthState<S> _state = AuthState(initial);

  // Bumped whenever a call starts or is abandoned; a response whose epoch is
  // no longer current is dropped. This also covers transports that ignore
  // cancellation.
  int _epoch = 0;

  // The signal of the call in flight, cancelled when the flow abandons it.
  CancelSignal? _inFlight;

  // What the user last entered (identifier, password, form), for
  // Authenticated.credentials and the sign-in that follows verification.
  AuthCredentials? _entered;

  // The password the user typed, kept only for the sign-in that follows
  // verification and dropped once signed in. Never exposed.
  String? _enteredPassword;

  // The step that sent the current code: back from a code step returns
  // there (an unverified sign-in returns to sign-in, not to sign-up).
  AuthStep<S>? _codeOrigin;

  /// The current state.
  AuthState<S> get state => _state;

  /// Every new state, including the busy state while a call is in flight.
  Stream<AuthState<S>> get states => _states.stream;

  /// Handles [event] and returns the state it leads to.
  ///
  /// Events that do not apply to the current step are ignored, as is
  /// anything but [GoBack] and [GoToSignIn] while a call is in flight.
  Future<AuthState<S>> dispatch(AuthEvent event) async {
    final step = _state.step;
    if (_states.isClosed || step is Authenticated) return _state;

    // Leaving a step always works, even mid-call; everything else waits.
    if (event is GoBack) {
      if (_backTarget(step) case final target?) _cancelAndGo(target);
      return _state;
    }
    if (event is GoToSignIn) {
      if (step is! SignInStep) _cancelAndGo(const SignInStep());
      return _state;
    }
    if (_state.busy) return _state;

    return switch ((step, event)) {
      (SignInStep(), SubmitForm(:final input)) => _signIn(input),
      (SignInStep(), GoToSignUp()) when config.signUp != null => _go(
        const SignUpStep(),
      ),
      (SignInStep(), GoToForgotPassword())
          when config.forgotPassword is OtpForgotPassword =>
        _go(const ForgotPasswordStep()),
      (SignUpStep(), SubmitForm(:final input)) => _signUp(input),
      (ForgotPasswordStep(), SubmitForm(:final input)) => _requestReset(input),
      (final OtpStep step, SubmitCode(:final code)) => _verify(step, code),
      (final OtpStep step, ResendCode()) => _resend(step),
      (final NewPasswordStep step, SubmitForm(:final input)) => _resetPassword(
        step,
        input,
      ),
      _ => Future.value(_state),
    };
  }

  /// Abandons any flow and returns to sign-in, also from [Authenticated]
  /// (for example after the app signs the user out).
  void restart() {
    _entered = null;
    _enteredPassword = null;
    _cancelAndGo(const SignInStep());
  }

  /// Stops the machine: cancels a call in flight, and later events are
  /// ignored.
  Future<void> dispose() {
    _abandonCall();
    return _states.close();
  }

  // Transitions.

  Future<AuthState<S>> _signIn(Map<String, String> input) async {
    final values = _validate(AuthFormId.signIn, input);
    if (values == null) return _state;
    final (identifier, password) = _identity(AuthFormId.signIn, values);
    _remember(AuthFormId.signIn, identifier, password, values);
    return _submitSignIn(identifier, password!, values);
  }

  /// Signs in. [afterVerification]: the automatic sign-in that follows a
  /// verified sign-up code; on failure it lands on sign-in instead of
  /// staying on the code step.
  Future<AuthState<S>> _submitSignIn(
    Identifier identifier,
    String password,
    FormSnapshot form, {
    bool afterVerification = false,
  }) async {
    final endpoints = config.endpoints;
    final outcome = await _call(
      AuthCall.signIn,
      endpoints.signIn,
      SignInRequest(identifier, password, form: form),
    );

    if (outcome case _Failed(:final failure)) {
      if (afterVerification) {
        _emit(
          AuthState(
            SignInStep(prefill: identifier.value),
            notice: AuthNotice.accountVerified,
            failure: failure,
          ),
        );
        return _state;
      }
      if (failure is AccountNotVerified) {
        if (config.signUp?.verification case final OtpSignUpVerification otp) {
          return _verifyUnverifiedAccount(identifier, otp);
        }
      }
    }
    return _finish(outcome, (body) {
      if (config.signIn.secondFactor case final OtpSecondFactor otp) {
        final challenge = switch (body) {
          final body? => endpoints.signInChallenge?.call(body),
          null => null,
        };
        if (challenge != null) {
          return _otpState(
            SignInChallenge(challenge.id),
            challenge.target ?? '',
            otp,
            canResend: endpoints.resendSignInChallenge != null,
          );
        }
      }
      return AuthState(
        Authenticated(
          credentials: _entered,
          _parse(endpoints.signIn.parse!, body),
        ),
      );
    });
  }

  Future<AuthState<S>> _verifyUnverifiedAccount(
    Identifier identifier,
    OtpSignUpVerification otp,
  ) async {
    final target = _codeTarget(identifier, otp.channel, null);
    final resend = config.endpoints.resendSignUpOtp;
    AuthFailure? failure;
    if (resend != null) {
      final outcome = await _call(
        AuthCall.resendSignUpOtp,
        resend,
        ResendSignUpOtpRequest(identifier, target),
      );
      if (outcome is _Stale) return _state;
      // A failed resend still leads to the code step: an earlier code may
      // still work, and the step can resend again.
      if (outcome case _Failed(failure: final f)) failure = f;
    }
    _emit(
      _otpState(
        VerifySignUp(identifier),
        target,
        otp,
        canResend: resend != null,
        failure: failure,
      ),
    );
    return _state;
  }

  Future<AuthState<S>> _signUp(Map<String, String> input) async {
    final signUp = config.signUp;
    final endpoint = config.endpoints.signUp;
    if (signUp == null || endpoint == null) return _state;
    final values = _validate(AuthFormId.signUp, input);
    if (values == null) return _state;
    final (identifier, password) = _identity(AuthFormId.signUp, values);
    _remember(AuthFormId.signUp, identifier, password, values);
    final outcome = await _call(
      AuthCall.signUp,
      endpoint,
      SignUpRequest(identifier, password!, values),
    );
    return _finish(
      outcome,
      (body) => switch (signUp.verification) {
        final OtpSignUpVerification otp => _otpState(
          VerifySignUp(identifier),
          _codeTarget(identifier, otp.channel, values),
          otp,
          canResend: config.endpoints.resendSignUpOtp != null,
        ),
        NoSignUpVerification() => _sessionOrSignIn(
          endpoint,
          body,
          identifier,
          AuthNotice.accountCreated,
        ),
      },
    );
  }

  Future<AuthState<S>> _requestReset(Map<String, String> input) async {
    final endpoint = config.endpoints.requestReset;
    if (config.forgotPassword case final OtpForgotPassword otp
        when endpoint != null) {
      final values = _validate(AuthFormId.forgotPassword, input);
      if (values == null) return _state;
      final (identifier, _) = _identity(AuthFormId.forgotPassword, values);
      final outcome = await _call(
        AuthCall.requestReset,
        endpoint,
        RequestResetRequest(identifier),
      );
      return _finish(
        outcome,
        (_) => _otpState(
          ResetPassword(identifier),
          identifier.value,
          otp,
          canResend: true,
        ),
      );
    }
    return _state;
  }

  Future<AuthState<S>> _verify(OtpStep step, String input) async {
    final code = OtpCode.tryParse(input.trim(), length: step.length);
    if (code == null) {
      _emit(
        AuthState(step, fieldErrors: {'code': InvalidOtpCode(step.length)}),
      );
      return _state;
    }
    final endpoints = config.endpoints;
    switch (step.purpose) {
      case VerifySignUp(:final identifier):
        final endpoint = endpoints.verifySignUp!;
        final outcome = await _call(
          AuthCall.verifySignUp,
          endpoint,
          VerifySignUpRequest(identifier, step.target, code),
        );
        final entered = _entered;
        final password = _enteredPassword;
        final signInAfter = switch (config.signUp?.verification) {
          OtpSignUpVerification(:final signInAfter) => signInAfter,
          _ => false,
        };
        if (outcome is _Succeeded &&
            endpoint.parse == null &&
            signInAfter &&
            entered != null &&
            password != null &&
            entered.identifier == identifier) {
          return _submitSignIn(
            identifier,
            password,
            entered.form,
            afterVerification: true,
          );
        }
        return _finish(
          outcome,
          (body) => _sessionOrSignIn(
            endpoint,
            body,
            identifier,
            AuthNotice.accountVerified,
          ),
        );
      case SignInChallenge(:final challengeId):
        final endpoint = endpoints.verifySignInChallenge!;
        final outcome = await _call(
          AuthCall.verifySignInChallenge,
          endpoint,
          VerifyChallengeRequest(challengeId, code),
        );
        return _finish(
          outcome,
          (body) => AuthState(
            Authenticated(credentials: _entered, _parse(endpoint.parse!, body)),
          ),
        );
      case ResetPassword(:final identifier):
        final endpoint = endpoints.verifyReset;
        if (endpoint == null) {
          // The backend checks the code together with the new password.
          _emit(AuthState(NewPasswordStep(identifier, code, null)));
          return _state;
        }
        final outcome = await _call(
          AuthCall.verifyReset,
          endpoint,
          VerifyResetRequest(identifier, code),
        );
        return _finish(
          outcome,
          (body) => AuthState(
            NewPasswordStep(identifier, code, switch (endpoint.parse) {
              final parse? => _parse(parse, body),
              null => null,
            }),
          ),
        );
    }
  }

  Future<AuthState<S>> _resend(OtpStep step) async {
    final availableAt = step.resendAvailableAt;
    if (availableAt == null || clock().isBefore(availableAt)) return _state;
    final endpoints = config.endpoints;
    final (outcome, otp) = switch (step.purpose) {
      VerifySignUp(:final identifier) => (
        await _call(
          AuthCall.resendSignUpOtp,
          endpoints.resendSignUpOtp!,
          ResendSignUpOtpRequest(identifier, step.target),
        ),
        config.signUp!.verification as OtpSettings,
      ),
      SignInChallenge(:final challengeId) => (
        await _call(
          AuthCall.resendSignInChallenge,
          endpoints.resendSignInChallenge!,
          ResendChallengeRequest(challengeId),
        ),
        config.signIn.secondFactor as OtpSettings,
      ),
      ResetPassword(:final identifier) => (
        await _call(
          AuthCall.requestReset,
          endpoints.requestReset!,
          RequestResetRequest(identifier),
        ),
        config.forgotPassword as OtpSettings,
      ),
    };
    return _finish(
      outcome,
      (_) => _otpState(
        step.purpose,
        step.target,
        otp,
        canResend: true,
        notice: AuthNotice.codeSent,
      ),
    );
  }

  Future<AuthState<S>> _resetPassword(
    NewPasswordStep step,
    Map<String, String> input,
  ) async {
    final endpoint = config.endpoints.resetPassword;
    if (endpoint == null) return _state;
    final values = _validate(AuthFormId.newPassword, input);
    if (values == null) return _state;
    final passwordField = fields(AuthFormId.newPassword)
        .whereType<PasswordFieldSpec>()
        .first;
    _remember(
      AuthFormId.newPassword,
      step.identifier,
      values[passwordField.name],
      values,
    );
    final outcome = await _call(
      AuthCall.resetPassword,
      endpoint,
      ResetPasswordRequest(
        step.identifier,
        step.code,
        step.resetToken,
        values[passwordField.name]!,
      ),
    );
    return _finish(
      outcome,
      (body) => _sessionOrSignIn(
        endpoint,
        body,
        step.identifier,
        AuthNotice.passwordChanged,
      ),
    );
  }

  // Navigation without calls.

  AuthStep<S>? _backTarget(AuthStep<S> step) => switch (step) {
    SignInStep() || Authenticated() => null,
    SignUpStep() || ForgotPasswordStep() => const SignInStep(),
    OtpStep() when _codeOrigin != null => _codeOrigin,
    OtpStep(purpose: VerifySignUp()) => const SignUpStep(),
    OtpStep(purpose: SignInChallenge()) => const SignInStep(),
    OtpStep(purpose: ResetPassword()) => const ForgotPasswordStep(),
    // A code that was already used is not worth going back to.
    NewPasswordStep() => const ForgotPasswordStep(),
  };

  Future<AuthState<S>> _go(AuthStep<S> step) {
    _emit(AuthState(step));
    return Future.value(_state);
  }

  void _cancelAndGo(AuthStep<S> step) {
    _abandonCall();
    _emit(AuthState(step));
  }

  void _abandonCall() {
    _epoch++;
    _inFlight?.cancel();
    _inFlight = null;
  }

  // Helpers.

  void _emit(AuthState<S> next) {
    if (_states.isClosed || next == _state) return;
    // Signed in: the password has served its purpose.
    if (next.step is Authenticated) _enteredPassword = null;
    if (next.step is OtpStep && _state.step is! OtpStep) {
      _codeOrigin = _state.step;
    } else if (next.step is! OtpStep) {
      _codeOrigin = null;
    }
    _state = next;
    _states.add(next);
  }

  /// Keeps what the user entered: the public credentials (password fields
  /// stripped) and, privately, the password.
  void _remember(
    AuthFormId form,
    Identifier identifier,
    String? password,
    FormSnapshot values,
  ) {
    final passwordFields = {
      for (final field in fields(form))
        if (field is PasswordFieldSpec || field is ConfirmPasswordFieldSpec)
          field.name,
    };
    _entered = AuthCredentials(
      identifier,
      origin: form,
      form: FormSnapshot({
        for (final name in values.fields)
          if (!passwordFields.contains(name)) name: values[name]!,
      }),
    );
    _enteredPassword = password;
  }

  /// Validates [form]; on errors, shows them and returns `null`.
  FormSnapshot? _validate(AuthFormId form, Map<String, String> input) {
    final result = fields(form).validate(input);
    if (result.isValid) return result.values;
    _emit(AuthState(_state.step, fieldErrors: result.errors));
    return null;
  }

  /// The identifier and (if the form has one) the password of a valid
  /// form.
  (Identifier, String?) _identity(AuthFormId form, FormSnapshot values) {
    final formFields = fields(form);
    final identifierField = formFields.whereType<IdentifierFieldSpec>().first;
    final identifier = identifierField.identifier.identify(
      values[identifierField.name]!,
    )!;
    final password = switch (formFields
        .whereType<PasswordFieldSpec>()
        .firstOrNull) {
      final field? => values[field.name],
      null => null,
    };
    return (identifier, password);
  }

  /// Where a sign-up code goes: the identifier when its kind matches the
  /// channel, otherwise the sign-up text field with the channel's purpose.
  String _codeTarget(
    Identifier identifier,
    OtpChannel channel,
    FormSnapshot? signUpValues,
  ) {
    final matches = switch ((channel, identifier)) {
      (OtpChannel.sameAsIdentifier, _) ||
      (OtpChannel.email, EmailIdentifier()) ||
      (OtpChannel.sms, PhoneIdentifier()) => true,
      _ => false,
    };
    if (matches || signUpValues == null) return identifier.value;
    final purpose = channel == OtpChannel.email
        ? TextPurpose.email
        : TextPurpose.phone;
    final field = fields(AuthFormId.signUp)
        .whereType<TextFieldSpec>()
        .firstWhereOrNull((field) => field.purpose == purpose);
    return switch (field) {
      final field? => signUpValues[field.name] ?? identifier.value,
      null => identifier.value,
    };
  }

  AuthState<S> _otpState(
    OtpPurpose purpose,
    String target,
    OtpSettings otp, {
    required bool canResend,
    AuthNotice? notice,
    AuthFailure? failure,
  }) => AuthState(
    OtpStep(
      purpose,
      target,
      length: otp.length,
      resendAvailableAt: canResend ? clock().add(otp.resendAfter) : null,
    ),
    notice: notice,
    failure: failure,
  );

  /// A session when [endpoint] parses one; otherwise sign-in with [notice].
  AuthState<S> _sessionOrSignIn(
    Endpoint<Object?, S> endpoint,
    Json? body,
    Identifier identifier,
    AuthNotice notice,
  ) => switch (endpoint.parse) {
    final parse? => AuthState(
      Authenticated(credentials: _entered, _parse(parse, body)),
    ),
    null => AuthState(SignInStep(prefill: identifier.value), notice: notice),
  };

  static T _parse<T>(T Function(Json json) parse, Json? body) {
    if (body == null) {
      throw const FormatException('The response is not a JSON object.');
    }
    return parse(body);
  }

  /// Sends one call, showing the busy state meanwhile.
  Future<_Outcome> _call<Req>(
    AuthCall call,
    Endpoint<Req, Object?> endpoint,
    Req request,
  ) async {
    final epoch = ++_epoch;
    final cancel = _inFlight = CancelSignal();
    // Busy first: building the request may be asynchronous (device info),
    // and a second tap meanwhile must not start a second call.
    _emit(AuthState(_state.step, busy: true));
    try {
      // Only wait for mappers that are actually asynchronous: a synchronous
      // request goes out in the same microtask, as before.
      final body = switch (endpoint.body(request)) {
        final Future<Json> pending => await pending,
        final Json json => json,
      };
      final headers = switch (endpoint.headers?.call(request)) {
        final Future<Map<String, String>> pending => await pending,
        final Map<String, String> map => map,
        null => const <String, String>{},
      };
      if (epoch != _epoch) return const _Stale();
      final transportRequest = TransportRequest(
        call,
        endpoint.method,
        endpointUrl(config.endpoints.baseUrl, endpoint.path),
        body,
        headers: headers,
      );
      final response = await transport.send(transportRequest, cancel: cancel);
      if (epoch != _epoch) return const _Stale();
      if (response.isSuccess) {
        if ((endpoint.reject, response.body) case (
          final reject?,
          final body?,
        )) {
          if (reject(body) case final failure?) return _Failed(failure);
        }
        return _Succeeded(response.body);
      }
      return _Failed(
        config.endpoints.failure?.call(call, response) ??
            defaultFailure(call, response),
      );
    } on TransportException {
      return epoch == _epoch ? const _Failed(NetworkFailure()) : const _Stale();
    } catch (_) {
      // Anything else is a bug (in a body or headers mapper, a transport or
      // a failure mapper): stop being busy, then let it surface.
      if (epoch == _epoch) _emit(AuthState(_state.step));
      rethrow;
    } finally {
      if (identical(_inFlight, cancel)) _inFlight = null;
    }
  }

  /// Turns a call's outcome into the next state: [next] on success, the
  /// failure (or server field errors) on the same step otherwise.
  AuthState<S> _finish(
    _Outcome outcome,
    AuthState<S> Function(Json? body) next,
  ) {
    switch (outcome) {
      case _Stale():
        return _state;
      case _Failed(failure: ServerFieldErrors(:final errors)):
        _emit(AuthState(_state.step, fieldErrors: errors));
      case _Failed(:final failure):
        _emit(AuthState(_state.step, failure: failure));
      case _Succeeded(:final body):
        AuthState<S> result;
        try {
          result = next(body);
        } on Object {
          // The app's parse could not read the response.
          result = AuthState(_state.step, failure: const UnexpectedResponse());
        }
        _emit(result);
    }
    return _state;
  }
}

sealed class _Outcome {
  const _Outcome();
}

final class const _Succeeded(final Json? body) extends _Outcome;

final class const _Failed(final AuthFailure failure) extends _Outcome;

final class const _Stale() extends _Outcome;
