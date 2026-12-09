import 'package:authopia/authopia.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

Future<void> _submitSignUp(WidgetTester tester) async {
  await tap(tester, 'link:createAccount');
  await type(tester, 'email', email);
  await type(tester, 'password', strongPassword); // 11 characters
  await type(tester, 'confirmPassword', strongPassword);
  await tap(tester, 'field:terms');
  await tap(tester, 'action');
}

void main() {
  group('rule overrides', () {
    testWidgets('from above the app', (tester) async {
      final (:transport, clock: _, sessions: _) = await pumpFlow(
        tester,
        overrides: {
          (form: .signUp, field: 'password'): const [.minLength(12)],
        },
      );
      await _submitSignUp(tester);
      expect(stepShown(tester), 'signUp');
      expect(errorOf(tester, 'password'), 'TooShort(12)');
      expect(transport.calls, isEmpty);
    });

    testWidgets('nested: the inner one wins for the fields it names', (
      tester,
    ) async {
      final transport = RecordingTransport();
      await tester.pumpWidget(
        AuthRuleOverrides(
          rules: {
            (form: .signUp, field: 'password'): const [.minLength(9)],
            (form: .signIn, field: 'password'): const [.minLength(3)],
          },
          child: MaterialApp(
            home: Scaffold(
              body: AuthRuleOverrides(
                rules: {
                  (form: .signUp, field: 'password'): const [.minLength(12)],
                },
                child: AuthFlow<Session>(
                  config: testConfig(),
                  skin: TestSkin(),
                  transport: transport,
                ),
              ),
            ),
          ),
        ),
      );
      // The outer sign-in override still applies.
      await type(tester, 'email', email);
      await type(tester, 'password', 'ab');
      await tap(tester, 'action');
      expect(errorOf(tester, 'password'), 'TooShort(3)');

      await _submitSignUp(tester);
      expect(errorOf(tester, 'password'), 'TooShort(12)');
      expect(transport.calls, isEmpty);
    });

    testWidgets('changing at runtime updates the form', (tester) async {
      final transport = RecordingTransport();
      // Created once: a new config object is a new flow.
      final config = testConfig();
      var rules = const <FieldKey, List<Rule>>{};
      late StateSetter setRules;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            setRules = setState;
            return AuthRuleOverrides(
              rules: rules,
              child: MaterialApp(
                home: Scaffold(
                  body: AuthFlow<Session>(
                    config: config,
                    skin: TestSkin(),
                    transport: transport,
                  ),
                ),
              ),
            );
          },
        ),
      );
      transport.reply(AuthCall.signIn, status: 401);
      await type(tester, 'email', email);
      await type(tester, 'password', 'ab');
      await tap(tester, 'action');
      expect(errorOf(tester, 'password'), isNull);

      setRules(
        () => rules = {
          (form: .signIn, field: 'password'): const [.minLength(3)],
        },
      );
      await tester.pumpAndSettle();
      expect(errorOf(tester, 'password'), 'TooShort(3)');
    });

    testWidgets('keep the built-in rules', (tester) async {
      await pumpFlow(
        tester,
        overrides: {(form: .signIn, field: 'email'): const []},
      );
      await tap(tester, 'action');
      expect(errorOf(tester, 'email'), 'Required()');
    });

    testWidgets('without an override, the config rules apply', (tester) async {
      final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
      transport.reply(AuthCall.signUp);
      await _submitSignUp(tester);
      expect(stepShown(tester), 'otp:VerifySignUp');
    });
  });

  testWidgets('a custom layout through the builder API', (tester) async {
    final transport = RecordingTransport()
      ..reply(AuthCall.signIn, body: {'token': 't1'});
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AuthScope<Session>(
            config: testConfig(),
            transport: transport,
            child: SignInForm.builder(
              (context, view) => Column(
                children: [
                  for (final field in view.fields)
                    if (field case final TextFieldViewState text)
                      EditableText(
                        key: Key('custom:${text.name}'),
                        controller: text.controller,
                        focusNode: text.focusNode,
                        obscureText: text.obscureText,
                        style: const TextStyle(),
                        cursorColor: const Color(0xFF000000),
                        backgroundCursorColor: const Color(0xFF000000),
                      ),
                  GestureDetector(
                    key: const Key('custom:go'),
                    onTap: view.action.onPressed,
                    child: Text(view.busy ? '…' : 'Go'),
                  ),
                  Builder(
                    builder: (context) => Text(
                      AuthScope.stateOf(context).step is Authenticated
                          ? 'signed in'
                          : 'signed out',
                      key: const Key('custom:step'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byKey(const Key('custom:email')), email);
    await tester.enterText(find.byKey(const Key('custom:password')), 'pw');
    await tester.tap(find.byKey(const Key('custom:go')));
    await tester.pumpAndSettle();

    expect(transport.calls, [AuthCall.signIn]);
    expect(find.text('signed in'), findsOneWidget);
  });

  testWidgets('removing the flow disposes everything cleanly', (tester) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
    transport.reply(AuthCall.requestReset);
    await tap(tester, 'link:forgotPassword');
    await type(tester, 'email', email);
    await tap(tester, 'action'); // the code step runs a countdown timer
    expect(stepShown(tester), 'otp:ResetPassword');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
