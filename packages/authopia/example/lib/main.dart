import 'package:authopia/authopia.dart';
import 'package:material_ui/material_ui.dart';

import 'src/demo_backend.dart';
import 'src/demo_config.dart';
import 'src/material_skin.dart';

void main() => runApp(ExampleApp());

/// Shows the auth flow until the user is signed in, then a home screen.
class ExampleApp extends StatefulWidget {
  ExampleApp({super.key, DemoBackend? backend})
    : backend = backend ?? DemoBackend();

  /// The in-memory API the flows talk to.
  final DemoBackend backend;

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  DemoSession? _session;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Authopia demo',
    theme: ThemeData(colorSchemeSeed: Colors.indigo),
    home: switch (_session) {
      final session? => _Home(
        session: session,
        onSignOut: () => setState(() => _session = null),
      ),
      null => Scaffold(
        appBar: AppBar(title: const Text('Authopia demo')),
        body: Column(
          children: [
            const _DemoHint(),
            Expanded(
              child: AuthFlow<DemoSession>(
                config: demoConfig,
                skin: const MaterialAuthSkin(),
                transport: widget.backend,
                onAuthenticated: (session) =>
                    setState(() => _session = session),
              ),
            ),
          ],
        ),
      ),
    },
  );
}

class _DemoHint extends StatelessWidget {
  const _DemoHint();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    padding: const EdgeInsets.all(12),
    child: const Text(
      'Demo account: ${DemoBackend.demoEmail} / ${DemoBackend.demoPassword}. '
      'Every code is ${DemoBackend.demoCode}.',
      textAlign: TextAlign.center,
    ),
  );
}

class _Home extends StatelessWidget {
  const _Home({required this.session, required this.onSignOut});

  final DemoSession session;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Home')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Signed in as ${session.email}', key: const Key('home')),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onSignOut, child: const Text('Sign out')),
        ],
      ),
    ),
  );
}
