import 'endpoint.dart';
import 'requests.dart';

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
}) {
  /// Creates the endpoint set.
  this;

  /// Every set endpoint, by parameter name, for checks that only read
  /// [Endpoint.method] and [Endpoint.path].
  Map<String, Endpoint<Object?, Object?>> get all => {
    'signIn': signIn,
    'verifySignInChallenge': ?verifySignInChallenge,
    'resendSignInChallenge': ?resendSignInChallenge,
    'signUp': ?signUp,
    'verifySignUp': ?verifySignUp,
    'resendSignUpOtp': ?resendSignUpOtp,
    'requestReset': ?requestReset,
    'verifyReset': ?verifyReset,
    'resetPassword': ?resetPassword,
  };
}
