import 'package:authopia/authopia.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

void main() {
  testWidgets('an app-owned controller drives the flow and outlives it', (
    tester,
  ) async {
    final transport = RecordingTransport()
      ..reply(AuthCall.signIn, body: {'token': 't1'});
    final auth = AuthController<Session>(
      config: testConfig(),
      transport: transport,
    );
    addTearDown(auth.dispose);
    // What a router's refreshListenable sees.
    final seen = <AuthStep<Session>>[];
    auth.addListener(() => seen.add(auth.value.step));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AuthFlow<Session>.controller(
            controller: auth,
            skin: TestSkin(),
          ),
        ),
      ),
    );
    await type(tester, 'email', email);
    await type(tester, 'password', 'secret');
    await tap(tester, 'action');

    expect(auth.value.step, Authenticated(Session('t1')));
    expect(seen.last, Authenticated(Session('t1')));

    // Removing the UI leaves the app's controller usable.
    await tester.pumpWidget(const SizedBox());
    auth.restart();
    expect(auth.value.step, const SignInStep());
  });

  test('typed access to the session', () {
    final auth = AuthController<Session>(
      config: testConfig(),
      transport: RecordingTransport(),
      initial: Authenticated(Session('t1')),
    );
    addTearDown(auth.dispose);
    final Session? session = switch (auth.value.step) {
      Authenticated(:final session) => session,
      _ => null,
    };
    expect(session, Session('t1'));
  });
}
