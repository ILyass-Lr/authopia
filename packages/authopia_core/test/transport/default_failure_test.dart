import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

AuthFailure _failure(
  AuthCall call,
  int status, [
  Map<String, String> headers = const {},
]) => defaultFailure(call, TransportResponse(status, null, headers: headers));

void main() {
  test('universal cases', () {
    for (final call in AuthCall.values) {
      expect(_failure(call, 429), const TooManyAttempts());
      expect(_failure(call, 500), const ServerFailure(500));
      expect(_failure(call, 503), const ServerFailure(503));
    }
  });

  test('Retry-After in seconds is kept; a date is ignored', () {
    expect(
      _failure(AuthCall.signIn, 429, {'retry-after': '120'}),
      const TooManyAttempts(retryAfter: Duration(minutes: 2)),
    );
    expect(
      _failure(AuthCall.signIn, 429, {
        'retry-after': 'Wed, 21 Oct 2026 07:28:00 GMT',
      }),
      const TooManyAttempts(),
    );
  });

  test('status guesses per call', () {
    expect(_failure(AuthCall.signIn, 401), const InvalidCredentials());
    expect(_failure(AuthCall.signIn, 403), const InvalidCredentials());
    expect(_failure(AuthCall.signUp, 409), const AccountExists());
    for (final call in [
      AuthCall.verifySignUp,
      AuthCall.verifySignInChallenge,
      AuthCall.verifyReset,
    ]) {
      for (final status in [400, 401, 422]) {
        expect(_failure(call, status), const WrongCode());
      }
      expect(_failure(call, 410), const CodeExpired());
    }
  });

  test('anything else is a server failure with its status', () {
    expect(_failure(AuthCall.signIn, 400), const ServerFailure(400));
    expect(_failure(AuthCall.signUp, 401), const ServerFailure(401));
    expect(_failure(AuthCall.requestReset, 404), const ServerFailure(404));
    expect(_failure(AuthCall.resetPassword, 422), const ServerFailure(422));
  });
}
