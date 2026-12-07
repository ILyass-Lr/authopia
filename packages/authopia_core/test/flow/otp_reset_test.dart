import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

import 'harness.dart';

void main() {
  group('code entry', () {
    final verifying = OtpStep(VerifySignUp(emailIdentifier), email, length: 6);

    test('a code of the wrong shape calls nothing', () async {
      final (machine, transport, _) = start(initial: verifying);
      for (final bad in ['12345', '1234567', '12a456']) {
        final state = await machine.dispatch(.submitCode(bad));
        expect(state.fieldErrors, {'code': const InvalidOtpCode(6)});
      }
      expect(transport.calls, isEmpty);
    });

    test('surrounding spaces are ignored', () async {
      final (machine, transport, _) = start(initial: verifying);
      transport.reply(AuthCall.verifySignUp, 200, {'token': 't1'});
      final state = await machine.dispatch(const .submitCode(' 123456 '));
      expect(state.step, Authenticated(Session('t1')));
    });

    test('a wrong or expired code keeps the step', () async {
      final (machine, transport, _) = start(initial: verifying);
      transport
        ..reply(AuthCall.verifySignUp, 422)
        ..reply(AuthCall.verifySignUp, 410);
      expect(
        await machine.dispatch(const .submitCode('123456')),
        AuthState<Session>(verifying, failure: const WrongCode()),
      );
      expect(
        await machine.dispatch(const .submitCode('123456')),
        AuthState<Session>(verifying, failure: const CodeExpired()),
      );
    });
  });

  group('password reset', () {
    test('forgot → code → verify → new password → sign-in', () async {
      final (machine, transport, clock) = start();
      transport
        ..reply(AuthCall.requestReset)
        ..reply(AuthCall.verifyReset, 200, {'token': 'r1'})
        ..reply(AuthCall.resetPassword);

      await machine.dispatch(const .goToForgotPassword());
      expect(machine.state.step, const ForgotPasswordStep());

      final coded = await machine.dispatch(const .submit({'email': email}));
      expect(coded.step, otpStep(ResetPassword(emailIdentifier), clock));
      expect(transport.bodyOf(AuthCall.requestReset), {'email': email});

      final verified = await machine.dispatch(const .submitCode('123456'));
      expect(verified.step, NewPasswordStep(emailIdentifier, code, 'r1'));
      expect(transport.bodyOf(AuthCall.verifyReset), {
        'email': email,
        'code': '123456',
      });

      final state = await machine.dispatch(.submit(newPasswordInput()));
      expect(
        state,
        const AuthState<Session>(
          SignInStep(prefill: email),
          notice: AuthNotice.passwordChanged,
        ),
      );
      expect(transport.bodyOf(AuthCall.resetPassword), {
        'token': 'r1',
        'password': strongPassword,
      });
    });

    test('without verifyReset the code goes with the new password', () async {
      final (machine, transport, _) = start(
        config: emailConfig(omit: {'verifyReset'}),
        initial: OtpStep(ResetPassword(emailIdentifier), email, length: 6),
      );
      transport.reply(AuthCall.resetPassword);

      final verified = await machine.dispatch(const .submitCode('123456'));
      expect(verified.step, NewPasswordStep(emailIdentifier, code, null));
      expect(transport.calls, isEmpty);

      await machine.dispatch(.submit(newPasswordInput()));
      expect(transport.requests.single.call, AuthCall.resetPassword);
      expect(transport.bodyOf(AuthCall.resetPassword)['token'], isNull);
    });

    test('the new password follows the sign-up policy', () async {
      final (machine, transport, _) = start(
        config: emailConfig(passwordRules: const [MinLength(12)]),
        initial: NewPasswordStep(emailIdentifier, code, 'r1'),
      );
      final state = await machine.dispatch(.submit(newPasswordInput()));
      expect(state.fieldErrors, {'password': const TooShort(12)});
      expect(transport.calls, isEmpty);
    });

    test('a reset that returns a session signs in', () async {
      final (machine, transport, _) = start(
        config: emailConfig(
          change: (e) => copyEndpoints(
            e,
            resetPassword: .put(
              '/password',
              body: (r) => {'code': r.code, 'password': r.password},
              parse: Session.fromJson,
            ),
          ),
        ),
        initial: NewPasswordStep(emailIdentifier, code, null),
      );
      transport.reply(AuthCall.resetPassword, 200, {'token': 't9'});
      final state = await machine.dispatch(.submit(newPasswordInput()));
      expect(state.step, Authenticated(Session('t9')));
      expect(transport.requests.single.method, HttpMethod.put);
    });
  });
}
