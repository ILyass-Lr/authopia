import '../validation/form_snapshot.dart';
import '../values/otp_code.dart';
import 'identifier.dart';

// What each endpoint's `body` mapper receives. All values are validated and
// canonical: identifiers are parsed, codes have the configured length.

/// Sign-in with a password.
final class const SignInRequest(
  /// Who is signing in.
  final Identifier identifier,

  /// The password, as typed.
  final String password, {

  /// Every sign-in field's canonical value, by name, including
  /// `SignInConfig.extraFields` (such as a remember-me checkbox). After an
  /// automatic sign-in that follows sign-up, the sign-up form's values.
  final FormSnapshot form = FormSnapshot.empty,
}) {
  /// Creates a sign-in request.
  this;
}

/// Account creation.
final class const SignUpRequest(
  /// The new account's identifier.
  final Identifier identifier,

  /// The chosen password.
  final String password,

  /// Every sign-up field's canonical value, by field name, for the app's
  /// DTO to pick from.
  final FormSnapshot form,
) {
  /// Creates a sign-up request.
  this;
}

/// Checking the code sent after sign-up.
final class const VerifySignUpRequest(
  /// The new account's identifier.
  final Identifier identifier,

  /// The email address or phone number the code was sent to.
  final String target,

  /// The code the user entered.
  final OtpCode code,
) {
  /// Creates a sign-up verification request.
  this;
}

/// Asking for a new sign-up code.
final class const ResendSignUpOtpRequest(
  /// The new account's identifier.
  final Identifier identifier,

  /// The email address or phone number to send the code to.
  final String target,
) {
  /// Creates a resend request.
  this;
}

/// Answering a sign-in challenge.
final class const VerifyChallengeRequest(
  /// The challenge id from the sign-in response.
  final String challengeId,

  /// The code the user entered.
  final OtpCode code,
) {
  /// Creates a challenge verification request.
  this;
}

/// Asking for a new sign-in challenge code.
final class const ResendChallengeRequest(
  /// The challenge id from the sign-in response.
  final String challengeId,
) {
  /// Creates a resend request.
  this;
}

/// Starting a password reset: send a code to the user.
final class const RequestResetRequest(
  /// Whose password to reset.
  final Identifier identifier,
) {
  /// Creates a reset request.
  this;
}

/// Checking the reset code before asking for a new password.
final class const VerifyResetRequest(
  /// Whose password is being reset.
  final Identifier identifier,

  /// The code the user entered.
  final OtpCode code,
) {
  /// Creates a reset verification request.
  this;
}

/// Setting the new password.
///
/// Carries both the [code] and the [resetToken], so it fits backends that
/// verify the code first and hand out a token (`verifyReset` set) as well
/// as backends that take everything in one call (`verifyReset` unset, so
/// [resetToken] is `null`).
final class const ResetPasswordRequest(
  /// Whose password is being reset.
  final Identifier identifier,

  /// The code the user entered.
  final OtpCode code,

  /// The token returned by `verifyReset`, if that endpoint is used.
  final String? resetToken,

  /// The new password.
  final String password,
) {
  /// Creates a password reset request.
  this;
}
