/// Something the user did, sent to the flow with `AuthMachine.dispatch`.
///
/// Events that do not apply to the current step are ignored, so double taps
/// and stale buttons are harmless. Use the factories through dot
/// shorthands: `machine.dispatch(.submit(values))`, `.back()`.
sealed class AuthEvent {
  const AuthEvent();

  /// Submits the current step's form. See [SubmitForm].
  const factory AuthEvent.submit(Map<String, String> input) = SubmitForm;

  /// Submits a one-time code. See [SubmitCode].
  const factory AuthEvent.submitCode(String code) = SubmitCode;

  /// Asks for a new code. See [ResendCode].
  const factory AuthEvent.resendCode() = ResendCode;

  /// Opens sign-up. See [GoToSignUp].
  const factory AuthEvent.goToSignUp() = GoToSignUp;

  /// Opens password reset. See [GoToForgotPassword].
  const factory AuthEvent.goToForgotPassword() = GoToForgotPassword;

  /// Abandons the current flow. See [GoToSignIn].
  const factory AuthEvent.goToSignIn() = GoToSignIn;

  /// Goes back one step. See [GoBack].
  const factory AuthEvent.back() = GoBack;
}

/// Submits the form of the current step: sign-in, sign-up, forgot password
/// or new password.
final class const SubmitForm(
  /// The raw field values, by field name.
  final Map<String, String> input,
) extends AuthEvent {
  /// Creates the event.
  this;
}

/// Submits the code on an OTP step.
final class const SubmitCode(
  /// The code as typed.
  final String code,
) extends AuthEvent {
  /// Creates the event.
  this;
}

/// Asks for a new code on an OTP step. Ignored before the step's
/// `resendAvailableAt`.
final class const ResendCode() extends AuthEvent {
  /// Creates the event.
  this;
}

/// From sign-in, opens sign-up (if the config has one).
final class const GoToSignUp() extends AuthEvent {
  /// Creates the event.
  this;
}

/// From sign-in, opens password reset (if the config has one).
final class const GoToForgotPassword() extends AuthEvent {
  /// Creates the event.
  this;
}

/// From any step before sign-in completes, returns to sign-in. Cancels a
/// call in flight.
final class const GoToSignIn() extends AuthEvent {
  /// Creates the event.
  this;
}

/// Goes to the step that leads to this one. Cancels a call in flight.
/// Ignored on sign-in, which has nothing before it.
final class const GoBack() extends AuthEvent {
  /// Creates the event.
  this;
}
