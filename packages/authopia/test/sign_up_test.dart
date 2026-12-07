import 'package:authopia/authopia.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

AuthConfig<Session> _config() => testConfig(
  extraSignUpFields: const [
    .text('firstName', purpose: .givenName, rules: [.required()]),
    .date('birthDate', rules: [.required(), .minAge(18)]),
    .choice('city', options: ['casablanca', 'rabat'], rules: [.required()]),
  ],
);

Future<void> _fillSignUp(WidgetTester tester) async {
  await tap(tester, 'link:createAccount');
  expect(stepShown(tester), 'signUp');
  await type(tester, 'email', email);
  await type(tester, 'firstName', 'Amina');
  await tap(tester, 'field:birthDate');
  await tap(tester, 'choice:city:rabat');
  await type(tester, 'password', strongPassword);
  await type(tester, 'confirmPassword', strongPassword);
  await tap(tester, 'field:terms');
}

void main() {
  testWidgets('every field kind, then the code, then a session', (
    tester,
  ) async {
    final (:transport, clock: _, :sessions) = await pumpFlow(
      tester,
      config: _config(),
    );
    transport
      ..reply(AuthCall.signUp)
      ..reply(AuthCall.verifySignUp, body: {'token': 't1'});

    await _fillSignUp(tester);
    expect(find.text('1990-05-17'), findsOneWidget);
    expect(find.text('[rabat]'), findsOneWidget);
    await tap(tester, 'action');

    expect(stepShown(tester), 'otp:VerifySignUp');
    expect(find.text('sent to $email'), findsOneWidget);
    expect(transport.bodyOf(AuthCall.signUp), {
      'email': email,
      'firstName': 'Amina',
      'birthDate': '1990-05-17',
      'city': 'rabat',
      'password': strongPassword,
      'confirmPassword': strongPassword,
      'terms': 'true',
    });

    // A complete code submits itself.
    await tester.enterText(find.byKey(const Key('otp')), '123456');
    await tester.pumpAndSettle();
    expect(transport.calls, [AuthCall.signUp, AuthCall.verifySignUp]);
    expect(sessions, [Session('t1')]);
  });

  testWidgets('non-text fields show their errors on submit', (tester) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(
      tester,
      config: _config(),
    );
    await tap(tester, 'link:createAccount');
    await tap(tester, 'action');
    expect(find.text('Required()'), findsWidgets);
    expect(find.text('MustBeTrue()'), findsOneWidget);
    expect(transport.calls, isEmpty);
  });

  testWidgets('back from the code finds the form as it was left', (
    tester,
  ) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(
      tester,
      config: _config(),
    );
    transport.reply(AuthCall.signUp);
    await _fillSignUp(tester);
    await tap(tester, 'action');
    expect(stepShown(tester), 'otp:VerifySignUp');

    await tap(tester, 'link:back');
    expect(stepShown(tester), 'signUp');
    expect(find.text('Amina'), findsOneWidget);
    expect(find.text('[rabat]'), findsOneWidget);
  });

  testWidgets('resend counts down, then sends a new code', (tester) async {
    final (:transport, :clock, sessions: _) = await pumpFlow(
      tester,
      config: _config(),
    );
    transport
      ..reply(AuthCall.signUp)
      ..reply(AuthCall.resendSignUpOtp);
    await _fillSignUp(tester);
    await tap(tester, 'action');

    expect(find.text('resend in 60s'), findsOneWidget);
    clock.advance(const Duration(seconds: 25));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('resend in 35s'), findsOneWidget);
    final early = tester.widget<TextButton>(find.byKey(const Key('resend')));
    expect(early.onPressed, isNull);

    clock.advance(const Duration(seconds: 35));
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, 'resend');
    expect(transport.calls.last, AuthCall.resendSignUpOtp);
    expect(find.text('codeSent'), findsOneWidget);
    expect(find.text('resend in 60s'), findsOneWidget);
  });

  testWidgets('a wrong code shows the failure and keeps the step', (
    tester,
  ) async {
    final (:transport, clock: _, sessions: _) = await pumpFlow(
      tester,
      config: _config(),
    );
    transport
      ..reply(AuthCall.signUp)
      ..reply(AuthCall.verifySignUp, status: 400);
    await _fillSignUp(tester);
    await tap(tester, 'action');
    await tester.enterText(find.byKey(const Key('otp')), '000000');
    await tester.pumpAndSettle();
    expect(stepShown(tester), 'otp:VerifySignUp');
    expect(find.text('WrongCode()'), findsOneWidget);
  });
}
