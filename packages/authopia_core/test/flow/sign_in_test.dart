import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

import 'harness.dart';

void main() {
  test('an invalid form shows field errors and calls nothing', () async {
    final (machine, transport, _) = start();
    final state = await machine.dispatch(
      const .submit({'email': 'nope', 'password': ''}),
    );
    expect(state.step, const SignInStep());
    expect(state.fieldErrors, {
      'email': const InvalidEmail(),
      'password': const Required(),
    });
    expect(transport.calls, isEmpty);
  });

  test('valid credentials sign in', () async {
    final (machine, transport, _) = start();
    transport.reply(AuthCall.signIn, 200, {'token': 't1'});
    final emitted = <AuthState<Session>>[];
    machine.states.listen(emitted.add);

    final state = await machine.dispatch(.submit(signInInput()));

    expect(state, AuthState(Authenticated(Session('t1'))));
    expect(emitted, [
      const AuthState<Session>(SignInStep(), busy: true),
      AuthState(Authenticated(Session('t1'))),
    ]);
    final request = transport.requests.single;
    expect(request.url, Uri.parse('https://api.example.com/auth/login'));
    expect(request.method, HttpMethod.post);
    expect(request.body, {'email': email, 'password': 'secret'});
  });

  test('wrong credentials stay on sign-in with a failure', () async {
    final (machine, transport, _) = start();
    transport.reply(AuthCall.signIn, 401);
    final state = await machine.dispatch(.submit(signInInput()));
    expect(
      state,
      const AuthState<Session>(SignInStep(), failure: InvalidCredentials()),
    );
  });

  test('the app mapper runs before the defaults', () async {
    // Firebase-style: always 400, the meaning is in the body.
    final config = AuthConfig.emailPassword(endpoints: endpoints());
    final mapped = config.copyWith(
      endpoints: AuthEndpoints(
        baseUrl: config.endpoints.baseUrl,
        signIn: config.endpoints.signIn,
        signUp: config.endpoints.signUp,
        verifySignUp: config.endpoints.verifySignUp,
        requestReset: config.endpoints.requestReset,
        resetPassword: config.endpoints.resetPassword,
        failure: (call, response) => switch (response.body?['error']) {
          'INVALID_LOGIN_CREDENTIALS' => const InvalidCredentials(),
          'EMAIL_EXISTS' => const AccountExists(),
          _ => null,
        },
      ),
    );
    final (machine, transport, _) = start(config: mapped);
    transport
      ..reply(AuthCall.signIn, 400, {'error': 'INVALID_LOGIN_CREDENTIALS'})
      ..reply(AuthCall.signIn, 400, {'error': 'SOMETHING_ELSE'});

    expect(
      (await machine.dispatch(.submit(signInInput()))).failure,
      const InvalidCredentials(),
    );
    expect(
      (await machine.dispatch(.submit(signInInput()))).failure,
      const ServerFailure(400),
    );
  });

  group('second factor', () {
    test('a challenge leads to the code step, then a session', () async {
      final (machine, transport, clock) = start(
        config: withSecondFactor(
          AuthConfig.emailPassword(endpoints: endpoints()),
        ),
      );
      transport
        ..reply(AuthCall.signIn, 200, {'challengeId': 'c1'})
        ..reply(AuthCall.verifySignInChallenge, 200, {'token': 't2'});

      final challenged = await machine.dispatch(.submit(signInInput()));
      expect(
        challenged.step,
        otpStep(
          const SignInChallenge('c1'),
          clock,
          target: '',
          canResend: false,
        ),
      );

      final state = await machine.dispatch(const .submitCode('123456'));
      expect(state.step, Authenticated(Session('t2')));
      expect(transport.bodyOf(AuthCall.verifySignInChallenge), {
        'challengeId': 'c1',
        'code': '123456',
      });
    });

    test('a session without a challenge signs in directly', () async {
      final (machine, transport, _) = start(
        config: withSecondFactor(
          AuthConfig.emailPassword(endpoints: endpoints()),
        ),
      );
      transport.reply(AuthCall.signIn, 200, {'token': 't1'});
      final state = await machine.dispatch(.submit(signInInput()));
      expect(state.step, Authenticated(Session('t1')));
    });
  });

  group('an unverified account', () {
    AuthConfig<Session> config({
      SignUpVerification verification = const .otp(channel: .email),
    }) {
      final base = AuthConfig.emailPassword(
        endpoints: endpoints(),
        verification: verification,
      );
      final e = base.endpoints;
      return base.copyWith(
        endpoints: AuthEndpoints(
          baseUrl: e.baseUrl,
          signIn: e.signIn,
          signUp: e.signUp,
          verifySignUp: e.verifySignUp,
          resendSignUpOtp: e.resendSignUpOtp,
          requestReset: e.requestReset,
          resetPassword: e.resetPassword,
          // Supabase-style body code.
          failure: (call, response) =>
              response.body?['error_code'] == 'email_not_confirmed'
              ? const AccountNotVerified()
              : null,
        ),
      );
    }

    test('gets a new code and verifies on the spot', () async {
      final (machine, transport, clock) = start(config: config());
      transport
        ..reply(AuthCall.signIn, 403, {'error_code': 'email_not_confirmed'})
        ..reply(AuthCall.resendSignUpOtp)
        ..reply(AuthCall.verifySignUp, 200, {'token': 't3'});

      final state = await machine.dispatch(.submit(signInInput()));
      expect(state.step, otpStep(VerifySignUp(emailIdentifier), clock));
      expect(transport.bodyOf(AuthCall.resendSignUpOtp), {'target': email});

      final verified = await machine.dispatch(const .submitCode('654321'));
      expect(verified.step, Authenticated(Session('t3')));
      expect(transport.calls, [
        AuthCall.signIn,
        AuthCall.resendSignUpOtp,
        AuthCall.verifySignUp,
      ]);
    });

    test('a failed resend still leads to the code step', () async {
      final (machine, transport, _) = start(config: config());
      transport
        ..reply(AuthCall.signIn, 403, {'error_code': 'email_not_confirmed'})
        ..reply(AuthCall.resendSignUpOtp, 429);
      final state = await machine.dispatch(.submit(signInInput()));
      expect(state.step, isA<OtpStep>());
      expect(state.failure, const TooManyAttempts());
    });

    test('is just a failure without OTP verification', () async {
      final (machine, transport, _) = start(
        config: config(verification: SignUpVerification.none),
      );
      transport.reply(AuthCall.signIn, 403, {
        'error_code': 'email_not_confirmed',
      });
      final state = await machine.dispatch(.submit(signInInput()));
      expect(state.step, const SignInStep());
      expect(state.failure, const AccountNotVerified());
    });
  });

  group('robustness', () {
    test('no connection is a network failure', () async {
      final (machine, transport, _) = start();
      transport.offline(AuthCall.signIn);
      final state = await machine.dispatch(.submit(signInInput()));
      expect(state.failure, const NetworkFailure());
      expect(state.busy, isFalse);
    });

    test('an unreadable success is an unexpected response', () async {
      final (machine, transport, _) = start();
      transport
        ..reply(AuthCall.signIn, 200, {'no': 'token'})
        ..reply(AuthCall.signIn, 204);
      expect(
        (await machine.dispatch(.submit(signInInput()))).failure,
        const UnexpectedResponse(),
      );
      expect(
        (await machine.dispatch(.submit(signInInput()))).failure,
        const UnexpectedResponse(),
      );
    });

    test('a second submit while busy is ignored', () async {
      final (machine, transport, _) = start();
      final pending = transport.hold(AuthCall.signIn);
      final first = machine.dispatch(.submit(signInInput()));
      expect(machine.state.busy, isTrue);
      await machine.dispatch(.submit(signInInput()));
      expect(transport.calls, [AuthCall.signIn]);
      pending.complete(const TransportResponse(200, {'token': 't1'}));
      expect((await first).step, Authenticated(Session('t1')));
    });

    test('events for other steps are ignored', () async {
      final (machine, transport, _) = start();
      final before = machine.state;
      await machine.dispatch(const .submitCode('123456'));
      await machine.dispatch(const .resendCode());
      await machine.dispatch(const .back());
      expect(machine.state, same(before));
      expect(transport.calls, isEmpty);
    });

    test('a new event clears the last failure', () async {
      final (machine, transport, _) = start();
      transport
        ..reply(AuthCall.signIn, 401)
        ..reply(AuthCall.signIn, 200, {'token': 't1'});
      await machine.dispatch(.submit(signInInput()));
      final emitted = <AuthState<Session>>[];
      machine.states.listen(emitted.add);
      await machine.dispatch(.submit(signInInput()));
      expect(emitted.first, const AuthState<Session>(SignInStep(), busy: true));
    });

    test('a disposed machine ignores events', () async {
      final (machine, transport, _) = start();
      await machine.dispose();
      await machine.dispatch(.submit(signInInput()));
      expect(transport.calls, isEmpty);
    });
  });

  test('sign-up and reset open only when configured', () async {
    final (machine, _, _) = start(
      config: AuthConfig(
        signIn: const SignInConfig(identifier: .email()),
        endpoints: endpoints(),
      ),
    );
    await machine.dispatch(const .goToSignUp());
    await machine.dispatch(const .goToForgotPassword());
    expect(machine.state.step, const SignInStep());
  });
}
