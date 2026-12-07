import 'package:authopia/authopia.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    testWidgets('from the root ProviderScope', (tester) async {
      final (:transport, clock: _, sessions: _) = await pumpFlow(
        tester,
        overrides: [
          fieldRulesProvider((form: .signUp, field: 'password'))
              .overrideWithValue(const [.minLength(12)]),
        ],
      );
      await _submitSignUp(tester);
      expect(stepShown(tester), 'signUp');
      expect(errorOf(tester, 'password'), 'TooShort(12)');
      expect(transport.calls, isEmpty);
    });

    testWidgets('from a nested ProviderScope around the flow', (tester) async {
      final transport = RecordingTransport();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: ProviderScope(
                overrides: [
                  fieldRulesProvider((form: .signUp, field: 'password'))
                      .overrideWithValue(const [.minLength(12)]),
                ],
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
      await _submitSignUp(tester);
      expect(errorOf(tester, 'password'), 'TooShort(12)');
      expect(transport.calls, isEmpty);
    });

    testWidgets('keep the built-in rules', (tester) async {
      await pumpFlow(
        tester,
        overrides: [
          fieldRulesProvider((form: .signIn, field: 'email'))
              .overrideWithValue(const []),
        ],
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
                  Consumer(
                    builder: (context, ref, _) => Text(
                      '${ref.watch(authStateProvider).step.runtimeType}',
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
    expect(find.text('Authenticated<Object?>'), findsOneWidget);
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
