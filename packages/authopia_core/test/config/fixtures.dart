import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

/// Stands in for an app's session DTO.
final class Session(final String token) {
  factory fromJson(Json json) => Session(json['token']! as String);

  @override
  bool operator ==(Object other) => other is Session && other.token == token;

  @override
  int get hashCode => token.hashCode;

  @override
  String toString() => 'Session($token)';
}

Json _identifier(Identifier identifier) => switch (identifier) {
  EmailIdentifier(:final email) => {'email': email},
  PhoneIdentifier(:final phone) => {'phone': phone},
};

/// Every endpoint, except those named in [omit]. `signIn.parse` in [omit]
/// drops the sign-in parse function; [path] replaces the sign-in path.
AuthEndpoints<Session> endpoints({
  Set<String> omit = const {},
  String signInPath = '/auth/login',
}) => AuthEndpoints(
  baseUrl: Uri.parse('https://api.example.com'),
  signIn: omit.contains('signIn.parse')
      ? .post(
          signInPath,
          body: (r) => {..._identifier(r.identifier), 'password': r.password},
        )
      : .post(
          signInPath,
          body: (r) => {..._identifier(r.identifier), 'password': r.password},
          parse: Session.fromJson,
        ),
  signInChallenge: omit.contains('signInChallenge')
      ? null
      : (json) => switch (json['challengeId']) {
          final String id => Challenge(id),
          _ => null,
        },
  verifySignInChallenge: omit.contains('verifySignInChallenge')
      ? null
      : .post(
          '/auth/login/verify',
          body: (r) => {'challengeId': r.challengeId, 'code': r.code},
          parse: Session.fromJson,
        ),
  signUp: omit.contains('signUp')
      ? null
      : .post(
          '/auth/register',
          body: (r) => {for (final name in r.form.fields) name: r.form[name]},
        ),
  verifySignUp: omit.contains('verifySignUp')
      ? null
      : .post(
          '/auth/verify',
          body: (r) => {'target': r.target, 'code': r.code},
          parse: Session.fromJson,
        ),
  resendSignUpOtp: omit.contains('resendSignUpOtp')
      ? null
      : .post('/auth/verify/resend', body: (r) => {'target': r.target}),
  requestReset: omit.contains('requestReset')
      ? null
      : .post('/auth/forgot', body: (r) => _identifier(r.identifier)),
  verifyReset: omit.contains('verifyReset')
      ? null
      : .post(
          '/auth/forgot/verify',
          body: (r) => {..._identifier(r.identifier), 'code': r.code},
          parse: (json) => json['token']! as String,
        ),
  resetPassword: omit.contains('resetPassword')
      ? null
      : .post(
          '/auth/reset',
          body: (r) => {'token': r.resetToken, 'password': r.password},
        ),
);

/// Matches an [AuthConfigException] with a problem containing [text].
Matcher throwsProblem(String text) => throwsA(
  isA<AuthConfigException>().having(
    (e) => e.problems,
    'problems',
    anyElement(contains(text)),
  ),
);
