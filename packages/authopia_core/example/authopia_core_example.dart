// Pure Dart: validate a form, load rules from JSON, and run a sign-in
// through the flow machine against a stand-in backend.
//
//   dart run example/authopia_core_example.dart

import 'package:authopia_core/authopia_core.dart';

Future<void> main() async {
  // Rules are data: errors are codes the app turns into its own text.
  const password = <Rule>[.required(), .minLength(8), .hasDigit()];
  print(password.allErrors('secret')); // [TooShort(8), MissingDigit()]

  // The same rules can come from remote config.
  final fromJson = RuleCodec().decode({
    'version': 1,
    'rules': [
      {'id': 'required'},
      {'id': 'minLength', 'min': 12},
    ],
  });
  print(fromJson.firstError('short')); // TooShort(12)

  // A config from a preset; the constructor checks it is consistent.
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

  final machine = AuthMachine(config: config, transport: _Backend());
  machine.states.listen((state) => print(state.step));
  await machine.dispatch(
    const .submit({'email': 'amina@example.com', 'password': 'secret'}),
  );
  // SignInStep(null) while busy, then
  // Authenticated<String>(token-for-amina@example.com)
  await machine.dispose();
}

/// Stands in for the network: accepts any password.
class _Backend implements AuthTransport {
  @override
  Future<TransportResponse> send(
    TransportRequest request, {
    CancelSignal? cancel,
  }) async =>
      TransportResponse(200, {'token': 'token-for-${request.body['email']}'});
}
