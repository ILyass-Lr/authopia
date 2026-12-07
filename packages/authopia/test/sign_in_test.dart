import 'package:authopia/authopia.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

void main() {
  testWidgets('signs in and hands over the session once', (tester) async {
    final (:transport, clock: _, :sessions) = await pumpFlow(tester);
    expect(stepShown(tester), 'signIn');
    transport.reply(AuthCall.signIn, body: {'token': 't1'});

    await type(tester, 'email', ' $email ');
    await type(tester, 'password', 'secret');
    await tap(tester, 'action');

    expect(transport.calls, [AuthCall.signIn]);
    expect(transport.bodyOf(AuthCall.signIn), {
      'email': email,
      'password': 'secret',
    });
    expect(sessions, [Session('t1')]);
  });

  testWidgets('shows a failure and stays on sign-in', (tester) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
    transport.reply(AuthCall.signIn, status: 401);
    await type(tester, 'email', email);
    await type(tester, 'password', 'wrong');
    await tap(tester, 'action');

    expect(stepShown(tester), 'signIn');
    expect(find.text('InvalidCredentials()'), findsOneWidget);
  });

  testWidgets('busy disables the button and blocks a second call', (
    tester,
  ) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
    final pending = transport.hold(AuthCall.signIn);
    await type(tester, 'email', email);
    await type(tester, 'password', 'secret');
    await tester.tap(find.byKey(const Key('action')));
    await tester.pump();

    expect(find.text('busy'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.byKey(const Key('action')),
    );
    expect(button.onPressed, isNull);
    await tester.tap(find.byKey(const Key('action')), warnIfMissed: false);
    expect(transport.calls, [AuthCall.signIn]);

    pending.complete(const TransportResponse(401, null));
    await tester.pumpAndSettle();
    expect(find.text('signIn'), findsWidgets);
  });

  testWidgets('"Next" moves through the fields and "Done" submits', (
    tester,
  ) async {
    final (:transport, clock: _, :sessions) = await pumpFlow(tester);
    transport.reply(AuthCall.signIn, body: {'token': 't1'});

    await tester.tap(find.byKey(const Key('field:email')));
    await tester.enterText(find.byKey(const Key('field:email')), email);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    final password = tester.widget<TextField>(
      find.byKey(const Key('field:password')),
    );
    expect(password.focusNode!.hasFocus, isTrue);

    await tester.enterText(find.byKey(const Key('field:password')), 'secret');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(sessions, [Session('t1')]);
  });

  testWidgets('text inputs get keyboard and autofill from the field kind', (
    tester,
  ) async {
    await pumpFlow(tester);
    final email = tester.widget<TextField>(
      find.byKey(const Key('field:email')),
    );
    final password = tester.widget<TextField>(
      find.byKey(const Key('field:password')),
    );
    expect(email.keyboardType, TextInputType.emailAddress);
    expect(email.autofillHints, [AutofillHints.email]);
    expect(email.textInputAction, TextInputAction.next);
    expect(password.obscureText, isTrue);
    expect(password.autofillHints, [AutofillHints.password]);
    expect(password.textInputAction, TextInputAction.done);
  });
}
