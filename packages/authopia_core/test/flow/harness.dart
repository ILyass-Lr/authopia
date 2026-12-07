import 'dart:async';

import 'package:authopia_core/authopia_core.dart';

import '../config/fixtures.dart';

export '../config/fixtures.dart';

/// A scripted [AuthTransport]: each call answers with the next reply queued
/// for its [AuthCall]. An unscripted call throws, so a test also proves no
/// unexpected endpoint was hit. (Phase 4 turns this into the public
/// recording fake.)
final class FakeTransport implements AuthTransport {
  /// Every request sent, in order.
  final List<TransportRequest> requests = [];

  /// The cancel signal of each request, in order.
  final List<CancelSignal?> signals = [];

  final Map<AuthCall, List<FutureOr<TransportResponse> Function()>> _replies =
      {};

  /// The calls made, in order.
  List<AuthCall> get calls => [for (final r in requests) r.call];

  /// The body of the last request to [call].
  Json bodyOf(AuthCall call) => requests.lastWhere((r) => r.call == call).body;

  void reply(
    AuthCall call, [
    int status = 200,
    Json? body,
    Map<String, String> headers = const {},
  ]) =>
      _queue(call).add(() => TransportResponse(status, body, headers: headers));

  void offline(AuthCall call) =>
      _queue(call).add(() => throw TransportException('offline'));

  /// Keeps [call] pending until the returned completer completes.
  Completer<TransportResponse> hold(AuthCall call) {
    final completer = Completer<TransportResponse>();
    _queue(call).add(() => completer.future);
    return completer;
  }

  List<FutureOr<TransportResponse> Function()> _queue(AuthCall call) =>
      _replies.putIfAbsent(call, () => []);

  @override
  Future<TransportResponse> send(
    TransportRequest request, {
    CancelSignal? cancel,
  }) async {
    requests.add(request);
    signals.add(cancel);
    final queue = _replies[request.call];
    if (queue == null || queue.isEmpty) {
      throw StateError('Unexpected call: ${request.call.name}');
    }
    return queue.removeAt(0)();
  }
}

/// A clock tests move by hand.
final class TestClock {
  DateTime now = DateTime(2026, 12, 7, 10);

  DateTime call() => now;

  void advance(Duration by) => now = now.add(by);
}

const email = 'amina@example.ma';
const strongPassword = 'Str0ng!pass';

final emailIdentifier = const IdentifierSpec.email().identify(email)!;

Map<String, String> signInInput({String password = 'secret'}) => {
  'email': email,
  'password': password,
};

Map<String, String> signUpInput() => {
  'email': email,
  'password': strongPassword,
  'confirmPassword': strongPassword,
  'terms': 'true',
};

Map<String, String> newPasswordInput() => {
  'password': strongPassword,
  'confirmPassword': strongPassword,
};

/// The email-password preset with a second factor on.
AuthConfig<Session> withSecondFactor(AuthConfig<Session> config) =>
    config.copyWith(
      signIn: const SignInConfig(identifier: .email(), secondFactor: .otp()),
    );

/// A machine over [config] (the email-password preset by default).
(AuthMachine<Session>, FakeTransport, TestClock) start({
  AuthConfig<Session>? config,
  AuthStep<Session> initial = const SignInStep(),
}) {
  final transport = FakeTransport();
  final clock = TestClock();
  final machine = AuthMachine(
    config: config ?? AuthConfig.emailPassword(endpoints: endpoints()),
    transport: transport,
    clock: clock.call,
    initial: initial,
  );
  return (machine, transport, clock);
}

OtpStep otpStep(
  OtpPurpose purpose,
  TestClock clock, {
  String target = email,
  bool canResend = true,
}) => OtpStep(
  purpose,
  target,
  length: 6,
  resendAvailableAt: canResend
      ? clock.now.add(const Duration(seconds: 60))
      : null,
);

/// [e] with some endpoints replaced.
AuthEndpoints<Session> copyEndpoints(
  AuthEndpoints<Session> e, {
  Endpoint<SignUpRequest, Session>? signUp,
  Endpoint<VerifySignUpRequest, Session>? verifySignUp,
  Endpoint<ResendChallengeRequest, void>? resendSignInChallenge,
  Endpoint<ResetPasswordRequest, Session>? resetPassword,
  FailureMapper? failure,
}) => AuthEndpoints(
  baseUrl: e.baseUrl,
  signIn: e.signIn,
  signInChallenge: e.signInChallenge,
  verifySignInChallenge: e.verifySignInChallenge,
  resendSignInChallenge: resendSignInChallenge ?? e.resendSignInChallenge,
  signUp: signUp ?? e.signUp,
  verifySignUp: verifySignUp ?? e.verifySignUp,
  resendSignUpOtp: e.resendSignUpOtp,
  requestReset: e.requestReset,
  verifyReset: e.verifyReset,
  resetPassword: resetPassword ?? e.resetPassword,
  failure: failure ?? e.failure,
);

/// The email-password preset with [change] applied to its endpoints.
AuthConfig<Session> emailConfig({
  AuthEndpoints<Session> Function(AuthEndpoints<Session> e)? change,
  Set<String> omit = const {},
  SignUpVerification verification = const .otp(channel: .email),
  List<Rule> passwordRules = Rule.strongPassword,
}) {
  final base = endpoints(omit: omit);
  return AuthConfig.emailPassword(
    endpoints: change == null ? base : change(base),
    verification: verification,
    passwordRules: passwordRules,
  );
}

final code = OtpCode.tryParse('123456', length: 6)!;
