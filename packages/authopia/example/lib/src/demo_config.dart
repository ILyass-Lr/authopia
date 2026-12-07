import 'package:authopia/authopia.dart';

import 'demo_backend.dart';

/// What an app declares: a preset, a few extra sign-up fields, and the
/// mapping between the flows and its own API.
final demoConfig = AuthConfig<DemoSession>.emailPassword(
  endpoints: AuthEndpoints(
    baseUrl: Uri.parse('https://demo.authopia.test/api'),
    signIn: .post(
      '/login',
      body: (r) => {'email': r.identifier.value, 'password': r.password},
      parse: DemoSession.fromJson,
    ),
    signUp: .post(
      '/register',
      body: (r) => {
        'email': r.identifier.value,
        'password': r.password,
        'first_name': r.form['firstName'],
        'birth_date': r.form['birthDate'],
        'gender': r.form['gender'],
      },
    ),
    verifySignUp: .post(
      '/verify',
      body: (r) => {'email': r.target, 'code': r.code},
      parse: DemoSession.fromJson,
    ),
    resendSignUpOtp: .post('/verify/resend', body: (r) => {'email': r.target}),
    requestReset: .post(
      '/password/forgot',
      body: (r) => {'email': r.identifier.value},
    ),
    verifyReset: .post(
      '/password/verify',
      body: (r) => {'email': r.identifier.value, 'code': r.code},
      parse: (json) => json['reset_token']! as String,
    ),
    resetPassword: .post(
      '/password/reset',
      body: (r) => {'token': r.resetToken, 'password': r.password},
    ),
    failure: demoFailures,
  ),
  // Names first, then the email, then the rest before the password.
  leadingSignUpFields: const [
    .text(
      'firstName',
      purpose: .givenName,
      rules: [.required(), .maxLength(50)],
    ),
  ],
  extraSignUpFields: const [
    .date('birthDate', rules: [.required(), .notInFuture(), .minAge(18)]),
    .choice('gender', options: ['female', 'male'], rules: [.required()]),
  ],
);

/// Reads the demo API's errors: body codes, and Laravel-style field text.
AuthFailure? demoFailures(AuthCall call, TransportResponse response) =>
    switch (response) {
      TransportResponse(body: {'error': 'invalid_credentials'}) =>
        const InvalidCredentials(),
      TransportResponse(body: {'error': 'not_verified'}) =>
        const AccountNotVerified(),
      TransportResponse(body: {'error': 'wrong_code'}) => const WrongCode(),
      TransportResponse(
        statusCode: 422,
        body: {'errors': final Map<String, Object?> errors},
      ) =>
        ServerFieldErrors({
          for (final MapEntry(:key, :value) in errors.entries)
            if (value case [final String first, ...]) key: ServerMessage(first),
        }),
      _ => null,
    };
