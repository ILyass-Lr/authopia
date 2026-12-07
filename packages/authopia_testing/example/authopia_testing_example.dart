// Test an app's auth config without widgets or network: script what the
// backend answers and assert the step and the exact calls of each action.
// Put this in a test file and call it from `test(...)`.

import 'package:authopia_core/authopia_core.dart';
import 'package:authopia_testing/authopia_testing.dart';

final config = AuthConfig<String>(
  signIn: const SignInConfig(identifier: .email()),
  endpoints: AuthEndpoints(
    baseUrl: Uri.parse('https://api.example.com'),
    signIn: .post(
      '/login',
      body: (r) => {'email': r.identifier.value, 'password': r.password},
      parse: (json) => json['token']! as String,
    ),
  ),
);

Future<void> main() async {
  // Throws a ScenarioFailure naming the step if anything differs.
  await const Scenario('sign in, after a wrong password', [
    ScenarioStep(
      .submit({'email': 'amina@example.com', 'password': 'wrong'}),
      replies: [Reply(AuthCall.signIn, status: 401)],
      calls: [AuthCall.signIn],
      expect: .signIn,
      failure: InvalidCredentials(),
    ),
    ScenarioStep(
      .submit({'email': 'amina@example.com', 'password': 'right'}),
      replies: [
        Reply(AuthCall.signIn, body: {'token': 't1'}),
      ],
      calls: [AuthCall.signIn],
      expect: .authenticated,
    ),
  ]).run(config);

  // The package's own matrix: every pair of auth options, checked.
  print('${authMatrix().length} configs cover every pair of options.');
}
