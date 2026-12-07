// Run the auth calls through the app's own Dio instance, so its
// interceptors (logging, headers, retries) apply to them too.

import 'package:authopia_core/authopia_core.dart';
import 'package:authopia_dio/authopia_dio.dart';
import 'package:dio/dio.dart';

AuthMachine<String> buildMachine(AuthConfig<String> config) {
  final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 10)))
    ..interceptors.add(LogInterceptor(requestBody: true));
  return AuthMachine(config: config, transport: DioAuthTransport(dio));
}

void main() {
  final machine = buildMachine(
    AuthConfig(
      signIn: const SignInConfig(identifier: .email()),
      endpoints: AuthEndpoints(
        baseUrl: Uri.parse('https://api.example.com'),
        signIn: .post(
          '/login',
          body: (r) => {'email': r.identifier.value, 'password': r.password},
          parse: (json) => json['token']! as String,
        ),
      ),
    ),
  );
  print(machine.state.step); // SignInStep(null)
}
