// Phase 2 "done when": the last three client projects, expressed as a preset
// plus small overrides. All three sign in with email + password, verify
// sign-up with an email code and reset passwords by email code; they differ
// in sign-up fields, password policy and endpoints.

import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// How an app would map the sign-up form to its own DTO.
final class RegisterDto(
  final String email,
  final String password,
  final String firstName,
  final String lastName,
  final String birthDate,
) {
  factory fromRequest(SignUpRequest r) => RegisterDto(
    r.identifier.value,
    r.password,
    r.form['firstName']!,
    r.form['lastName']!,
    r.form['birthDate']!,
  );

  Json toJson() => {
    'email': email,
    'password': password,
    'first_name': firstName,
    'last_name': lastName,
    'birth_date': birthDate,
  };
}

/// Validates [input] against the sign-up form and, if valid, builds the
/// body the sign-up endpoint would send.
Future<Json> signUpBody(
  AuthConfig<Session> config,
  Map<String, String> input,
) async {
  final fields = config.fieldsFor(.signUp);
  final result = fields.validate(input);
  expect(result.errors, isEmpty);
  final identifierField = fields.whereType<IdentifierFieldSpec>().single;
  final identifier = identifierField.identifier.identify(
    result.values[identifierField.name]!,
  )!;
  return await config.endpoints.signUp!.body(
    SignUpRequest(identifier, result.values['password']!, result.values),
  );
}

void main() {
  test('project A: names first, adult birth date, terms', () async {
    final config = AuthConfig<Session>.emailPassword(
      endpoints: AuthEndpoints(
        baseUrl: Uri.parse('https://api.project-a.test'),
        signIn: .post(
          '/auth/login',
          body: (r) => {'email': r.identifier.value, 'password': r.password},
          parse: Session.fromJson,
        ),
        signUp: .post(
          '/auth/register',
          body: (r) => RegisterDto.fromRequest(r).toJson(),
        ),
        verifySignUp: .post(
          '/auth/verify-email',
          body: (r) => {'email': r.target, 'otp': r.code},
          parse: Session.fromJson,
        ),
        resendSignUpOtp: .post(
          '/auth/verify-email/resend',
          body: (r) => {'email': r.target},
        ),
        requestReset: .post(
          '/auth/password/forgot',
          body: (r) => {'email': r.identifier.value},
        ),
        verifyReset: .post(
          '/auth/password/verify',
          body: (r) => {'email': r.identifier.value, 'otp': r.code},
          parse: (json) => json['reset_token']! as String,
        ),
        resetPassword: .post(
          '/auth/password/reset',
          body: (r) => {'token': r.resetToken, 'password': r.password},
        ),
      ),
      leadingSignUpFields: const [
        .text(
          'firstName',
          purpose: .givenName,
          rules: [.required(), .maxLength(50)],
        ),
        .text(
          'lastName',
          purpose: .familyName,
          rules: [.required(), .maxLength(50)],
        ),
      ],
      extraSignUpFields: const [
        .date('birthDate', rules: [.required(), .notInFuture(), .minAge(18)]),
      ],
    );

    expect(config.fieldsFor(.signUp).map((f) => f.name), [
      'firstName',
      'lastName',
      'email',
      'birthDate',
      'password',
      'confirmPassword',
      'terms',
    ]);
    expect(
      await signUpBody(config, {
        'email': ' amina@example.ma ',
        'firstName': 'Amina ',
        'lastName': 'Alaoui',
        'birthDate': '1995-03-14',
        'password': 'Str0ng!pass',
        'confirmPassword': 'Str0ng!pass',
        'terms': 'true',
      }),
      {
        'email': 'amina@example.ma',
        'password': 'Str0ng!pass',
        'first_name': 'Amina',
        'last_name': 'Alaoui',
        'birth_date': '1995-03-14',
      },
    );
    expect(
      config.fieldsFor(.signUp).validate({
        'birthDate': '2015-01-01',
      }).errors['birthDate'],
      const TooYoung(18),
    );
  });

  test('project B: full name, gender, longer passwords, no terms', () async {
    final config = AuthConfig.emailPassword(
      endpoints: endpoints(),
      extraSignUpFields: const [
        .text('fullName', purpose: .fullName, rules: [.required()]),
        .choice('gender', options: ['female', 'male'], rules: [.required()]),
      ],
      passwordRules: const [.minLength(10)],
      requireTerms: false,
    );

    expect(config.fieldsFor(.signUp).map((f) => f.name), [
      'email',
      'fullName',
      'gender',
      'password',
      'confirmPassword',
    ]);
    final result = config.fieldsFor(.signUp).validate({
      'email': 'b@example.ma',
      'fullName': 'Youssef B.',
      'gender': 'other',
      'password': 'short',
      'confirmPassword': 'short',
    });
    expect(result.errors, {
      'gender': const InvalidChoice(),
      'password': const TooShort(10),
    });
    // The reset form enforces the same policy as sign-up.
    expect(config.fieldsFor(.newPassword).first.rules, const [MinLength(10)]);
    expect(
      await signUpBody(config, {
        'email': 'b@example.ma',
        'fullName': 'Youssef B.',
        'gender': 'male',
        'password': 'longenough',
        'confirmPassword': 'longenough',
      }),
      containsPair('gender', 'male'),
    );
  });

  test('project C: city, optional birth date, single-call reset', () async {
    final config = AuthConfig<Session>.emailPassword(
      endpoints: AuthEndpoints(
        baseUrl: Uri.parse('https://api.project-c.test'),
        signIn: .post(
          '/login',
          body: (r) => {'username': r.identifier.value, 'password': r.password},
          parse: Session.fromJson,
        ),
        signUp: .post(
          '/users',
          body: (r) => {
            'email': r.identifier.value,
            'password': r.password,
            'first_name': r.form['firstName'],
            'city': r.form['city'],
            if (r.form['birthDate'] case final date? when date.isNotEmpty)
              'birth_date': date,
          },
        ),
        verifySignUp: .post(
          '/users/verify',
          body: (r) => {'email': r.target, 'code': r.code},
          // Verification does not sign the user in: they go to sign-in.
        ),
        requestReset: .post(
          '/password/code',
          body: (r) => {'email': r.identifier.value},
        ),
        // No verifyReset: the code and the new password go in one call,
        // which also signs the user in.
        resetPassword: .put(
          '/password',
          body: (r) => {
            'email': r.identifier.value,
            'code': r.code,
            'password': r.password,
          },
          parse: Session.fromJson,
        ),
      ),
      extraSignUpFields: const [
        .text('firstName', purpose: .givenName, rules: [.required()]),
        .choice(
          'city',
          options: ['casablanca', 'rabat', 'marrakech', 'tanger'],
          rules: [.required()],
        ),
        .date('birthDate', rules: [.notInFuture()]),
      ],
    );

    expect(config.endpoints.verifyReset, isNull);
    expect(config.endpoints.verifySignUp!.parse, isNull);
    expect(config.endpoints.resetPassword!.method, HttpMethod.put);
    final body = await signUpBody(config, {
      'email': 'c@example.ma',
      'firstName': 'Salma',
      'city': 'rabat',
      'password': 'Str0ng!pass',
      'confirmPassword': 'Str0ng!pass',
      'terms': 'true',
    });
    expect(body, containsPair('city', 'rabat'));
    expect(body, isNot(contains('birth_date')));
  });
}
