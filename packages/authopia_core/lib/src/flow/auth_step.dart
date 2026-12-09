import 'package:collection/collection.dart';

import '../config/auth_config.dart';
import '../config/identifier.dart';
import '../validation/form_snapshot.dart';
import '../values/otp_code.dart';

/// Where the user is in the auth flows. The view shows the current step;
/// the package never pushes routes.
///
/// Steps without a session extend `AuthStep<Never>`, so they are constants
/// that fit any session type `S`.
sealed class AuthStep<S> {
  const AuthStep();

  List<Object?> get _props => switch (this) {
    SignInStep(:final prefill) => [prefill],
    SignUpStep(:final index) => [index],
    ForgotPasswordStep() => const [],
    OtpStep(
      :final purpose,
      :final target,
      :final length,
      :final resendAvailableAt,
    ) =>
      [purpose, target, length, resendAvailableAt],
    NewPasswordStep(:final identifier, :final code, :final resetToken) => [
      identifier,
      code,
      resetToken,
    ],
    Authenticated(:final session) => [session],
  };

  @override
  bool operator ==(Object other) =>
      other is AuthStep &&
      other.runtimeType == runtimeType &&
      const DeepCollectionEquality().equals(_props, other._props);

  @override
  int get hashCode =>
      Object.hash(runtimeType, const DeepCollectionEquality().hash(_props));

  @override
  String toString() => '$runtimeType(${_props.join(', ')})';
}

/// The sign-in form.
final class const SignInStep({
  /// The identifier to pre-fill, after sign-up or a password reset.
  final String? prefill,
}) extends AuthStep<Never> {
  /// Creates the step.
  this;
}

/// The sign-up form.
final class const SignUpStep([
  /// Which sign-up step; always 0 for now.
  final int index = 0,
]) extends AuthStep<Never> {
  /// Creates the step.
  this;
}

/// The form asking whose password to reset.
final class const ForgotPasswordStep() extends AuthStep<Never> {
  /// Creates the step.
  this;
}

/// Entering a one-time code.
final class const OtpStep(
  /// Why the code was sent; decides which endpoint checks it.
  final OtpPurpose purpose,

  /// Where the code went, for display. For a sign-in challenge, whatever
  /// the server said (possibly masked, possibly empty).
  final String target, {

  /// The number of digits.
  required final int length,

  /// When the user may ask for a new code, or `null` if the code cannot be
  /// resent (no resend endpoint).
  final DateTime? resendAvailableAt,
}) extends AuthStep<Never> {
  /// Creates the step.
  this;
}

/// Choosing a new password after a reset code.
final class const NewPasswordStep(
  /// Whose password is being reset.
  final Identifier identifier,

  /// The code the user entered.
  final OtpCode code,

  /// The token from `verifyReset`, if that endpoint is used.
  final String? resetToken,
) extends AuthStep<Never> {
  /// Creates the step.
  this;
}

/// Signed in. Where the flow ends; the app takes over from here.
///
/// Equality compares [session] only.
final class const Authenticated<S>(
  /// The app's session, as parsed by its endpoint.
  final S session, {

  /// What the user entered to get here, for remember-me or biometric
  /// sign-in. `null` when the flow did not see it (an app-chosen initial
  /// step).
  final AuthCredentials? credentials,
}) extends AuthStep<S> {
  /// Creates the step.
  this;
}

/// Who signed in and what else they entered, for remember-me or analytics.
///
/// **Never holds the password:** password fields are left out of [form].
/// For biometric sign-in, store the session's refresh token in secure
/// storage behind a biometric check rather than replaying a password; a
/// stored password must be rewritten on every password change and leaks a
/// reusable secret if the device is compromised.
final class const AuthCredentials(
  /// Who signed in.
  final Identifier identifier, {

  /// The other fields of the form they submitted (canonical values),
  /// without password fields.
  final FormSnapshot form = FormSnapshot.empty,

  /// The form they submitted, even when a code step came in between:
  /// [AuthFormId.signUp] for a new account (to welcome them),
  /// [AuthFormId.newPassword] after a reset that signs in, and
  /// [AuthFormId.signIn] otherwise.
  final AuthFormId origin = AuthFormId.signIn,
}) {
  /// Creates credentials.
  this;

  @override
  String toString() => 'AuthCredentials($identifier)';
}

/// Why a one-time code was sent. Each purpose has its own verify and
/// resend endpoint, chosen by an exhaustive switch.
sealed class OtpPurpose {
  const OtpPurpose();

  List<Object?> get _props => switch (this) {
    VerifySignUp(:final identifier) => [identifier],
    SignInChallenge(:final challengeId) => [challengeId],
    ResetPassword(:final identifier) => [identifier],
  };

  @override
  bool operator ==(Object other) =>
      other is OtpPurpose &&
      other.runtimeType == runtimeType &&
      const DeepCollectionEquality().equals(_props, other._props);

  @override
  int get hashCode =>
      Object.hash(runtimeType, const DeepCollectionEquality().hash(_props));

  @override
  String toString() => '$runtimeType(${_props.join(', ')})';
}

/// Verifying a new account (after sign-up, or a sign-in of an unverified
/// account).
final class const VerifySignUp(
  /// The account's identifier.
  final Identifier identifier,
) extends OtpPurpose {
  /// Creates the purpose.
  this;
}

/// The second factor of a sign-in.
final class const SignInChallenge(
  /// The challenge id from the sign-in response.
  final String challengeId,
) extends OtpPurpose {
  /// Creates the purpose.
  this;
}

/// Resetting a forgotten password.
final class const ResetPassword(
  /// Whose password is being reset.
  final Identifier identifier,
) extends OtpPurpose {
  /// Creates the purpose.
  this;
}
