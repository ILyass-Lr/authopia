import 'package:authopia/authopia.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

void main() {
  testWidgets('no error while typing the first time; one after leaving', (
    tester,
  ) async {
    await pumpFlow(tester);
    await tester.tap(find.byKey(const Key('field:email')));
    await type(tester, 'email', 'amina@');
    await tester.pump();
    expect(errorOf(tester, 'email'), isNull);

    // Leave the field.
    await tester.tap(find.byKey(const Key('field:password')));
    await tester.pump();
    expect(errorOf(tester, 'email'), 'InvalidEmail()');

    // From now on it updates as the user types.
    await type(tester, 'email', email);
    await tester.pump();
    expect(errorOf(tester, 'email'), isNull);
  });

  testWidgets('submit shows every error and calls nothing', (tester) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
    await tap(tester, 'action');
    expect(errorOf(tester, 'email'), 'Required()');
    expect(errorOf(tester, 'password'), 'Required()');
    expect(transport.calls, isEmpty);
  });

  testWidgets('a server field error stays until that field is edited', (
    tester,
  ) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
    await tap(tester, 'link:createAccount');
    transport.reply(
      AuthCall.signUp,
      status: 422,
      body: {
        'errors': {
          'email': ['The email has already been taken.'],
        },
      },
    );
    await type(tester, 'email', email);
    await type(tester, 'password', strongPassword);
    await type(tester, 'confirmPassword', strongPassword);
    await tap(tester, 'field:terms');
    await tap(tester, 'action');

    expect(stepShown(tester), 'signUp');
    expect(
      errorOf(tester, 'email'),
      'ServerMessage(The email has already been taken.)',
    );

    // Editing another field keeps it.
    await type(tester, 'password', '${strongPassword}x');
    await type(tester, 'confirmPassword', '${strongPassword}x');
    await tester.pump();
    expect(errorOf(tester, 'email'), contains('already been taken'));

    // Editing the email clears it.
    await type(tester, 'email', 'other@example.ma');
    await tester.pump();
    expect(errorOf(tester, 'email'), isNull);
  });

  testWidgets('a confirmation re-checks when the password changes', (
    tester,
  ) async {
    await pumpFlow(tester);
    await tap(tester, 'link:createAccount');
    await type(tester, 'password', strongPassword);
    await type(tester, 'confirmPassword', strongPassword);
    await tap(tester, 'action'); // touches every field
    expect(errorOf(tester, 'confirmPassword'), isNull);

    await type(tester, 'password', '$strongPassword!');
    await tester.pump();
    expect(errorOf(tester, 'confirmPassword'), 'MustMatch(password)');
  });
}
