import 'package:authopia_core/authopia_core.dart';
import 'package:authopia_testing/authopia_testing.dart';
import 'package:test/test.dart';

final _config = MatrixCase(
  identifier: .email,
  signUp: .otpSameAsIdentifier,
  secondFactor: .off,
  forgotPassword: .off,
  verifyReset: false,
  resend: true,
  sessionAfter: true,
).config;

const _signIn = SubmitForm({'email': 'a@b.co', 'password': 'secret'});

Matcher _failsWith(List<String> fragments) => throwsA(
  isA<ScenarioFailure>().having(
    (f) => f.toString(),
    'message',
    allOf([for (final fragment in fragments) contains(fragment)]),
  ),
);

void main() {
  test('a matching scenario returns the final state', () async {
    final transport = RecordingTransport();
    final state = await const Scenario('sign in', [
      ScenarioStep(
        _signIn,
        replies: [
          Reply(AuthCall.signIn, body: {'token': 't'}),
        ],
        calls: [AuthCall.signIn],
        expect: .authenticated,
      ),
    ]).run(_config, transport: transport);
    expect(state.step, const Authenticated(MatrixSession('t')));
    expect(transport.calls, [AuthCall.signIn]);
  });

  test('a wrong step names the step and both kinds', () {
    expect(
      const Scenario('goes nowhere', [
        ScenarioStep(.goToSignUp(), expect: .signUp),
        ScenarioStep(.back(), expect: .signUp),
      ]).run(_config),
      _failsWith([
        'Scenario "goes nowhere" failed at step 2 (back)',
        'step: expected signUp, got signIn',
        '1. goToSignUp → signUp',
      ]),
    );
  });

  test('a missing call is reported, with the unused reply', () {
    expect(
      const Scenario('no call', [
        ScenarioStep(
          .submit({}),
          replies: [Reply(AuthCall.signIn)],
          calls: [AuthCall.signIn],
        ),
      ]).run(_config),
      _failsWith([
        'calls: expected signIn, got nothing',
        'replies never used: signIn',
      ]),
    );
  });

  test('an unscripted call is reported', () {
    expect(
      const Scenario('surprise', [ScenarioStep(_signIn)]).run(_config),
      _failsWith(['called signIn, which had no scripted reply']),
    );
  });

  test('a wrong failure is reported', () {
    expect(
      const Scenario('wrong failure', [
        ScenarioStep(
          _signIn,
          replies: [Reply(AuthCall.signIn, status: 401)],
          failure: WrongCode(),
        ),
      ]).run(_config),
      _failsWith(['failure: expected WrongCode(), got InvalidCredentials()']),
    );
  });

  test('the clock moves before an event', () async {
    final clock = TestClock();
    await const Scenario('cooldown', [
      ScenarioStep(.goToSignUp()),
      ScenarioStep(
        .submit({
          'email': 'a@b.co',
          'password': matrixPassword,
          'confirmPassword': matrixPassword,
        }),
        replies: [Reply(AuthCall.signUp)],
        expect: .verifySignUpCode,
      ),
      ScenarioStep(.resendCode(), calls: []),
      ScenarioStep(
        .resendCode(),
        advance: Duration(seconds: 60),
        replies: [Reply(AuthCall.resendSignUpOtp)],
        calls: [AuthCall.resendSignUpOtp],
      ),
    ]).run(_config, clock: clock);
    expect(clock.now, DateTime(2026).add(const Duration(seconds: 60)));
  });

  test('StepKind reads the OTP purpose', () {
    final identifier = const IdentifierSpec.email().identify('a@b.co')!;
    expect(
      StepKind.of(OtpStep(VerifySignUp(identifier), '', length: 6)),
      StepKind.verifySignUpCode,
    );
    expect(
      StepKind.of(const OtpStep(SignInChallenge('c'), '', length: 6)),
      StepKind.signInChallengeCode,
    );
    expect(
      StepKind.of(OtpStep(ResetPassword(identifier), '', length: 6)),
      StepKind.resetCode,
    );
  });
}
