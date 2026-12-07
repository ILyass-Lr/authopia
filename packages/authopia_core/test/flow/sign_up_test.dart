import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

import 'harness.dart';

void main() {
  test('an invalid form shows field errors and calls nothing', () async {
    final (machine, transport, _) = start(initial: const SignUpStep());
    final state = await machine.dispatch(
      const .submit({
        'email': email,
        'password': 'weak',
        'confirmPassword': 'weak',
      }),
    );
    expect(state.fieldErrors, {
      'password': const TooShort(8),
      'terms': const MustBeTrue(),
    });
    expect(transport.calls, isEmpty);
  });

  test('sign-in → sign-up → code → session', () async {
    final (machine, transport, clock) = start();
    transport
      ..reply(AuthCall.signUp, 201)
      ..reply(AuthCall.verifySignUp, 200, {'token': 't1'});

    await machine.dispatch(const .goToSignUp());
    expect(machine.state.step, const SignUpStep());

    final input = {...signUpInput(), 'email': ' $email '};
    final coded = await machine.dispatch(.submit(input));
    expect(coded.step, otpStep(VerifySignUp(emailIdentifier), clock));
    // The request carries canonical values.
    expect(transport.bodyOf(AuthCall.signUp), {
      'email': email,
      'password': strongPassword,
      'confirmPassword': strongPassword,
      'terms': 'true',
    });

    final state = await machine.dispatch(const .submitCode('123456'));
    expect(state.step, Authenticated(Session('t1')));
    expect(transport.bodyOf(AuthCall.verifySignUp), {
      'target': email,
      'code': '123456',
    });
  });

  test('verification without a session goes to sign-in', () async {
    final (machine, transport, _) = start(
      config: emailConfig(
        change: (e) => copyEndpoints(
          e,
          verifySignUp: .post('/verify', body: (r) => {'code': r.code}),
        ),
      ),
      initial: const SignUpStep(),
    );
    transport
      ..reply(AuthCall.signUp)
      ..reply(AuthCall.verifySignUp);
    await machine.dispatch(.submit(signUpInput()));
    final state = await machine.dispatch(const .submitCode('123456'));
    expect(
      state,
      const AuthState<Session>(
        SignInStep(prefill: email),
        notice: AuthNotice.accountVerified,
      ),
    );
  });

  group('without verification', () {
    test('no session means sign-in with a notice', () async {
      final (machine, transport, _) = start(
        config: emailConfig(verification: SignUpVerification.none),
        initial: const SignUpStep(),
      );
      transport.reply(AuthCall.signUp, 201);
      final state = await machine.dispatch(.submit(signUpInput()));
      expect(
        state,
        const AuthState<Session>(
          SignInStep(prefill: email),
          notice: AuthNotice.accountCreated,
        ),
      );
    });

    test('a session signs in', () async {
      final (machine, transport, _) = start(
        config: emailConfig(
          verification: SignUpVerification.none,
          change: (e) => copyEndpoints(
            e,
            signUp: .post(
              '/register',
              body: (r) => {},
              parse: Session.fromJson,
            ),
          ),
        ),
        initial: const SignUpStep(),
      );
      transport.reply(AuthCall.signUp, 201, {'token': 't2'});
      final state = await machine.dispatch(.submit(signUpInput()));
      expect(state.step, Authenticated(Session('t2')));
    });
  });

  test('a taken email is AccountExists by default', () async {
    final (machine, transport, _) = start(initial: const SignUpStep());
    transport.reply(AuthCall.signUp, 409);
    final state = await machine.dispatch(.submit(signUpInput()));
    expect(state.step, const SignUpStep());
    expect(state.failure, const AccountExists());
  });

  test('Laravel-style field text lands under the fields', () async {
    final (machine, transport, _) = start(
      config: emailConfig(
        change: (e) => copyEndpoints(
          e,
          failure: (call, response) => switch (response) {
            TransportResponse(
              statusCode: 422,
              body: {'errors': final Map<String, Object?> errors},
            ) =>
              ServerFieldErrors({
                for (final MapEntry(:key, :value) in errors.entries)
                  if (value case [final String first, ...])
                    key: ServerMessage(first),
              }),
            _ => null,
          },
        ),
      ),
      initial: const SignUpStep(),
    );
    transport.reply(AuthCall.signUp, 422, {
      'message': 'The given data was invalid.',
      'errors': {
        'email': ['The email has already been taken.'],
      },
    });
    final state = await machine.dispatch(.submit(signUpInput()));
    expect(
      state,
      const AuthState<Session>(
        SignUpStep(),
        fieldErrors: {
          'email': ServerMessage('The email has already been taken.'),
        },
      ),
    );
  });

  test('an email code goes to the email field of a phone sign-up', () async {
    final (machine, transport, clock) = start(
      config: AuthConfig.phonePassword(
        endpoints: endpoints(),
        defaultRegion: 'MA',
        verification: const .otp(channel: .email),
        extraSignUpFields: const [
          TextFieldSpec(
            'contactEmail',
            purpose: .email,
            rules: [RequiredRule(), EmailRule()],
          ),
        ],
      ),
      initial: const SignUpStep(),
    );
    transport.reply(AuthCall.signUp);
    final state = await machine.dispatch(
      const .submit({
        'phone': '06 12 34 56 78',
        'contactEmail': 'contact@example.ma',
        'password': strongPassword,
        'confirmPassword': strongPassword,
        'terms': 'true',
      }),
    );
    final phone = const IdentifierSpec.phone(defaultRegion: 'MA')
        .identify('0612345678')!;
    expect(
      state.step,
      otpStep(VerifySignUp(phone), clock, target: 'contact@example.ma'),
    );
  });
}
