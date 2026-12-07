// Proves the packages install from git the way an app installs them: a
// throwaway app depends on authopia, authopia_dio and authopia_testing from
// this repository at a ref, resolves, and analyzes code using all three.
//
//   dart run tool/install_check.dart [--ref <tag or sha>]   (default: HEAD)
//
// It checks committed code only: uncommitted changes are not in the ref.

import 'dart:io';

Future<void> main(List<String> args) async {
  final ref = switch (args) {
    ['--ref', final ref] => ref,
    _ => (await _run('git', ['rev-parse', 'HEAD'])).trim(),
  };
  final repo = Directory.current.absolute.path;
  final app = await Directory.systemTemp.createTemp('authopia_install_');
  try {
    String dependency(String package) =>
        '''
  $package:
    git:
      url: $repo
      path: packages/$package
      ref: $ref''';

    File('${app.path}/pubspec.yaml').writeAsStringSync('''
name: install_check
publish_to: none
environment:
  sdk: ^3.14.0
dependencies:
  flutter:
    sdk: flutter
${dependency('authopia')}
${dependency('authopia_dio')}
dev_dependencies:
${dependency('authopia_testing')}
''');
    Directory('${app.path}/lib').createSync();
    File('${app.path}/lib/main.dart').writeAsStringSync('''
import 'package:authopia/authopia.dart';
import 'package:authopia_dio/authopia_dio.dart';
import 'package:authopia_testing/authopia_testing.dart';

final config = AuthConfig<String>.emailPassword(
  endpoints: AuthEndpoints(
    baseUrl: Uri.parse('https://api.example.com'),
    signIn: .post(
      '/login',
      body: (r) => {'email': r.identifier.value, 'password': r.password},
      parse: (json) => json['token']! as String,
    ),
    signUp: .post('/register', body: (r) => {}),
    verifySignUp: .post('/verify', body: (r) => {}),
    requestReset: .post('/forgot', body: (r) => {}),
    resetPassword: .post('/reset', body: (r) => {}),
  ),
);

final cases = authMatrix().length;
const transport = DioAuthTransport;
''');
    stdout.writeln('Installing from $repo at $ref ...');
    await _run('flutter', ['pub', 'get'], workingDirectory: app.path);
    await _run('flutter', ['analyze', 'lib'], workingDirectory: app.path);
    stdout.writeln(
      '✓ authopia, authopia_dio and authopia_testing install from git at $ref.',
    );
  } finally {
    app.deleteSync(recursive: true);
  }
}

Future<String> _run(
  String executable,
  List<String> args, {
  String? workingDirectory,
}) async {
  final result = await Process.run(
    executable,
    args,
    workingDirectory: workingDirectory,
    runInShell: true,
  );
  if (result.exitCode != 0) {
    stderr
      ..writeln('✗ $executable ${args.join(' ')} failed:')
      ..writeln(result.stdout)
      ..writeln(result.stderr);
    exit(1);
  }
  return result.stdout as String;
}
