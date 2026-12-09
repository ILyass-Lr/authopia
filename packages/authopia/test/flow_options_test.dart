import 'package:authopia/authopia.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

void main() {
  group('onFailure and onNotice', () {
    testWidgets('fire once per event', (tester) async {
      final failures = <AuthFailure>[];
      final notices = <AuthNotice>[];
      final (:transport, clock: _, sessions: _) = await pumpFlow(
        tester,
        onFailure: (_, failure) => failures.add(failure),
        onNotice: (_, notice) => notices.add(notice),
      );
      transport
        ..reply(AuthCall.signIn, status: 401)
        ..reply(AuthCall.signIn, status: 401);

      await type(tester, 'email', email);
      await type(tester, 'password', 'wrong');
      await tap(tester, 'action');
      expect(failures, hasLength(1));

      // Typing rebuilds the state around the failure: no second call.
      await type(tester, 'password', 'wrong2');
      await tester.pumpAndSettle();
      expect(failures, hasLength(1));

      // The same failure again is a new event.
      await tap(tester, 'action');
      expect(failures, hasLength(2));

      transport
        ..reply(AuthCall.requestReset)
        ..reply(AuthCall.verifyReset, body: {'token': 'r1'})
        ..reply(AuthCall.resetPassword);
      await tap(tester, 'link:forgotPassword');
      await type(tester, 'email', email);
      await tap(tester, 'action');
      await tester.enterText(find.byKey(const Key('otp')), '123456');
      await tester.pumpAndSettle();
      await type(tester, 'password', strongPassword);
      await type(tester, 'confirmPassword', strongPassword);
      await tap(tester, 'action');
      expect(notices, [AuthNotice.passwordChanged]);
    });
  });

  group('confirmBack', () {
    testWidgets('a refusal keeps the step; an approval goes back', (
      tester,
    ) async {
      var answer = false;
      final asked = <AuthStep<Object?>>[];
      await pumpFlow(
        tester,
        confirmBack: (_, step) async {
          asked.add(step);
          return answer;
        },
      );
      await tap(tester, 'link:createAccount');
      expect(stepShown(tester), 'signUp');

      await tap(tester, 'link:signIn');
      expect(stepShown(tester), 'signUp');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(stepShown(tester), 'signUp');
      expect(asked, hasLength(2));
      expect(asked.first, isA<SignUpStep>());

      answer = true;
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(stepShown(tester), 'signIn');
    });

    testWidgets('is not asked for forward links', (tester) async {
      var asked = 0;
      await pumpFlow(
        tester,
        confirmBack: (_, _) async {
          asked++;
          return true;
        },
      );
      await tap(tester, 'link:forgotPassword');
      expect(stepShown(tester), 'forgotPassword');
      expect(asked, 0);
    });
  });

  group('code overlay', () {
    testWidgets('keeps the form under the code step, '
        'with what the user typed', (tester) async {
      final (:transport, clock: _, sessions: _) = await pumpFlow(
        tester,
        codePresentation: CodePresentation.overlay,
      );
      transport.reply(AuthCall.requestReset);
      await tap(tester, 'link:forgotPassword');
      await type(tester, 'email', email);
      await tap(tester, 'action');

      expect(find.byKey(const Key('otp')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ExcludeFocus),
          matching: find.byKey(const Key('field:email')),
        ),
        findsOneWidget,
      );
      expect(find.byType(ModalBarrier), findsWidgets);

      // The form underneath has its own back link, behind the barrier.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('otp')), findsNothing);
      expect(stepShown(tester), 'forgotPassword');
      final field = tester.widget<TextField>(
        find.byKey(const Key('field:email')),
      );
      expect(field.controller!.text, email);
    });

    testWidgets('the form underneath does not show the code failure', (
      tester,
    ) async {
      final (:transport, clock: _, sessions: _) = await pumpFlow(
        tester,
        codePresentation: CodePresentation.overlay,
      );
      transport
        ..reply(AuthCall.requestReset)
        ..reply(AuthCall.verifyReset, status: 400);
      await tap(tester, 'link:forgotPassword');
      await type(tester, 'email', email);
      await tap(tester, 'action');
      await tester.enterText(find.byKey(const Key('otp')), '123456');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('failure')), findsOneWidget);
    });

    testWidgets('page is the default: the code step replaces the form', (
      tester,
    ) async {
      final (:transport, clock: _, sessions: _) = await pumpFlow(tester);
      transport.reply(AuthCall.requestReset);
      await tap(tester, 'link:forgotPassword');
      await type(tester, 'email', email);
      await tap(tester, 'action');
      expect(find.byKey(const Key('field:email')), findsNothing);
    });
  });

  testWidgets('the layout gets parts by name, and busy', (tester) async {
    final skin = _RecordingSkin();
    final (:transport, clock: _, sessions: _) = await pumpFlow(
      tester,
      skin: skin,
    );
    final screen = skin.screens.last;
    expect(screen.field('email'), same(screen.fields.first));
    expect(screen.field('nope'), isNull);
    expect(screen.link(AuthLink.forgotPassword), same(screen.links.last));
    expect(screen.busy, isFalse);

    final reply = transport.hold(AuthCall.signIn);
    await type(tester, 'email', email);
    await type(tester, 'password', 'secret');
    await tester.tap(find.byKey(const Key('action')));
    await tester.pump();
    expect(skin.screens.last.busy, isTrue);
    reply.complete(const TransportResponse(401, null));
    await tester.pumpAndSettle();
    expect(skin.screens.last.busy, isFalse);
  });

  testWidgets('initialValues fill fields when their form is first built', (
    tester,
  ) async {
    await pumpFlow(
      tester,
      config: testConfig(extraSignUpFields: [const TextFieldSpec('referral')]),
      initialValues: {
        (form: .signIn, field: 'email'): email,
        (form: .signUp, field: 'referral'): 'FRIEND10',
      },
    );
    String textOf(String name) => tester
        .widget<TextField>(find.byKey(Key('field:$name')))
        .controller!
        .text;

    expect(textOf('email'), email);
    // No error for a value the user did not type.
    expect(errorOf(tester, 'email'), isNull);
    await tap(tester, 'link:createAccount');
    expect(textOf('referral'), 'FRIEND10');
  });
}

class _RecordingSkin extends TestSkin {
  final screens = <AuthScreen>[];

  @override
  Widget layout(BuildContext context, AuthScreen screen) {
    screens.add(screen);
    return super.layout(context, screen);
  }
}
