import 'package:authopia_core/authopia_core.dart';

import 'pairwise.dart';

/// What users identify themselves with.
enum IdentifierAxis {
  /// `IdentifierSpec.email()`.
  email,

  /// `IdentifierSpec.phone(defaultRegion: 'MA')`.
  phone,

  /// `IdentifierSpec.emailOrPhone(defaultRegion: 'MA')`.
  emailOrPhone,
}

/// Whether there is sign-up, and how it is verified.
enum SignUpAxis {
  /// No sign-up.
  off,

  /// Sign-up without a code.
  noVerification,

  /// A code by email.
  otpEmail,

  /// A code by SMS.
  otpSms,

  /// A code to the identifier.
  otpSameAsIdentifier,
}

/// Whether sign-in may ask for a code.
enum SecondFactorAxis {
  /// Password only.
  off,

  /// The server may answer with a challenge.
  otp,
}

/// Whether there is password reset, and where its code goes.
enum ForgotPasswordAxis {
  /// No reset.
  off,

  /// A code by email.
  otpEmail,

  /// A code by SMS.
  otpSms,

  /// A code to the identifier.
  otpSameAsIdentifier,
}

/// The session type of matrix configs.
final class const MatrixSession(
  /// The token from the response.
  final String token,
) {
  /// Creates a session.
  this;

  @override
  bool operator ==(Object other) =>
      other is MatrixSession && other.token == token;

  @override
  int get hashCode => token.hashCode;

  @override
  String toString() => 'MatrixSession($token)';
}

/// The password every matrix input uses; it passes the strong policy.
const matrixPassword = 'Str0ng!pass';

/// One combination of auth options, with a config that runs it and the
/// inputs to drive it.
///
/// Matrix endpoints answer in fixed JSON shapes: a session is
/// `{"token": …}`, a challenge `{"challengeId": …}`, a reset token
/// `{"resetToken": …}`. Errors use `{"error": "bad_credentials" |
/// "not_verified" | "wrong_code"}`.
final class MatrixCase({
  /// The identifier kind.
  required final IdentifierAxis identifier,

  /// Sign-up and its verification.
  required final SignUpAxis signUp,

  /// The sign-in second factor.
  required final SecondFactorAxis secondFactor,

  /// Password reset and its channel.
  required final ForgotPasswordAxis forgotPassword,

  /// Whether reset checks the code first (and returns a token) or takes
  /// code and password in one call.
  required final bool verifyReset,

  /// Whether the resend endpoints exist.
  required final bool resend,

  /// Whether sign-up, verification and reset return a session (or send the
  /// user to sign in).
  required final bool sessionAfter,
}) {
  /// Creates a case.
  this;

  /// A case from one row of the axes, as [pairwise] returns them.
  factory fromAxes(Map<String, Object> row) => MatrixCase(
    identifier: row['identifier']! as IdentifierAxis,
    signUp: row['signUp']! as SignUpAxis,
    secondFactor: row['secondFactor']! as SecondFactorAxis,
    forgotPassword: row['forgotPassword']! as ForgotPasswordAxis,
    verifyReset: row['verifyReset']! as bool,
    resend: row['resend']! as bool,
    sessionAfter: row['sessionAfter']! as bool,
  );

  /// A readable label, for test names.
  String get name => [
    identifier.name,
    'signUp ${signUp.name}',
    if (secondFactor == SecondFactorAxis.otp) '2fa',
    'reset ${forgotPassword.name}',
    if (verifyReset) 'verifyReset',
    if (resend) 'resend',
    if (sessionAfter) 'session' else 'signIn after',
  ].join(' · ');

  /// Whether sign-up sends a code.
  bool get verifiesSignUp => switch (signUp) {
    SignUpAxis.otpEmail ||
    SignUpAxis.otpSms ||
    SignUpAxis.otpSameAsIdentifier => true,
    SignUpAxis.off || SignUpAxis.noVerification => false,
  };

  /// The name of the identifier field.
  String get identifierField => switch (identifier) {
    IdentifierAxis.email => 'email',
    IdentifierAxis.phone => 'phone',
    IdentifierAxis.emailOrPhone => 'identifier',
  };

  /// What the user types as identifier.
  String get identifierInput =>
      identifier == IdentifierAxis.phone ? '0612345678' : 'user@example.test';

  // A code channel the identifier cannot receive needs its own field.
  bool get _contactEmail =>
      signUp == SignUpAxis.otpEmail && identifier != IdentifierAxis.email;
  bool get _contactPhone =>
      signUp == SignUpAxis.otpSms && identifier != IdentifierAxis.phone;

  /// A valid sign-in form.
  Map<String, String> signInInput() => {
    identifierField: identifierInput,
    'password': 'secret',
  };

  /// A valid sign-up form.
  Map<String, String> signUpInput() => {
    identifierField: identifierInput,
    if (_contactEmail) 'contactEmail': 'contact@example.test',
    if (_contactPhone) 'contactPhone': '0612345678',
    'password': matrixPassword,
    'confirmPassword': matrixPassword,
  };

  /// A valid forgot-password form.
  Map<String, String> forgotInput() => {identifierField: identifierInput};

  /// A valid new-password form.
  Map<String, String> newPasswordInput() => {
    'password': matrixPassword,
    'confirmPassword': matrixPassword,
  };

  /// The config for this combination.
  late final AuthConfig<MatrixSession> config = _config();

  AuthConfig<MatrixSession> _config() {
    final spec = switch (identifier) {
      IdentifierAxis.email => const IdentifierSpec.email(),
      IdentifierAxis.phone => const IdentifierSpec.phone(defaultRegion: 'MA'),
      IdentifierAxis.emailOrPhone => const IdentifierSpec.emailOrPhone(
        defaultRegion: 'MA',
      ),
    };
    final verification = switch (signUp) {
      SignUpAxis.off || SignUpAxis.noVerification => SignUpVerification.none,
      SignUpAxis.otpEmail => const SignUpVerification.otp(
        channel: OtpChannel.email,
      ),
      SignUpAxis.otpSms => const SignUpVerification.otp(
        channel: OtpChannel.sms,
      ),
      SignUpAxis.otpSameAsIdentifier => const SignUpVerification.otp(),
    };
    final forgot = switch (forgotPassword) {
      ForgotPasswordAxis.off => ForgotPassword.none,
      ForgotPasswordAxis.otpEmail => const ForgotPassword.otp(
        channel: OtpChannel.email,
      ),
      ForgotPasswordAxis.otpSms => const ForgotPassword.otp(
        channel: OtpChannel.sms,
      ),
      ForgotPasswordAxis.otpSameAsIdentifier => const ForgotPassword.otp(),
    };
    final twoFactor = secondFactor == SecondFactorAxis.otp;
    final reset = forgotPassword != ForgotPasswordAxis.off;
    final session = sessionAfter ? _session : null;

    return AuthConfig(
      signIn: SignInConfig(
        identifier: spec,
        secondFactor: twoFactor ? const SecondFactor.otp() : SecondFactor.none,
      ),
      signUp: signUp == SignUpAxis.off
          ? null
          : SignUpConfig(
              steps: [
                SignUpStepSpec(
                  fields: [
                    IdentifierFieldSpec(spec),
                    if (_contactEmail)
                      const TextFieldSpec(
                        'contactEmail',
                        purpose: TextPurpose.email,
                        rules: [RequiredRule(), EmailRule()],
                      ),
                    if (_contactPhone)
                      const TextFieldSpec(
                        'contactPhone',
                        purpose: TextPurpose.phone,
                        rules: [RequiredRule()],
                      ),
                    const PasswordFieldSpec(),
                    const ConfirmPasswordFieldSpec(),
                  ],
                ),
              ],
              verification: verification,
            ),
      forgotPassword: forgot,
      endpoints: AuthEndpoints(
        baseUrl: Uri.parse('https://matrix.test/api'),
        signIn: const .post('/sign-in', body: _identified, parse: _session),
        signInChallenge: twoFactor ? _challenge : null,
        verifySignInChallenge: twoFactor
            ? const .post('/sign-in/verify', body: _code, parse: _session)
            : null,
        resendSignInChallenge: twoFactor && resend
            ? .post('/sign-in/resend', body: (r) => {'id': r.challengeId})
            : null,
        signUp: signUp == SignUpAxis.off
            ? null
            : .post(
                '/sign-up',
                body: (r) => {...r.form.asJson},
                parse: session,
              ),
        verifySignUp: verifiesSignUp
            ? .post('/sign-up/verify', body: _signUpCode, parse: session)
            : null,
        resendSignUpOtp: verifiesSignUp && resend
            ? .post('/sign-up/resend', body: (r) => {'target': r.target})
            : null,
        requestReset: reset
            ? .post('/reset', body: (r) => {'id': r.identifier.value})
            : null,
        verifyReset: reset && verifyReset
            ? .post(
                '/reset/verify',
                body: (r) => {'id': r.identifier.value, 'code': r.code},
                parse: (json) => json['resetToken']! as String,
              )
            : null,
        resetPassword: reset
            ? .post('/reset/password', body: _newPassword, parse: session)
            : null,
        failure: _failure,
      ),
    );
  }

  @override
  String toString() => 'MatrixCase($name)';
}

MatrixSession _session(Json json) => MatrixSession(json['token']! as String);

Challenge? _challenge(Json json) => switch (json['challengeId']) {
  final String id => Challenge(id),
  _ => null,
};

Json _identified(SignInRequest r) => {
  'id': r.identifier.value,
  'password': r.password,
};

Json _code(VerifyChallengeRequest r) => {'id': r.challengeId, 'code': r.code};

Json _signUpCode(VerifySignUpRequest r) => {'target': r.target, 'code': r.code};

Json _newPassword(ResetPasswordRequest r) => {
  'id': r.identifier.value,
  'code': r.code,
  'token': r.resetToken,
  'password': r.password,
};

AuthFailure? _failure(AuthCall call, TransportResponse response) =>
    switch (response.body?['error']) {
      'bad_credentials' => const InvalidCredentials(),
      'not_verified' => const AccountNotVerified(),
      'wrong_code' => const WrongCode(),
      _ => null,
    };

extension on FormSnapshot {
  Json get asJson => {for (final name in fields) name: this[name]};
}

const _axes = <String, List<Object>>{
  'identifier': IdentifierAxis.values,
  'signUp': SignUpAxis.values,
  'secondFactor': SecondFactorAxis.values,
  'forgotPassword': ForgotPasswordAxis.values,
  'verifyReset': [true, false],
  'resend': [true, false],
  'sessionAfter': [true, false],
};

/// Whether a (partial) row of auth axes can be a valid config. A reset
/// code must reach the user through the identifier they sign in with.
bool allowedAuthCombination(Map<String, Object> row) =>
    switch ((row['identifier'], row['forgotPassword'])) {
      (IdentifierAxis.phone, ForgotPasswordAxis.otpEmail) ||
      (IdentifierAxis.email, ForgotPasswordAxis.otpSms) ||
      (
        IdentifierAxis.emailOrPhone,
        ForgotPasswordAxis.otpEmail || ForgotPasswordAxis.otpSms,
      ) => false,
      _ => true,
    };

/// The auth axes, by name, as [pairwise] takes them.
Map<String, List<Object>> get authAxes => _axes;

/// The pairwise matrix: about 20 cases covering every allowed pair of auth
/// options.
List<MatrixCase> authMatrix() => [
  for (final row in pairwise(_axes, allowed: allowedAuthCombination))
    MatrixCase.fromAxes(row),
];

/// Every valid combination of auth options (several hundred cases). For
/// opt-in runs that check the pairwise matrix misses nothing.
List<MatrixCase> exhaustiveAuthMatrix() {
  var rows = <Map<String, Object>>[{}];
  for (final MapEntry(key: axis, :value) in _axes.entries) {
    rows = [
      for (final row in rows)
        for (final option in value) {...row, axis: option},
    ];
  }
  return [
    for (final row in rows)
      if (allowedAuthCombination(row)) MatrixCase.fromAxes(row),
  ];
}
