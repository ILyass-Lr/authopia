import 'package:authopia/authopia.dart';
import 'package:authopia_testing/authopia_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_skin.dart';

export 'package:authopia_testing/authopia_testing.dart'
    show RecordingTransport, TestClock;

export 'test_skin.dart';

/// Stands in for an app's session DTO.
final class Session(final String token) {
  factory fromJson(Json json) => Session(json['token']! as String);

  @override
  bool operator ==(Object other) => other is Session && other.token == token;

  @override
  int get hashCode => token.hashCode;
}

const email = 'amina@example.ma';
const strongPassword = 'Str0ng!pass';

/// Laravel-style field errors: 422 with `errors.<field>: [text]`.
AuthFailure? laravelErrors(AuthCall call, TransportResponse response) =>
    switch (response) {
      TransportResponse(
        statusCode: 422,
        body: {'errors': final Map<String, Object?> errors},
      ) =>
        ServerFieldErrors({
          for (final MapEntry(:key, :value) in errors.entries)
            if (value case [final String first, ...]) key: ServerMessage(first),
        }),
      _ => null,
    };

/// The email-password preset over test endpoints.
AuthConfig<Session> testConfig({
  List<FieldSpec> extraSignUpFields = const [],
  bool requireTerms = true,
}) => AuthConfig<Session>.emailPassword(
  endpoints: AuthEndpoints(
    baseUrl: Uri.parse('https://api.test'),
    signIn: .post(
      '/login',
      body: (r) => {'email': r.identifier.value, 'password': r.password},
      parse: Session.fromJson,
    ),
    signUp: .post(
      '/register',
      body: (r) => {for (final name in r.form.fields) name: r.form[name]},
    ),
    verifySignUp: .post(
      '/verify',
      body: (r) => {'email': r.target, 'code': r.code},
      parse: Session.fromJson,
    ),
    resendSignUpOtp: .post('/verify/resend', body: (r) => {'email': r.target}),
    requestReset: .post('/forgot', body: (r) => {'email': r.identifier.value}),
    verifyReset: .post(
      '/forgot/verify',
      body: (r) => {'email': r.identifier.value, 'code': r.code},
      parse: (json) => json['token']! as String,
    ),
    resetPassword: .post(
      '/reset',
      body: (r) => {'token': r.resetToken, 'password': r.password},
    ),
    failure: laravelErrors,
  ),
  extraSignUpFields: extraSignUpFields,
  requireTerms: requireTerms,
);

/// Pumps an [AuthFlow] over [config] in a Material app.
Future<
  ({RecordingTransport transport, TestClock clock, List<Session> sessions})
>
pumpFlow(
  WidgetTester tester, {
  AuthConfig<Session>? config,
  Map<FieldKey, List<Rule>> overrides = const {},
  TestSkin? skin,
  FailureCallback? onFailure,
  NoticeCallback? onNotice,
  ConfirmBack? confirmBack,
  CodePresentation codePresentation = CodePresentation.page,
  Map<FieldKey, String> initialValues = const {},
}) async {
  final transport = RecordingTransport();
  final clock = TestClock();
  final sessions = <Session>[];
  await tester.pumpWidget(
    AuthRuleOverrides(
      rules: overrides,
      child: MaterialApp(
        home: Scaffold(
          body: AuthFlow<Session>(
            config: config ?? testConfig(),
            skin: skin ?? TestSkin(),
            transport: transport,
            clock: clock.call,
            onAuthenticated: sessions.add,
            onFailure: onFailure,
            onNotice: onNotice,
            confirmBack: confirmBack,
            codePresentation: codePresentation,
            initialValues: initialValues,
          ),
        ),
      ),
    ),
  );
  return (transport: transport, clock: clock, sessions: sessions);
}

/// The title the test skin shows for the current step.
String stepShown(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('step'))).data!;

/// Types [text] into field [name].
Future<void> type(WidgetTester tester, String name, String text) =>
    tester.enterText(find.byKey(Key('field:$name')), text);

/// Taps [key] and settles.
Future<void> tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

/// The error text under field [name], or `null`.
String? errorOf(WidgetTester tester, String name) {
  final field = tester.widget<TextField>(find.byKey(Key('field:$name')));
  return field.decoration?.errorText;
}
