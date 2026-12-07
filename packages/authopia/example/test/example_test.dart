import 'package:authopia_example/main.dart';
import 'package:authopia_example/src/demo_backend.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _type(WidgetTester tester, String label, String text) =>
    tester.enterText(find.widgetWithText(TextField, label), text);

Future<void> _press(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the demo account signs in and out', (tester) async {
    await tester.pumpWidget(ExampleApp(backend: DemoBackend(latency: .zero)));
    expect(find.text('Welcome back'), findsOneWidget);

    await _type(tester, 'Email', DemoBackend.demoEmail);
    await _type(tester, 'Password', DemoBackend.demoPassword);
    await _press(tester, 'Sign in');
    expect(find.text('Signed in as ${DemoBackend.demoEmail}'), findsOneWidget);

    await _press(tester, 'Sign out');
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('a wrong password shows the skin message', (tester) async {
    await tester.pumpWidget(ExampleApp(backend: DemoBackend(latency: .zero)));
    await _type(tester, 'Email', DemoBackend.demoEmail);
    await _type(tester, 'Password', 'nope');
    await _press(tester, 'Sign in');
    expect(find.text('Wrong email or password.'), findsOneWidget);
  });

  testWidgets('an email already registered shows the server text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ExampleApp(backend: DemoBackend(latency: .zero)));
    await _press(tester, 'Create an account');
    expect(find.text('Create your account'), findsOneWidget);

    await _type(tester, 'Email', DemoBackend.demoEmail);
    await _type(tester, 'First name', 'Amina');
    await _press(tester, 'Date of birth');
    await _press(tester, 'OK'); // the picker opens on 2000-01-01
    await _press(tester, 'Gender');
    await tester.tap(find.text('Female').last);
    await tester.pumpAndSettle();
    await _type(tester, 'Password', DemoBackend.demoPassword);
    await _type(tester, 'Confirm password', DemoBackend.demoPassword);
    await _press(tester, 'I accept the terms of use');
    await _press(tester, 'Create account');

    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('This email is already registered.'), findsOneWidget);
  });
}
