import '../flow/auth_failure.dart';
import '../transport/auth_transport.dart';
import 'endpoint.dart';
import 'requests.dart';

/// Names each endpoint of [AuthEndpoints]. Transport requests carry it, so
/// failure mappers and test fakes know which call they are looking at.
enum AuthCall {
  /// [AuthEndpoints.signIn].
  signIn,

  /// [AuthEndpoints.verifySignInChallenge].
  verifySignInChallenge,

  /// [AuthEndpoints.resendSignInChallenge].
  resendSignInChallenge,

  /// [AuthEndpoints.signUp].
  signUp,

  /// [AuthEndpoints.verifySignUp].
  verifySignUp,

  /// [AuthEndpoints.resendSignUpOtp].
  resendSignUpOtp,

  /// [AuthEndpoints.requestReset].
  requestReset,

  /// [AuthEndpoints.verifyReset].
  verifyReset,

  /// [AuthEndpoints.resetPassword].
  resetPassword,
}

/// Reads an error response as an [AuthFailure], or returns `null` to fall
/// back to the defaults (`defaultFailure`).
///
/// Most backends need one: their meaning is in a body code or in per-field
/// text, not in the status. A body code (Firebase, Supabase, most custom
/// APIs):
///
/// ```dart
/// failure: (call, response) => switch (response.body?['error']) {
///   'INVALID_LOGIN_CREDENTIALS' => const InvalidCredentials(),
///   'EMAIL_EXISTS' => const AccountExists(),
///   'EMAIL_NOT_VERIFIED' => const AccountNotVerified(),
///   _ => null,
/// },
/// ```
///
/// Per-field text (Laravel, Django):
///
/// ```dart
/// failure: (call, response) => switch (response) {
///   TransportResponse(statusCode: 422, body: {'errors': final Map errors}) =>
///     ServerFieldErrors({
///       for (final MapEntry(:key, :value) in errors.entries)
///         if (value case [final String first, ...])
///           key as String: ServerMessage(first),
///     }),
///   _ => null,
/// },
/// ```
typedef FailureMapper = AuthFailure? Function(
  AuthCall call,
  TransportResponse response,
);

/// The app's auth backend: one base URL and the endpoints the configured
/// flows call.
///
/// [S] is the app's session type (its DTO). Which of the optional endpoints
/// are needed depends on the config's axes; `AuthConfig` checks that every
/// needed one is set and names the missing ones.
final class AuthEndpoints<S>({
  /// The base every endpoint path is appended to.
  required final Uri baseUrl,

  /// Signs in with identifier and password. Its `parse` is required.
  required final Endpoint<SignInRequest, S> signIn,

  /// Reads a sign-in response as a second-factor challenge. Needed with
  /// `SecondFactor.otp`.
  final ChallengeParser? signInChallenge,

  /// Answers a sign-in challenge. Needed with `SecondFactor.otp`.
  final Endpoint<VerifyChallengeRequest, S>? verifySignInChallenge,

  /// Sends a new challenge code. Without it, the code cannot be resent.
  final Endpoint<ResendChallengeRequest, void>? resendSignInChallenge,

  /// Creates an account. Needed when the config has sign-up.
  final Endpoint<SignUpRequest, S>? signUp,

  /// Checks the sign-up code. Needed with `SignUpVerification.otp`.
  final Endpoint<VerifySignUpRequest, S>? verifySignUp,

  /// Sends a new sign-up code. Without it, the code cannot be resent.
  final Endpoint<ResendSignUpOtpRequest, void>? resendSignUpOtp,

  /// Sends a reset code. Needed with `ForgotPassword.otp`; also used to
  /// resend it.
  final Endpoint<RequestResetRequest, void>? requestReset,

  /// Checks the reset code and returns a reset token. Optional: without
  /// it, the code is checked by [resetPassword].
  final Endpoint<VerifyResetRequest, String>? verifyReset,

  /// Sets the new password. Needed with `ForgotPassword.otp`.
  final Endpoint<ResetPasswordRequest, S>? resetPassword,

  /// Reads error responses as failures. Runs before the defaults.
  final FailureMapper? failure,
}) {
  /// Creates the endpoint set.
  this;

  /// Every set endpoint, for code that only reads [Endpoint.method] and
  /// [Endpoint.path].
  Map<AuthCall, Endpoint<Object?, Object?>> get all => {
    AuthCall.signIn: signIn,
    AuthCall.verifySignInChallenge: ?verifySignInChallenge,
    AuthCall.resendSignInChallenge: ?resendSignInChallenge,
    AuthCall.signUp: ?signUp,
    AuthCall.verifySignUp: ?verifySignUp,
    AuthCall.resendSignUpOtp: ?resendSignUpOtp,
    AuthCall.requestReset: ?requestReset,
    AuthCall.verifyReset: ?verifyReset,
    AuthCall.resetPassword: ?resetPassword,
  };
}
