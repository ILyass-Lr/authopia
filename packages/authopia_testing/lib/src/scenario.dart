import 'package:authopia_core/authopia_core.dart';
import 'package:collection/collection.dart';

import 'recording_transport.dart';
import 'test_clock.dart';

/// What kind of step the flow is on, without its data, so one expectation
/// works across configs and session types. OTP steps are told apart by
/// purpose.
enum StepKind {
  /// [SignInStep].
  signIn,

  /// [SignUpStep].
  signUp,

  /// [ForgotPasswordStep].
  forgotPassword,

  /// [OtpStep] for [VerifySignUp].
  verifySignUpCode,

  /// [OtpStep] for [SignInChallenge].
  signInChallengeCode,

  /// [OtpStep] for [ResetPassword].
  resetCode,

  /// [NewPasswordStep].
  newPassword,

  /// [Authenticated].
  authenticated;

  /// The kind of [step].
  static StepKind of(AuthStep<Object?> step) => switch (step) {
    SignInStep() => signIn,
    SignUpStep() => signUp,
    ForgotPasswordStep() => forgotPassword,
    OtpStep(purpose: VerifySignUp()) => verifySignUpCode,
    OtpStep(purpose: SignInChallenge()) => signInChallengeCode,
    OtpStep(purpose: ResetPassword()) => resetCode,
    NewPasswordStep() => newPassword,
    Authenticated() => authenticated,
  };
}

/// One user action in a [Scenario] and what it must lead to.
final class const ScenarioStep(
  /// What the user does.
  final AuthEvent event, {

  /// Replies queued before [event]. Every one must be used by this step.
  final List<Reply> replies = const [],

  /// The endpoints [event] must call, in order; `[]` asserts no call.
  /// `null` skips the check (unscripted calls still fail).
  final List<AuthCall>? calls,

  /// The kind of step [event] must lead to; `null` skips the check.
  final StepKind? expect,

  /// The failure [event] must lead to; `null` skips the check.
  final AuthFailure? failure,

  /// How far to move the clock before [event] (for resend cooldowns).
  final Duration advance = Duration.zero,
}) {
  /// Creates a step.
  this;
}

/// Thrown when a [Scenario] step does not do what it says.
final class ScenarioFailure(
  /// The scenario's name.
  final String scenario,

  /// The failing step, counted from 1.
  final int step,

  /// The failing step's event.
  final String event,

  /// What went wrong, one line each.
  final List<String> problems,

  /// What the steps before it did.
  final List<String> transcript,
) implements Exception {
  /// Creates the failure.
  this;

  @override
  String toString() => [
    'Scenario "$scenario" failed at step $step ($event):',
    for (final problem in problems) '  - $problem',
    if (transcript.isNotEmpty) ...['Steps before it:', ...transcript],
  ].join('\n');
}

/// A scripted walk through the auth flow: user actions, the replies the
/// backend gives, and the step and endpoint calls each action must lead to.
///
/// Framework-agnostic: [run] throws a [ScenarioFailure], which fails a test
/// under `package:test` or `flutter_test` alike.
///
/// ```dart
/// await Scenario('sign up with a code', [
///   .new(const .goToSignUp(), expect: .signUp),
///   .new(.submit(input),
///       replies: [Reply(.signUp)], calls: [.signUp],
///       expect: .verifySignUpCode),
///   .new(const .submitCode('123456'),
///       replies: [Reply(.verifySignUp, body: {'token': 't'})],
///       calls: [.verifySignUp], expect: .authenticated),
/// ]).run(config);
/// ```
final class const Scenario(
  /// A name for failure messages and test names.
  final String name,

  /// The actions, in order.
  final List<ScenarioStep> steps,
) {
  /// Creates a scenario.
  this;

  /// Runs the steps on a fresh [AuthMachine] over [config] and returns the
  /// final state.
  ///
  /// Uses [transport] and [clock] when given (to inspect them afterwards),
  /// fresh ones otherwise. Throws a [ScenarioFailure] at the first step
  /// that does not match.
  Future<AuthState<S>> run<S>(
    AuthConfig<S> config, {
    RecordingTransport? transport,
    TestClock? clock,
    AuthStep<S> initial = const SignInStep(),
    FieldsResolver? fields,
  }) async {
    final recording = transport ?? RecordingTransport();
    final time = clock ?? TestClock();
    final machine = AuthMachine(
      config: config,
      transport: recording,
      clock: time.call,
      initial: initial,
      fields: fields,
    );
    final transcript = <String>[];
    try {
      for (final (index, step) in steps.indexed) {
        final number = index + 1;
        final event = _describe(step.event);
        ScenarioFailure fail(List<String> problems) =>
            ScenarioFailure(name, number, event, problems, transcript);

        time.advance(step.advance);
        step.replies.forEach(recording.add);
        final before = recording.requests.length;

        final AuthState<S> state;
        try {
          state = await machine.dispatch(step.event);
        } on UnexpectedCallError catch (error) {
          throw fail([
            'called ${error.request.call.name}, which had no scripted reply',
          ]);
        } on Object catch (error) {
          throw fail(['threw $error']);
        }

        final made = recording.calls.sublist(before);
        final kind = StepKind.of(state.step);
        final problems = [
          if (step.calls case final expected?
              when !const ListEquality<AuthCall>().equals(expected, made))
            'calls: expected ${_names(expected)}, got ${_names(made)}',
          if (recording.pending case final unused when unused.isNotEmpty)
            'replies never used: ${_names(unused)}',
          if (step.expect case final expected? when expected != kind)
            'step: expected ${expected.name}, got ${kind.name} (${state.step})',
          if (step.failure case final expected? when expected != state.failure)
            'failure: expected $expected, got ${state.failure}',
        ];
        if (problems.isNotEmpty) throw fail(problems);
        transcript.add(
          '  $number. $event → ${kind.name}'
          '${made.isEmpty ? '' : ' (called ${_names(made)})'}',
        );
      }
      return machine.state;
    } finally {
      await machine.dispose();
    }
  }

  static String _names(List<AuthCall> calls) =>
      calls.isEmpty ? 'nothing' : calls.map((c) => c.name).join(', ');

  static String _describe(AuthEvent event) => switch (event) {
    SubmitForm(:final input) => 'submit $input',
    SubmitCode(:final code) => 'submitCode $code',
    ResendCode() => 'resendCode',
    GoToSignUp() => 'goToSignUp',
    GoToForgotPassword() => 'goToForgotPassword',
    GoToSignIn() => 'goToSignIn',
    GoBack() => 'back',
  };
}
