import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

import 'harness.dart';

void main() {
  group('back', () {
    final cases = <(String, AuthStep<Session>, AuthStep<Session>)>[
      ('sign-up', const SignUpStep(), const SignInStep()),
      ('forgot password', const ForgotPasswordStep(), const SignInStep()),
      (
        'sign-up code',
        OtpStep(VerifySignUp(emailIdentifier), email, length: 6),
        const SignUpStep(),
      ),
      (
        'sign-in challenge',
        const OtpStep(SignInChallenge('c1'), '', length: 6),
        const SignInStep(),
      ),
      (
        'reset code',
        OtpStep(ResetPassword(emailIdentifier), email, length: 6),
        const ForgotPasswordStep(),
      ),
      (
        'new password',
        NewPasswordStep(emailIdentifier, code, 'r1'),
        const ForgotPasswordStep(),
      ),
    ];
    for (final (name, from, to) in cases) {
      test('from $name', () async {
        final (machine, _, _) = start(initial: from);
        expect((await machine.dispatch(const .back())).step, to);
      });
    }

    test(
      'from a code reached by an unverified sign-in returns to sign-in',
      () async {
        final base = emailConfig();
        final (machine, transport, _) = start(
          config: base.copyWith(
            endpoints: copyEndpoints(
              base.endpoints,
              failure: (call, response) => response.statusCode == 403
                  ? const AccountNotVerified()
                  : null,
            ),
          ),
        );
        transport
          ..reply(AuthCall.signIn, 403)
          ..reply(AuthCall.resendSignUpOtp);
        await machine.dispatch(.submit(signInInput()));
        expect(machine.state.step, isA<OtpStep>());
        expect(
          (await machine.dispatch(const .back())).step,
          const SignInStep(),
        );
      },
    );

    test('does nothing on sign-in or once signed in', () async {
      for (final step in <AuthStep<Session>>[
        const SignInStep(),
        Authenticated(Session('t1')),
      ]) {
        final (machine, _, _) = start(initial: step);
        expect((await machine.dispatch(const .back())).step, step);
      }
    });

    test('during a call drops the late response', () async {
      final (machine, transport, _) = start(
        initial: const ForgotPasswordStep(),
      );
      final pending = transport.hold(AuthCall.requestReset);
      final submitted = machine.dispatch(const .submit({'email': email}));
      expect(machine.state.busy, isTrue);

      await machine.dispatch(const .back());
      expect(machine.state, const AuthState<Session>(SignInStep()));
      expect(transport.signals.single!.isCancelled, isTrue);

      pending.complete(const TransportResponse(200, null));
      expect((await submitted).step, const SignInStep());
      expect(machine.state, const AuthState<Session>(SignInStep()));
    });
  });

  group('cancellation', () {
    test('a call that completes is never cancelled', () async {
      final (machine, transport, _) = start();
      transport.reply(AuthCall.signIn, 200, {'token': 't1'});
      await machine.dispatch(.submit(signInInput()));
      machine.restart();
      expect(transport.signals.single!.isCancelled, isFalse);
    });

    test('restart and dispose cancel the call in flight', () async {
      for (final stop in <Future<void> Function(AuthMachine<Session>)>[
        (m) async => m.restart(),
        (m) => m.dispose(),
      ]) {
        final (machine, transport, _) = start();
        final pending = transport.hold(AuthCall.signIn);
        final submitted = machine.dispatch(.submit(signInInput()));
        await stop(machine);
        expect(transport.signals.single!.isCancelled, isTrue);
        pending.completeError(TransportException('aborted'));
        expect((await submitted).step, const SignInStep());
      }
    });

    test('an aborted call is not reported as a network failure', () async {
      final (machine, transport, _) = start(
        initial: const ForgotPasswordStep(),
      );
      final pending = transport.hold(AuthCall.requestReset);
      final submitted = machine.dispatch(const .submit({'email': email}));
      await machine.dispatch(const .back());
      // What a real transport does when the signal fires.
      pending.completeError(TransportException('aborted'));
      await submitted;
      expect(machine.state, const AuthState<Session>(SignInStep()));
    });
  });

  group('go to sign-in', () {
    test('abandons a deep flow', () async {
      final (machine, _, _) = start(
        initial: NewPasswordStep(emailIdentifier, code, 'r1'),
      );
      expect(
        (await machine.dispatch(const .goToSignIn())).step,
        const SignInStep(),
      );
    });

    test('does not disturb sign-in itself', () async {
      final (machine, transport, _) = start();
      final pending = transport.hold(AuthCall.signIn);
      final submitted = machine.dispatch(.submit(signInInput()));
      await machine.dispatch(const .goToSignIn());
      pending.complete(const TransportResponse(200, {'token': 't1'}));
      expect((await submitted).step, Authenticated(Session('t1')));
    });

    test('is ignored once signed in; restart is not', () async {
      final (machine, _, _) = start(initial: Authenticated(Session('t1')));
      await machine.dispatch(const .goToSignIn());
      expect(machine.state.step, Authenticated(Session('t1')));
      machine.restart();
      expect(machine.state.step, const SignInStep());
    });
  });

  group('resend', () {
    test('waits for the cooldown, then sends a new code', () async {
      final (machine, transport, clock) = start();
      transport
        ..reply(AuthCall.requestReset)
        ..reply(AuthCall.requestReset);
      await machine.dispatch(const .goToForgotPassword());
      await machine.dispatch(const .submit({'email': email}));

      clock.advance(const Duration(seconds: 59));
      await machine.dispatch(const .resendCode());
      expect(transport.calls, [AuthCall.requestReset]);

      clock.advance(const Duration(seconds: 1));
      final state = await machine.dispatch(const .resendCode());
      expect(transport.calls, [AuthCall.requestReset, AuthCall.requestReset]);
      expect(state.notice, AuthNotice.codeSent);
      expect(state.step, otpStep(ResetPassword(emailIdentifier), clock));
    });

    test('a sign-up code is resent to the same target', () async {
      final (machine, transport, clock) = start(
        initial: OtpStep(
          VerifySignUp(emailIdentifier),
          email,
          length: 6,
          resendAvailableAt: DateTime(2026),
        ),
      );
      transport.reply(AuthCall.resendSignUpOtp);
      final state = await machine.dispatch(const .resendCode());
      expect(transport.bodyOf(AuthCall.resendSignUpOtp), {'target': email});
      expect(state.step, otpStep(VerifySignUp(emailIdentifier), clock));
    });

    test('a challenge without a resend endpoint cannot be resent', () async {
      final (machine, transport, _) = start(
        config: withSecondFactor(emailConfig()),
      );
      transport.reply(AuthCall.signIn, 200, {'challengeId': 'c1'});
      final state = await machine.dispatch(.submit(signInInput()));
      expect((state.step as OtpStep).resendAvailableAt, isNull);
      await machine.dispatch(const .resendCode());
      expect(transport.calls, [AuthCall.signIn]);
    });

    test('a challenge with a resend endpoint is resent', () async {
      final (machine, transport, clock) = start(
        config: withSecondFactor(
          emailConfig(
            change: (e) => copyEndpoints(
              e,
              resendSignInChallenge: .post(
                '/auth/login/resend',
                body: (r) => {'challengeId': r.challengeId},
              ),
            ),
          ),
        ),
      );
      transport
        ..reply(AuthCall.signIn, 200, {'challengeId': 'c1'})
        ..reply(AuthCall.resendSignInChallenge);
      await machine.dispatch(.submit(signInInput()));
      clock.advance(const Duration(minutes: 1));
      await machine.dispatch(const .resendCode());
      expect(transport.bodyOf(AuthCall.resendSignInChallenge), {
        'challengeId': 'c1',
      });
    });

    test('rate limiting keeps the step and says how long to wait', () async {
      final step = OtpStep(
        ResetPassword(emailIdentifier),
        email,
        length: 6,
        resendAvailableAt: DateTime(2026),
      );
      final (machine, transport, _) = start(initial: step);
      transport.reply(AuthCall.requestReset, 429, null, {'retry-after': '30'});
      final state = await machine.dispatch(const .resendCode());
      expect(
        state,
        AuthState<Session>(
          step,
          failure: const TooManyAttempts(retryAfter: Duration(seconds: 30)),
        ),
      );
    });
  });
}
