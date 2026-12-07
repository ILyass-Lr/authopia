import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

SignUpConfig _signUp(
  List<FieldSpec> fields, {
  SignUpVerification verification = SignUpVerification.none,
}) => SignUpConfig(
  steps: [SignUpStepSpec(fields: fields)],
  verification: verification,
);

final _baseSignUpFields = <FieldSpec>[
  FieldSpec.identifier(const .email()),
  const PasswordFieldSpec(),
  const ConfirmPasswordFieldSpec(),
];

void main() {
  group('presets', () {
    test('place sign-up fields before and after the standard ones', () {
      const leading = [TextFieldSpec('firstName')];
      const extra = [DateFieldSpec('birthDate')];
      const trailing = [CheckboxFieldSpec('newsletter')];
      final configs = [
        AuthConfig.emailPassword(
          endpoints: endpoints(),
          leadingSignUpFields: leading,
          extraSignUpFields: extra,
          trailingSignUpFields: trailing,
        ),
        AuthConfig.phonePassword(
          endpoints: endpoints(),
          leadingSignUpFields: leading,
          extraSignUpFields: extra,
          trailingSignUpFields: trailing,
        ),
        AuthConfig.emailOrPhonePassword(
          endpoints: endpoints(),
          leadingSignUpFields: leading,
          extraSignUpFields: extra,
          trailingSignUpFields: trailing,
        ),
      ];
      for (final config in configs) {
        final [first, identifier, ...rest] = config.fieldsFor(.signUp);
        expect(first.name, 'firstName');
        expect(identifier, isA<IdentifierFieldSpec>());
        expect(rest.map((f) => f.name), [
          'birthDate',
          'password',
          'confirmPassword',
          'newsletter',
          'terms',
        ]);
      }
    });

    test('emailPassword', () {
      final config = AuthConfig.emailPassword(endpoints: endpoints());
      expect(config.signIn.identifier, isA<EmailIdentifierSpec>());
      expect(
        config.signUp!.verification,
        isA<OtpSignUpVerification>().having(
          (v) => v.channel,
          'channel',
          OtpChannel.email,
        ),
      );
      expect(
        config.forgotPassword,
        isA<OtpForgotPassword>().having(
          (v) => v.channel,
          'channel',
          OtpChannel.email,
        ),
      );
      expect(config.fieldsFor(.signUp).map((f) => f.name), [
        'email',
        'password',
        'confirmPassword',
        'terms',
      ]);
    });

    test('phonePassword', () {
      final config = AuthConfig.phonePassword(
        endpoints: endpoints(),
        defaultRegion: 'MA',
        requireTerms: false,
      );
      expect(config.fieldsFor(.signIn).first.name, 'phone');
      expect(
        config.fieldsFor(.signUp).first.parse('0612345678'),
        const Parsed('+212612345678'),
      );
      expect(
        config.fieldsFor(.signUp).map((f) => f.name),
        isNot(contains('terms')),
      );
    });

    test('emailOrPhonePassword', () {
      final config = AuthConfig.emailOrPhonePassword(
        endpoints: endpoints(),
        defaultRegion: 'MA',
      );
      expect(config.fieldsFor(.signIn).first.name, 'identifier');
      expect(
        config.forgotPassword,
        isA<OtpForgotPassword>().having(
          (v) => v.channel,
          'channel',
          OtpChannel.sameAsIdentifier,
        ),
      );
    });

    test('the session type flows from typed endpoints', () {
      final config = AuthConfig.emailPassword(endpoints: endpoints());
      expect(config, isA<AuthConfig<Session>>());
    });

    test('naming the session type gives inline shorthands their context', () {
      final config = AuthConfig<Session>.emailPassword(
        endpoints: AuthEndpoints(
          baseUrl: Uri.parse('https://api.example.com'),
          signIn: .post('/login', body: (r) => {}, parse: Session.fromJson),
          signUp: .post('/register', body: (r) => {}),
          verifySignUp: .post('/verify', body: (r) => {}),
          requestReset: .post('/forgot', body: (r) => {}),
          resetPassword: .post('/reset', body: (r) => {}),
        ),
      );
      expect(config.endpoints.signIn, isA<Endpoint<SignInRequest, Session>>());
    });
  });

  group('fieldsFor', () {
    final config = AuthConfig.emailPassword(
      endpoints: endpoints(),
      passwordRules: const [MinLength(12)],
    );

    test('sign-in has the identifier and a password without policy', () {
      final [identifier, password] = config.fieldsFor(.signIn);
      expect(identifier.name, 'email');
      expect(
        password,
        isA<PasswordFieldSpec>().having((p) => p.isNew, 'isNew', isFalse),
      );
      expect(password.rules, isEmpty);
    });

    test('forgot password asks for the identifier', () {
      expect(config.fieldsFor(.forgotPassword).map((f) => f.name), ['email']);
    });

    test('new password reuses the sign-up policy', () {
      final [password, confirm] = config.fieldsFor(.newPassword);
      expect(password.rules, const [MinLength(12)]);
      expect(confirm, isA<ConfirmPasswordFieldSpec>());
    });

    test('a config without sign-up has no sign-up fields', () {
      final noSignUp = AuthConfig(
        signIn: const SignInConfig(identifier: .email()),
        endpoints: endpoints(),
      );
      expect(noSignUp.fieldsFor(.signUp), isEmpty);
      expect(noSignUp.fieldsFor(.newPassword).first.rules, Rule.strongPassword);
    });
  });

  group('validation', () {
    test('1. exactly one sign-up step', () {
      expect(
        () => AuthConfig(
          signIn: const SignInConfig(identifier: .email()),
          signUp: SignUpConfig(
            steps: [
              SignUpStepSpec(fields: _baseSignUpFields.sublist(0, 1)),
              SignUpStepSpec(fields: _baseSignUpFields.sublist(1)),
            ],
          ),
          endpoints: endpoints(),
        ),
        throwsProblem('exactly one step'),
      );
    });

    group('2b. sign-in accepts the identifier sign-up collects', () {
      AuthConfig<Session> build(IdentifierSpec signIn, IdentifierSpec signUp) =>
          AuthConfig(
            signIn: SignInConfig(identifier: signIn),
            signUp: _signUp([
              FieldSpec.identifier(signUp, name: 'id'),
              const PasswordFieldSpec(),
              const ConfirmPasswordFieldSpec(),
            ]),
            endpoints: endpoints(),
          );

      for (final (signIn, signUp, accepted)
          in <(IdentifierSpec, IdentifierSpec, bool)>[
            (const .email(), const .email(), true),
            (const .phone(), const .phone(), true),
            (const .emailOrPhone(), const .email(), true),
            (const .emailOrPhone(), const .phone(), true),
            (const .emailOrPhone(), const .emailOrPhone(), true),
            (const .email(), const .phone(), false),
            (const .phone(), const .email(), false),
            // A user who signs up with a phone number could not sign in.
            (const .email(), const .emailOrPhone(), false),
            (const .phone(), const .emailOrPhone(), false),
          ]) {
        final label =
            'sign-in ${signIn.runtimeType}, sign-up ${signUp.runtimeType}';
        test(label, () {
          if (accepted) {
            expect(build(signIn, signUp), isA<AuthConfig<Session>>());
          } else {
            expect(
              () => build(signIn, signUp),
              throwsProblem('new users could not sign in'),
            );
          }
        });
      }

      test('names both kinds in the message', () {
        expect(
          () => build(const .email(), const .phone()),
          throwsProblem(
            'Sign-up collects a phone number as identifier, but sign-in '
            'takes an email',
          ),
        );
      });

      test('copyWith cannot sneak a mismatch in', () {
        final config = AuthConfig.emailPassword(endpoints: endpoints());
        expect(
          () =>
              config.copyWith(signIn: const SignInConfig(identifier: .phone())),
          throwsProblem('new users could not sign in'),
        );
      });
    });

    test('2. one identifier and one new password in sign-up', () {
      expect(
        () => AuthConfig(
          signIn: const SignInConfig(identifier: .email()),
          signUp: _signUp(const [PasswordFieldSpec()]),
          endpoints: endpoints(),
        ),
        throwsProblem('exactly one identifier field; found 0'),
      );
      expect(
        () => AuthConfig(
          signIn: const SignInConfig(identifier: .email()),
          signUp: _signUp([
            ..._baseSignUpFields,
            const PasswordFieldSpec(name: 'pin'),
          ]),
          endpoints: endpoints(),
        ),
        throwsProblem('exactly one new-password field; found 2'),
      );
    });

    test('3. unique field names', () {
      expect(
        () => AuthConfig.emailPassword(
          endpoints: endpoints(),
          extraSignUpFields: const [TextFieldSpec('email')],
        ),
        throwsProblem('signUp: more than one field is named "email"'),
      );
    });

    test('4. cross-field rules name a field of the same form', () {
      expect(
        () => AuthConfig.emailPassword(
          endpoints: endpoints(),
          extraSignUpFields: const [
            DateFieldSpec('end', rules: [After('strat')]),
          ],
        ),
        throwsProblem('signUp.end: "after" refers to "strat"'),
      );
      expect(
        () => AuthConfig(
          signIn: const SignInConfig(identifier: .email()),
          signUp: _signUp([
            FieldSpec.identifier(const .email()),
            const PasswordFieldSpec(),
            const ConfirmPasswordFieldSpec(matches: 'pasword'),
          ]),
          endpoints: endpoints(),
        ),
        throwsProblem('"sameAs" refers to "pasword"'),
      );
    });

    group('5. the sign-up code can reach the user', () {
      test('email channel without an email', () {
        expect(
          () => AuthConfig.emailOrPhonePassword(
            endpoints: endpoints(),
            verification: const .otp(channel: .email),
          ),
          throwsProblem('sign-up collects no email address'),
        );
      });

      test('an email text field fixes it', () {
        expect(
          AuthConfig.emailOrPhonePassword(
            endpoints: endpoints(),
            verification: const .otp(channel: .email),
            extraSignUpFields: const [
              TextFieldSpec(
                'contactEmail',
                purpose: .email,
                rules: [RequiredRule(), EmailRule()],
              ),
            ],
          ),
          isA<AuthConfig<Session>>(),
        );
      });

      test('sms channel with an email identifier', () {
        expect(
          () => AuthConfig.emailPassword(
            endpoints: endpoints(),
            verification: const .otp(channel: .sms),
          ),
          throwsProblem('sign-up collects no phone number'),
        );
      });
    });

    test('6. the reset code can reach the user', () {
      expect(
        () => AuthConfig.phonePassword(
          endpoints: endpoints(),
          forgotPassword: const .otp(channel: .email),
        ),
        throwsProblem('Password reset sends the code by email'),
      );
      expect(
        () => AuthConfig.emailOrPhonePassword(
          endpoints: endpoints(),
          forgotPassword: const .otp(channel: .sms),
        ),
        throwsProblem('Password reset sends the code by sms'),
      );
    });

    group('7. the endpoints the axes need are set', () {
      test('sign-in must parse a session', () {
        expect(
          () => AuthConfig.emailPassword(
            endpoints: endpoints(omit: {'signIn.parse'}),
          ),
          throwsProblem('endpoints.signIn needs a parse function'),
        );
      });

      for (final (name, omitted) in [
        ('signUp', 'signUp'),
        ('verification', 'verifySignUp'),
        ('reset request', 'requestReset'),
        ('reset', 'resetPassword'),
      ]) {
        test('$name needs endpoints.$omitted', () {
          expect(
            () =>
                AuthConfig.emailPassword(endpoints: endpoints(omit: {omitted})),
            throwsProblem('endpoints.$omitted is required'),
          );
        });
      }

      test('a second factor needs the challenge endpoints', () {
        AuthConfig<Session> build(Set<String> omit) => AuthConfig(
          signIn: const SignInConfig(
            identifier: .email(),
            secondFactor: .otp(),
          ),
          endpoints: endpoints(omit: omit),
        );
        expect(build(const {}), isA<AuthConfig<Session>>());
        expect(
          () => build({'signInChallenge'}),
          throwsProblem('endpoints.signInChallenge is required'),
        );
        expect(
          () => build({'verifySignInChallenge'}),
          throwsProblem('endpoints.verifySignInChallenge is required'),
        );
      });

      test('optional endpoints may be left out', () {
        expect(
          AuthConfig.emailPassword(
            endpoints: endpoints(omit: {'resendSignUpOtp', 'verifyReset'}),
          ),
          isA<AuthConfig<Session>>(),
        );
      });

      test('axes that are off need no endpoints', () {
        expect(
          AuthConfig(
            signIn: const SignInConfig(identifier: .email()),
            endpoints: endpoints(
              omit: {
                'signUp',
                'verifySignUp',
                'requestReset',
                'resetPassword',
                'signInChallenge',
                'verifySignInChallenge',
              },
            ),
          ),
          isA<AuthConfig<Session>>(),
        );
      });
    });

    test('8. paths start with a slash', () {
      expect(
        () => AuthConfig.emailPassword(
          endpoints: endpoints(signInPath: 'auth/login'),
        ),
        throwsProblem(
          'endpoints.signIn: path "auth/login" must start with "/"',
        ),
      );
    });

    test('9. OTP settings are sane', () {
      expect(
        () => AuthConfig.emailPassword(
          endpoints: endpoints(),
          verification: const .otp(channel: .email, length: 3),
        ),
        throwsProblem('Sign-up verification: codes must have 4 to 8 digits'),
      );
      expect(
        () => AuthConfig.emailPassword(
          endpoints: endpoints(),
          forgotPassword: const .otp(
            channel: .email,
            resendAfter: Duration(seconds: -1),
          ),
        ),
        throwsProblem('Password reset: resendAfter must not be negative'),
      );
    });

    test('every problem is reported at once', () {
      expect(
        () => AuthConfig.emailPassword(
          endpoints: endpoints(omit: {'verifySignUp', 'requestReset'}),
          extraSignUpFields: const [TextFieldSpec('email')],
        ),
        throwsA(
          isA<AuthConfigException>().having(
            (e) => e.problems,
            'problems',
            hasLength(3),
          ),
        ),
      );
    });

    test('the exception lists the problems', () {
      final error = AuthConfigException(const ['a', 'b']);
      expect(error.toString(), contains('  - a\n  - b'));
    });
  });

  test('copyWith replaces parts and checks again', () {
    final config = AuthConfig.emailPassword(endpoints: endpoints());
    final noReset = config.copyWith(forgotPassword: ForgotPassword.none);
    expect(noReset.forgotPassword, ForgotPassword.none);
    expect(noReset.signUp, same(config.signUp));
    expect(
      () => config.copyWith(forgotPassword: const .otp(channel: .sms)),
      throwsProblem('Password reset sends the code by sms'),
    );
  });

  test('endpoint shorthands set the method', () {
    final all = endpoints().all;
    expect(all[AuthCall.signIn]!.method, HttpMethod.post);
    expect(all[AuthCall.signIn]!.path, '/auth/login');
    // The fixture sets every endpoint but resendSignInChallenge.
    expect(all.keys, isNot(contains(AuthCall.resendSignInChallenge)));
    expect(all, hasLength(AuthCall.values.length - 1));
  });
}
