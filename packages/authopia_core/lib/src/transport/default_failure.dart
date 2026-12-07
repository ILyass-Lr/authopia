import '../config/auth_endpoints.dart';
import '../flow/auth_failure.dart';
import 'auth_transport.dart';

const _verifyCalls = {
  AuthCall.verifySignUp,
  AuthCall.verifySignInChallenge,
  AuthCall.verifyReset,
};

/// The failure for an error [response] when the app's `FailureMapper`
/// returns `null` or there is none.
///
/// Reliable for the universal cases: 429 is [TooManyAttempts] (with a
/// numeric `Retry-After`), 5xx is [ServerFailure].
///
/// The rest are guesses from the status, because most backends put the
/// meaning in the body instead: 401/403 on sign-in is [InvalidCredentials],
/// 409 on sign-up is [AccountExists], 400/401/422 on a verify call is
/// [WrongCode] and 410 there is [CodeExpired]. Anything else is
/// [ServerFailure].
AuthFailure defaultFailure(AuthCall call, TransportResponse response) {
  final status = response.statusCode;
  final verifying = _verifyCalls.contains(call);
  return switch (status) {
    429 => TooManyAttempts(
      retryAfter: _seconds(response.headers['retry-after']),
    ),
    >= 500 => ServerFailure(status),
    401 || 403 when call == AuthCall.signIn => const InvalidCredentials(),
    409 when call == AuthCall.signUp => const AccountExists(),
    400 || 401 || 422 when verifying => const WrongCode(),
    410 when verifying => const CodeExpired(),
    _ => ServerFailure(status),
  };
}

Duration? _seconds(String? value) =>
    switch (int.tryParse(value?.trim() ?? '')) {
      final seconds? when seconds >= 0 => Duration(seconds: seconds),
      _ => null,
    };
