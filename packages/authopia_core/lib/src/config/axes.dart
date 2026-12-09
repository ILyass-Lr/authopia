// The independent axes of an auth config besides the identifier kind:
// sign-up verification, sign-in second factor and password reset. Each is
// chosen on its own; there is no type per combination.

/// Where a one-time password is sent.
enum OtpChannel {
  /// To an email address.
  email,

  /// To a phone number, by SMS.
  sms,

  /// To the identifier itself: email for an email, SMS for a phone number.
  sameAsIdentifier,
}

/// Settings shared by every OTP variant.
abstract interface class OtpSettings {
  /// The number of digits in a code.
  int get length;

  /// How long the user waits before they may ask for a new code.
  Duration get resendAfter;
}

const _defaultResendAfter = Duration(seconds: 60);

/// How a new account is verified after sign-up.
sealed class SignUpVerification {
  const SignUpVerification();

  /// A code sent over [channel]. See [OtpSignUpVerification].
  const factory SignUpVerification.otp({
    OtpChannel channel,
    int length,
    Duration resendAfter,
    bool signInAfter,
  }) = OtpSignUpVerification;

  /// Not verified: sign-up goes straight on.
  static const SignUpVerification none = NoSignUpVerification();
}

/// Sign-up is not verified.
final class const NoSignUpVerification() extends SignUpVerification {
  /// Creates the no-verification variant; prefer [SignUpVerification.none].
  this;
}

/// Sign-up is verified with a code sent over [channel].
final class const OtpSignUpVerification({
  /// Where the code goes.
  final OtpChannel channel = OtpChannel.sameAsIdentifier,
  @override final int length = 6,
  @override final Duration resendAfter = _defaultResendAfter,

  /// When the verify endpoint returns no session, sign in right away with
  /// the identifier and password the user already typed, instead of asking
  /// for them again. If that sign-in fails, the user lands on sign-in with
  /// the identifier filled in.
  final bool signInAfter = false,
}) extends SignUpVerification implements OtpSettings {
  /// Creates OTP verification.
  this;
}

/// Whether sign-in may require a second step after the password.
sealed class SecondFactor {
  const SecondFactor();

  /// The server may answer the password with a code challenge. See
  /// [OtpSecondFactor].
  const factory SecondFactor.otp({int length, Duration resendAfter}) =
      OtpSecondFactor;

  /// Sign-in ends with the password.
  static const SecondFactor none = NoSecondFactor();
}

/// Sign-in has no second step.
final class const NoSecondFactor() extends SecondFactor {
  /// Creates the no-second-factor variant; prefer [SecondFactor.none].
  this;
}

/// The server may answer a correct password with a code challenge instead
/// of a session. The server picks the channel and when to challenge.
final class const OtpSecondFactor({
  @override final int length = 6,
  @override final Duration resendAfter = _defaultResendAfter,
}) extends SecondFactor implements OtpSettings {
  /// Creates an OTP second factor.
  this;
}

/// How users who forgot their password get back in.
sealed class ForgotPassword {
  const ForgotPassword();

  /// A code sent over [channel], then a new password. See
  /// [OtpForgotPassword].
  const factory ForgotPassword.otp({
    OtpChannel channel,
    int length,
    Duration resendAfter,
  }) = OtpForgotPassword;

  /// The app offers no password reset.
  static const ForgotPassword none = NoForgotPassword();
}

/// No password reset.
final class const NoForgotPassword() extends ForgotPassword {
  /// Creates the no-reset variant; prefer [ForgotPassword.none].
  this;
}

/// Password reset with a code sent over [channel], then a new password.
final class const OtpForgotPassword({
  /// Where the code goes.
  final OtpChannel channel = OtpChannel.sameAsIdentifier,
  @override final int length = 6,
  @override final Duration resendAfter = _defaultResendAfter,
}) extends ForgotPassword implements OtpSettings {
  /// Creates OTP password reset.
  this;
}
