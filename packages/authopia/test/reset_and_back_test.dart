import 'package:authopia/authopia.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

void main() {
  testWidgets('reset ends on sign-in, with a notice and the email filled', (
    tester,
  ) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
    transport
      ..reply(AuthCall.requestReset)
      ..reply(AuthCall.verifyReset, body: {'token': 'r1'})
      ..reply(AuthCall.resetPassword);

    await tap(tester, 'link:forgotPassword');
    expect(stepShown(tester), 'forgotPassword');
    await type(tester, 'email', email);
    await tap(tester, 'action');

    expect(stepShown(tester), 'otp:ResetPassword');
    await tester.enterText(find.byKey(const Key('otp')), '123456');
    await tester.pumpAndSettle();

    expect(stepShown(tester), 'newPassword');
    await type(tester, 'password', strongPassword);
    await type(tester, 'confirmPassword', strongPassword);
    await tap(tester, 'action');

    expect(stepShown(tester), 'signIn');
    expect(find.text('passwordChanged'), findsOneWidget);
    final emailField = tester.widget<TextField>(
      find.byKey(const Key('field:email')),
    );
    expect(emailField.controller!.text, email);
    expect(transport.bodyOf(AuthCall.resetPassword), {
      'token': 'r1',
      'password': strongPassword,
    });
  });

  testWidgets('the back link and the system back go one step back', (
    tester,
  ) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
    transport.reply(AuthCall.requestReset);
    await tap(tester, 'link:forgotPassword');
    await type(tester, 'email', email);
    await tap(tester, 'action');
    expect(stepShown(tester), 'otp:ResetPassword');

    // System back (Android back button, iOS swipe).
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(stepShown(tester), 'forgotPassword');

    await tap(tester, 'link:back');
    expect(stepShown(tester), 'signIn');
  });

  testWidgets('system back on sign-in leaves the route', (tester) async {
    final transport = RecordingTransport();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            key: const Key('open'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body: AuthFlow<Session>(
                    config: testConfig(),
                    skin: TestSkin(),
                    transport: transport,
                  ),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tap(tester, 'open');
    expect(stepShown(tester), 'signIn');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('step')), findsNothing);
    expect(find.byKey(const Key('open')), findsOneWidget);
  });

  testWidgets('a call left behind by back is cancelled', (tester) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
    final pending = transport.hold(AuthCall.requestReset);
    await tap(tester, 'link:forgotPassword');
    await type(tester, 'email', email);
    await tester.tap(find.byKey(const Key('action')));
    await tester.pump();
    expect(find.text('busy'), findsOneWidget);

    await tap(tester, 'link:back');
    expect(stepShown(tester), 'signIn');
    expect(transport.signals.single!.isCancelled, isTrue);
    pending.completeError(TransportException('aborted'));
    await tester.pumpAndSettle();
    expect(stepShown(tester), 'signIn');
  });
}
