// Behaviors a real client backend needed (the first production trial):
// "not verified" in a successful response, sign-in after verification,
// asynchronous bodies, header-borne tokens, extra sign-in fields, and the
// credentials handed to the app on success.

import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

import 'harness.dart';

/// A backend shaped like the trial client's:
/// - login answers 200 with `isOtpValidated: false` for unverified accounts
/// - verification returns no session; the app signs in again
/// - login and verify bodies carry device info, looked up asynchronously
/// - the reset token travels in a header.
AuthConfig<Session> _realConfig({bool signInAfter = true}) =>
    AuthConfig<Session>.emailPassword(
      endpoints: AuthEndpoints(
        baseUrl: Uri.parse('https://api.test'),
        signIn: .post(
          '/login',
          body: (r) async => {
            'email': r.identifier.value,
            'password': r.password,
            'device': await _deviceInfo(),
          },
          parse: (json) => Session.fromJson(json['data']! as Json),
          reject: (json) => switch (json['data']) {
            {'isOtpValidated': false} => const AccountNotVerified(),
            _ => null,
          },
        ),
        signUp: .post('/register', body: (r) => {'email': r.identifier.value}),
        verifySignUp: .post(
          '/validate-otp',
          body: (r) async => {
            'email': r.target,
            'otp': r.code,
            'device': await _deviceInfo(),
          },
        ),
        resendSignUpOtp: .post('/resend-otp', body: (r) => {'email': r.target}),
        requestReset: .post(
          '/forgot',
          body: (r) => {'email': r.identifier.value},
        ),
        verifyReset: .post(
          '/forgot/verify',
          body: (r) => {'email': r.identifier.value, 'otp': r.code},
          parse: (json) => (json['data']! as Json)['resetToken']! as String,
        ),
        resetPassword: .post(
          '/forgot/reset',
          headers: (r) => {'X-Password-Reset-Token': r.resetToken!},
          body: (r) => {'newPassword': r.password},
        ),
      ),
      verification: .otp(channel: .email, signInAfter: signInAfter),
    );

Future<Json> _deviceInfo() async => {'os': 'android', 'model': 'Pixel'};

Json _session(String token, {bool verified = true}) => {
  'data': {'token': token, 'isOtpValidated': verified},
};

void main() {
  test(
    'asynchronous bodies are awaited, and the flow is busy meanwhile',
    () async {
      final (machine, transport, _) = start(config: _realConfig());
      transport.reply(AuthCall.signIn, 200, _session('t1'));
      final pending = machine.dispatch(.submit(signInInput()));
      expect(machine.state.busy, isTrue);
      // A second tap while the body is still being built is ignored.
      await machine.dispatch(.submit(signInInput()));
      await pending;
      expect(transport.calls, [AuthCall.signIn]);
      expect(transport.bodyOf(AuthCall.signIn)['device'], {
        'os': 'android',
        'model': 'Pixel',
      });
    },
  );

  test('a body mapper that throws leaves the flow usable', () async {
    final broken = AuthMachine<Session>(
      config: AuthConfig<Session>(
        signIn: const SignInConfig(identifier: .email()),
        endpoints: AuthEndpoints(
          baseUrl: Uri.parse('https://api.test'),
          signIn: .post(
            '/login',
            body: (r) async => throw StateError('no device info'),
            parse: Session.fromJson,
          ),
        ),
      ),
      transport: FakeTransport(),
    );
    await expectLater(
      broken.dispatch(.submit(signInInput())),
      throwsStateError,
    );
    expect(broken.state.busy, isFalse);
  });

  test(
    'a successful login that says "not verified" goes to the code',
    () async {
      final (machine, transport, clock) = start(config: _realConfig());
      transport
        ..reply(AuthCall.signIn, 200, _session('', verified: false))
        ..reply(AuthCall.resendSignUpOtp);
      final state = await machine.dispatch(.submit(signInInput()));
      expect(state.step, otpStep(VerifySignUp(emailIdentifier), clock));
    },
  );

  group('sign-in after verification', () {
    test('signs in again with the password typed at sign-in', () async {
      final (machine, transport, _) = start(config: _realConfig());
      transport
        ..reply(AuthCall.signIn, 200, _session('', verified: false))
        ..reply(AuthCall.resendSignUpOtp)
        ..reply(AuthCall.verifySignUp)
        ..reply(AuthCall.signIn, 200, _session('t2'));
      await machine.dispatch(.submit(signInInput(password: 'secret')));
      final state = await machine.dispatch(const .submitCode('123456'));

      expect(state.step, Authenticated(Session('t2')));
      expect(transport.calls, [
        AuthCall.signIn,
        AuthCall.resendSignUpOtp,
        AuthCall.verifySignUp,
        AuthCall.signIn,
      ]);
      expect(transport.bodyOf(AuthCall.signIn)['password'], 'secret');
      final credentials = (state.step as Authenticated<Session>).credentials!;
      expect(credentials.origin, AuthFormId.signIn);
    });

    test('signs in with the password chosen at sign-up', () async {
      final (machine, transport, _) = start(
        config: _realConfig(),
        initial: const SignUpStep(),
      );
      transport
        ..reply(AuthCall.signUp)
        ..reply(AuthCall.verifySignUp)
        ..reply(AuthCall.signIn, 200, _session('t3'));
      await machine.dispatch(.submit(signUpInput()));
      final state = await machine.dispatch(const .submitCode('123456'));
      expect(state.step, Authenticated(Session('t3')));
      expect(transport.bodyOf(AuthCall.signIn)['password'], strongPassword);
    });

    test('lands on sign-in, pre-filled, when that sign-in fails', () async {
      final (machine, transport, _) = start(
        config: _realConfig(),
        initial: const SignUpStep(),
      );
      transport
        ..reply(AuthCall.signUp)
        ..reply(AuthCall.verifySignUp)
        ..reply(AuthCall.signIn, 503);
      await machine.dispatch(.submit(signUpInput()));
      final state = await machine.dispatch(const .submitCode('123456'));
      expect(
        state,
        const AuthState<Session>(
          SignInStep(prefill: email),
          notice: AuthNotice.accountVerified,
          failure: ServerFailure(503),
        ),
      );
    });

    test(
      'is off by default: verification without a session asks to sign in',
      () async {
        final (machine, transport, _) = start(
          config: _realConfig(signInAfter: false),
          initial: const SignUpStep(),
        );
        transport
          ..reply(AuthCall.signUp)
          ..reply(AuthCall.verifySignUp);
        await machine.dispatch(.submit(signUpInput()));
        final state = await machine.dispatch(const .submitCode('123456'));
        expect(state.step, const SignInStep(prefill: email));
        expect(transport.calls, [AuthCall.signUp, AuthCall.verifySignUp]);
      },
    );
  });

  test('the reset token can travel in a header', () async {
    final (machine, transport, _) = start(
      config: _realConfig(),
      initial: OtpStep(ResetPassword(emailIdentifier), email, length: 6),
    );
    transport
      ..reply(AuthCall.verifyReset, 200, {
        'data': {'resetToken': 'r9'},
      })
      ..reply(AuthCall.resetPassword);
    await machine.dispatch(const .submitCode('123456'));
    await machine.dispatch(.submit(newPasswordInput()));
    final request = transport.requests.last;
    expect(request.headers, {'X-Password-Reset-Token': 'r9'});
    expect(request.body, {'newPassword': strongPassword});
  });

  group('credentials on success', () {
    test('carry the identifier and the form, never the password', () async {
      final (machine, transport, _) = start(
        config: _realConfig(),
        initial: const SignUpStep(),
      );
      transport
        ..reply(AuthCall.signUp)
        ..reply(AuthCall.verifySignUp)
        ..reply(AuthCall.signIn, 200, _session('t1'));
      await machine.dispatch(.submit(signUpInput()));
      final state = await machine.dispatch(const .submitCode('123456'));
      final credentials = (state.step as Authenticated<Session>).credentials!;
      expect(credentials.identifier, emailIdentifier);
      expect(credentials.origin, AuthFormId.signUp);
      expect(credentials.form['email'], email);
      expect(credentials.form['terms'], 'true');
      expect(credentials.form['password'], isNull);
      expect(credentials.form['confirmPassword'], isNull);
      expect('$credentials', isNot(contains(strongPassword)));
    });

    test('are not part of equality', () {
      expect(
        Authenticated(
          Session('t1'),
          credentials: AuthCredentials(emailIdentifier),
        ),
        Authenticated(Session('t1')),
      );
    });
  });

  test('extra sign-in fields reach the sign-in request', () async {
    final base = _realConfig();
    final config = base.copyWith(
      signIn: const SignInConfig(
        identifier: .email(),
        extraFields: [CheckboxFieldSpec('rememberMe')],
      ),
      endpoints: AuthEndpoints(
        baseUrl: base.endpoints.baseUrl,
        signIn: .post(
          '/login',
          body: (r) => {
            'email': r.identifier.value,
            'rememberMe': r.form['rememberMe'] == 'true',
          },
          parse: (json) => Session.fromJson(json['data']! as Json),
        ),
        signUp: base.endpoints.signUp,
        verifySignUp: base.endpoints.verifySignUp,
        requestReset: base.endpoints.requestReset,
        resetPassword: base.endpoints.resetPassword,
      ),
    );
    expect(config.fieldsFor(.signIn).map((f) => f.name), [
      'email',
      'password',
      'rememberMe',
    ]);
    final (machine, transport, _) = start(config: config);
    transport.reply(AuthCall.signIn, 200, _session('t1'));
    await machine.dispatch(.submit({...signInInput(), 'rememberMe': 'true'}));
    expect(transport.bodyOf(AuthCall.signIn)['rememberMe'], isTrue);
  });
}
