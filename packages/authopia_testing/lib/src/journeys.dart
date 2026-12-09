import 'package:authopia_core/authopia_core.dart';

import 'auth_matrix.dart';
import 'recording_transport.dart';
import 'scenario.dart';

// The standard journeys of a matrix case, written from the case's axes
// alone: a second, declarative statement of the flow's transition table.
// Running them checks the machine against the spec, not against itself.

const _code = '123456';
const _cooldown = Duration(seconds: 60);
const Json _session = {'token': 't'};

/// The standard journeys for [c]: sign-in, a wrong password, sign-up, an
/// unverified sign-in, password reset, and back/cancel navigation.
List<Scenario> journeys(MatrixCase c) => [
  _signIn(c),
  _wrongPassword(c),
  _signUp(c),
  _unverifiedSignIn(c),
  _reset(c),
  _backAndCancel(c),
];

/// The step a session-returning call leads to.
StepKind _afterSession(MatrixCase c) =>
    c.sessionAfter ? StepKind.authenticated : StepKind.signIn;

Json? _sessionBody(MatrixCase c) => c.sessionAfter ? _session : null;

Scenario _signIn(MatrixCase c) => Scenario('sign in', [
  if (c.secondFactor == SecondFactorAxis.otp) ...[
    ScenarioStep(
      .submit(c.signInInput()),
      replies: const [
        Reply(AuthCall.signIn, body: {'challengeId': 'ch1'}),
      ],
      calls: const [AuthCall.signIn],
      expect: .signInChallengeCode,
    ),
    _resend(
      c,
      AuthCall.resendSignInChallenge,
      expect: .signInChallengeCode,
      available: c.resend,
    ),
    const ScenarioStep(
      .submitCode(_code),
      replies: [Reply(AuthCall.verifySignInChallenge, body: _session)],
      calls: [AuthCall.verifySignInChallenge],
      expect: .authenticated,
    ),
  ] else
    ScenarioStep(
      .submit(c.signInInput()),
      replies: const [Reply(AuthCall.signIn, body: _session)],
      calls: const [AuthCall.signIn],
      expect: .authenticated,
    ),
]);

Scenario _wrongPassword(MatrixCase c) => Scenario('wrong password', [
  // An invalid form never reaches the backend.
  const ScenarioStep(.submit({}), calls: [], expect: .signIn),
  ScenarioStep(
    .submit(c.signInInput()),
    replies: const [
      Reply(AuthCall.signIn, status: 400, body: {'error': 'bad_credentials'}),
    ],
    calls: const [AuthCall.signIn],
    expect: .signIn,
    failure: const InvalidCredentials(),
  ),
]);

Scenario _signUp(MatrixCase c) {
  if (c.signUp == SignUpAxis.off) {
    return const Scenario('sign-up is off', [
      ScenarioStep(.goToSignUp(), calls: [], expect: .signIn),
    ]);
  }
  return Scenario('sign up', [
    const ScenarioStep(.goToSignUp(), calls: [], expect: .signUp),
    ScenarioStep(
      .submit(c.signUpInput()),
      replies: [Reply(AuthCall.signUp, body: _sessionBody(c))],
      calls: const [AuthCall.signUp],
      expect: c.verifiesSignUp ? .verifySignUpCode : _afterSession(c),
    ),
    if (c.verifiesSignUp) ...[
      _resend(
        c,
        AuthCall.resendSignUpOtp,
        expect: .verifySignUpCode,
        available: c.resend,
      ),
      const ScenarioStep(
        .submitCode(_code),
        replies: [
          Reply(
            AuthCall.verifySignUp,
            status: 400,
            body: {'error': 'wrong_code'},
          ),
        ],
        calls: [AuthCall.verifySignUp],
        expect: .verifySignUpCode,
        failure: WrongCode(),
      ),
      ScenarioStep(
        const .submitCode(_code),
        replies: [Reply(AuthCall.verifySignUp, body: _sessionBody(c))],
        calls: const [AuthCall.verifySignUp],
        expect: _afterSession(c),
      ),
    ],
  ]);
}

Scenario _unverifiedSignIn(MatrixCase c) {
  const notVerified = Reply(
    AuthCall.signIn,
    status: 403,
    body: {'error': 'not_verified'},
  );
  if (!c.verifiesSignUp) {
    // Without a sign-up code to send, it is just a failure.
    return Scenario('unverified sign-in shows a failure', [
      ScenarioStep(
        .submit(c.signInInput()),
        replies: const [notVerified],
        calls: const [AuthCall.signIn],
        expect: .signIn,
        failure: const AccountNotVerified(),
      ),
    ]);
  }
  return Scenario('unverified sign-in goes to the code', [
    ScenarioStep(
      .submit(c.signInInput()),
      replies: [
        notVerified,
        if (c.resend) const Reply(AuthCall.resendSignUpOtp),
      ],
      calls: [AuthCall.signIn, if (c.resend) AuthCall.resendSignUpOtp],
      expect: .verifySignUpCode,
    ),
    // Back returns where the code came from: sign-in, not sign-up.
    const ScenarioStep(.back(), calls: [], expect: .signIn),
  ]);
}

Scenario _reset(MatrixCase c) {
  if (c.forgotPassword == ForgotPasswordAxis.off) {
    return const Scenario('reset is off', [
      ScenarioStep(.goToForgotPassword(), calls: [], expect: .signIn),
    ]);
  }
  return Scenario('password reset', [
    const ScenarioStep(
      .goToForgotPassword(),
      calls: [],
      expect: .forgotPassword,
    ),
    ScenarioStep(
      .submit(c.forgotInput()),
      replies: const [Reply(AuthCall.requestReset)],
      calls: const [AuthCall.requestReset],
      expect: .resetCode,
    ),
    // A reset code can always be resent: requestReset sends a new one.
    _resend(c, AuthCall.requestReset, expect: .resetCode, available: true),
    _resetCode(c),
    ScenarioStep(
      .submit(c.newPasswordInput()),
      replies: [Reply(AuthCall.resetPassword, body: _sessionBody(c))],
      calls: const [AuthCall.resetPassword],
      expect: _afterSession(c),
    ),
  ]);
}

ScenarioStep _resetCode(MatrixCase c) => c.verifyReset
    ? const ScenarioStep(
        .submitCode(_code),
        replies: [
          Reply(AuthCall.verifyReset, body: {'resetToken': 'r1'}),
        ],
        calls: [AuthCall.verifyReset],
        expect: .newPassword,
      )
    // Without verifyReset the code travels with the new password.
    : const ScenarioStep(.submitCode(_code), calls: [], expect: .newPassword);

Scenario _backAndCancel(MatrixCase c) => Scenario('back and cancel', [
  if (c.signUp != SignUpAxis.off) ...[
    const ScenarioStep(.goToSignUp(), calls: [], expect: .signUp),
    if (c.verifiesSignUp) ...[
      ScenarioStep(
        .submit(c.signUpInput()),
        replies: const [Reply(AuthCall.signUp)],
        calls: const [AuthCall.signUp],
        expect: .verifySignUpCode,
      ),
      const ScenarioStep(.back(), calls: [], expect: .signUp),
    ],
    const ScenarioStep(.back(), calls: [], expect: .signIn),
  ],
  if (c.secondFactor == SecondFactorAxis.otp) ...[
    ScenarioStep(
      .submit(c.signInInput()),
      replies: const [
        Reply(AuthCall.signIn, body: {'challengeId': 'ch1'}),
      ],
      calls: const [AuthCall.signIn],
      expect: .signInChallengeCode,
    ),
    const ScenarioStep(.back(), calls: [], expect: .signIn),
  ],
  if (c.forgotPassword != ForgotPasswordAxis.off) ...[
    const ScenarioStep(
      .goToForgotPassword(),
      calls: [],
      expect: .forgotPassword,
    ),
    ScenarioStep(
      .submit(c.forgotInput()),
      replies: const [Reply(AuthCall.requestReset)],
      calls: const [AuthCall.requestReset],
      expect: .resetCode,
    ),
    const ScenarioStep(.back(), calls: [], expect: .forgotPassword),
    ScenarioStep(
      .submit(c.forgotInput()),
      replies: const [Reply(AuthCall.requestReset)],
      calls: const [AuthCall.requestReset],
      expect: .resetCode,
    ),
    _resetCode(c),
    const ScenarioStep(.back(), calls: [], expect: .forgotPassword),
    const ScenarioStep(.goToSignIn(), calls: [], expect: .signIn),
  ],
  // Back on sign-in goes nowhere.
  const ScenarioStep(.back(), calls: [], expect: .signIn),
]);

/// Resend: nothing before the cooldown; after it, a call if [available].
ScenarioStep _resend(
  MatrixCase c,
  AuthCall call, {
  required StepKind expect,
  required bool available,
}) => ScenarioStep(
  const .resendCode(),
  advance: _cooldown,
  replies: [if (available) Reply(call)],
  calls: [if (available) call],
  expect: expect,
);
