import 'package:collection/collection.dart';

import '../phone/phone_parser.dart';
import '../validation/rule.dart';
import 'auth_endpoints.dart';
import 'axes.dart';
import 'field_spec.dart';
import 'identifier.dart';

/// The forms of the auth flows that have configurable fields. Per-form rule
/// overrides are keyed by it. (The OTP screen has a code input, not
/// fields.)
enum AuthFormId {
  /// Identifier and password.
  signIn,

  /// The sign-up fields.
  signUp,

  /// The identifier to send a reset code to.
  forgotPassword,

  /// The new password and its confirmation, after a reset code.
  newPassword,
}

/// How users sign in.
final class const SignInConfig({
  /// What users identify themselves with.
  required final IdentifierSpec identifier,

  /// Whether the server may ask for a code after the password.
  final SecondFactor secondFactor = SecondFactor.none,

  /// Rules for the sign-in password besides `required`. Usually none:
  /// enforcing the sign-up policy here locks out users whose password
  /// predates it.
  final List<Rule> passwordRules = const [],

  /// Fields after the password, such as a remember-me checkbox. Their
  /// values reach the sign-in endpoint in `SignInRequest.form`.
  final List<FieldSpec> extraFields = const [],
}) {
  /// Creates the sign-in config.
  this;

  /// The sign-in form: the identifier, the password, then [extraFields].
  List<FieldSpec> get fields => [
    IdentifierFieldSpec(identifier),
    PasswordFieldSpec(isNew: false, rules: passwordRules),
    ...extraFields,
  ];
}

/// One screen of the sign-up form.
final class const SignUpStepSpec({
  /// The fields of this step, in display order.
  required final List<FieldSpec> fields,
}) {
  /// Creates a sign-up step.
  this;
}

/// How users create an account.
///
/// Sign-up is a list of steps so multi-step forms can come later without
/// changing this API; for now exactly one step is allowed.
final class const SignUpConfig({
  /// The steps of the form. Exactly one for now.
  required final List<SignUpStepSpec> steps,

  /// How the new account is verified.
  final SignUpVerification verification = SignUpVerification.none,
}) {
  /// Creates the sign-up config.
  this;

  /// Every field of every step, in order.
  List<FieldSpec> get fields => [for (final step in steps) ...step.fields];
}

/// Thrown when an [AuthConfig] is inconsistent; lists every problem found.
final class AuthConfigException(
  /// One sentence per problem.
  final List<String> problems,
) implements Exception {
  /// Creates the exception.
  this;

  @override
  String toString() =>
      'AuthConfigException: the auth config is invalid:\n'
      '${problems.map((p) => '  - $p').join('\n')}';
}

/// Everything an app declares about its auth: the axes, the forms and the
/// backend.
///
/// The axes are independent: [SignInConfig.identifier],
/// [SignUpConfig.verification], [SignInConfig.secondFactor] and
/// [forgotPassword]. The presets ([AuthConfig.emailPassword],
/// [AuthConfig.phonePassword], [AuthConfig.emailOrPhonePassword]) are
/// shortcuts, not the only shapes.
///
/// The constructor checks the whole config and throws an
/// [AuthConfigException] listing every inconsistency: a missing endpoint, a
/// rule that names a field that does not exist, a code channel nothing can
/// receive, and so on. A config that builds is one the flows can run.
///
/// [S] is the app's session type. Name it when the endpoints are written
/// inline with dot shorthands, as in
/// `AuthConfig<SessionDto>.emailPassword(endpoints: AuthEndpoints(...))`:
/// Dart cannot infer it through the shorthands and falls back to `dynamic`.
final class AuthConfig<S>({
  /// How users sign in.
  required final SignInConfig signIn,

  /// How users create an account; `null` if the app has no sign-up.
  final SignUpConfig? signUp,

  /// How users reset a forgotten password.
  final ForgotPassword forgotPassword = ForgotPassword.none,

  /// The backend.
  required final AuthEndpoints<S> endpoints,
}) {
  /// Creates a config and checks it.
  ///
  /// Throws an [AuthConfigException] if it is inconsistent.
  this {
    final problems = _problems();
    if (problems.isNotEmpty) throw AuthConfigException(problems);
  }

  /// Email and password, with the code sent by email both after sign-up and
  /// for a password reset.
  ///
  /// Sign-up fields, in order:
  ///
  /// 1. [leadingSignUpFields] (names, usually)
  /// 2. the email
  /// 3. [extraSignUpFields]
  /// 4. the password and its confirmation
  /// 5. [trailingSignUpFields] (a referral code, a newsletter opt-in)
  /// 6. with [requireTerms], a `terms` checkbox.
  ///
  /// For any other order, replace sign-up with `copyWith(signUp: ...)`.
  factory emailPassword({
    required AuthEndpoints<S> endpoints,
    List<FieldSpec> leadingSignUpFields = const [],
    List<FieldSpec> extraSignUpFields = const [],
    List<FieldSpec> trailingSignUpFields = const [],
    List<Rule> passwordRules = Rule.strongPassword,
    SignUpVerification verification = const SignUpVerification.otp(
      channel: OtpChannel.email,
    ),
    ForgotPassword forgotPassword = const ForgotPassword.otp(
      channel: OtpChannel.email,
    ),
    bool requireTerms = true,
  }) => AuthConfig(
    signIn: const SignInConfig(identifier: IdentifierSpec.email()),
    signUp: _signUp(
      const IdentifierSpec.email(),
      (
        leading: leadingSignUpFields,
        extra: extraSignUpFields,
        trailing: trailingSignUpFields,
      ),
      passwordRules,
      requireTerms,
      verification,
    ),
    forgotPassword: forgotPassword,
    endpoints: endpoints,
  );

  /// Phone number and password, with the code sent by SMS both after
  /// sign-up and for a password reset.
  ///
  /// National numbers are read as belonging to [defaultRegion]. Sign-up has
  /// the same shape as [AuthConfig.emailPassword].
  factory phonePassword({
    required AuthEndpoints<S> endpoints,
    String? defaultRegion,
    PhoneParser phoneParser = const DefaultPhoneParser(),
    List<FieldSpec> leadingSignUpFields = const [],
    List<FieldSpec> extraSignUpFields = const [],
    List<FieldSpec> trailingSignUpFields = const [],
    List<Rule> passwordRules = Rule.strongPassword,
    SignUpVerification verification = const SignUpVerification.otp(
      channel: OtpChannel.sms,
    ),
    ForgotPassword forgotPassword = const ForgotPassword.otp(
      channel: OtpChannel.sms,
    ),
    bool requireTerms = true,
  }) {
    final identifier = IdentifierSpec.phone(
      defaultRegion: defaultRegion,
      parser: phoneParser,
    );
    return AuthConfig(
      signIn: SignInConfig(identifier: identifier),
      signUp: _signUp(
        identifier,
        (
          leading: leadingSignUpFields,
          extra: extraSignUpFields,
          trailing: trailingSignUpFields,
        ),
        passwordRules,
        requireTerms,
        verification,
      ),
      forgotPassword: forgotPassword,
      endpoints: endpoints,
    );
  }

  /// One field that accepts an email or a phone number, plus a password.
  /// Codes go to whatever the user identified with.
  ///
  /// Sign-up has the same shape as [AuthConfig.emailPassword].
  factory emailOrPhonePassword({
    required AuthEndpoints<S> endpoints,
    String? defaultRegion,
    PhoneParser phoneParser = const DefaultPhoneParser(),
    List<FieldSpec> leadingSignUpFields = const [],
    List<FieldSpec> extraSignUpFields = const [],
    List<FieldSpec> trailingSignUpFields = const [],
    List<Rule> passwordRules = Rule.strongPassword,
    SignUpVerification verification = const SignUpVerification.otp(),
    ForgotPassword forgotPassword = const ForgotPassword.otp(),
    bool requireTerms = true,
  }) {
    final identifier = IdentifierSpec.emailOrPhone(
      defaultRegion: defaultRegion,
      parser: phoneParser,
    );
    return AuthConfig(
      signIn: SignInConfig(identifier: identifier),
      signUp: _signUp(
        identifier,
        (
          leading: leadingSignUpFields,
          extra: extraSignUpFields,
          trailing: trailingSignUpFields,
        ),
        passwordRules,
        requireTerms,
        verification,
      ),
      forgotPassword: forgotPassword,
      endpoints: endpoints,
    );
  }

  /// The fields of [form].
  ///
  /// The new-password form uses the rules of the sign-up password field, so
  /// a reset cannot set a password sign-up would refuse.
  List<FieldSpec> fieldsFor(AuthFormId form) => switch (form) {
    AuthFormId.signIn => signIn.fields,
    AuthFormId.signUp => signUp?.fields ?? const [],
    AuthFormId.forgotPassword => [IdentifierFieldSpec(signIn.identifier)],
    AuthFormId.newPassword => [
      PasswordFieldSpec(rules: _newPasswordRules),
      const ConfirmPasswordFieldSpec(),
    ],
  };

  /// A copy with the given parts replaced. The copy is checked again.
  ///
  /// To remove sign-up, build a new [AuthConfig] instead.
  AuthConfig<S> copyWith({
    SignInConfig? signIn,
    SignUpConfig? signUp,
    ForgotPassword? forgotPassword,
    AuthEndpoints<S>? endpoints,
  }) => AuthConfig(
    signIn: signIn ?? this.signIn,
    signUp: signUp ?? this.signUp,
    forgotPassword: forgotPassword ?? this.forgotPassword,
    endpoints: endpoints ?? this.endpoints,
  );

  List<Rule> get _newPasswordRules =>
      signUp?.fields
          .whereType<PasswordFieldSpec>()
          .firstWhereOrNull((field) => field.isNew)
          ?.rules ??
      Rule.strongPassword;

  static SignUpConfig _signUp(
    IdentifierSpec identifier,
    ({List<FieldSpec> leading, List<FieldSpec> extra, List<FieldSpec> trailing})
    fields,
    List<Rule> passwordRules,
    bool requireTerms,
    SignUpVerification verification,
  ) => SignUpConfig(
    steps: [
      SignUpStepSpec(
        fields: [
          ...fields.leading,
          IdentifierFieldSpec(identifier),
          ...fields.extra,
          PasswordFieldSpec(rules: passwordRules),
          const ConfirmPasswordFieldSpec(),
          ...fields.trailing,
          if (requireTerms)
            const CheckboxFieldSpec('terms', rules: [MustBeTrueRule()]),
        ],
      ),
    ],
    verification: verification,
  );

  List<String> _problems() => [
    ..._signUpShapeProblems(),
    for (final form in AuthFormId.values) ..._fieldProblems(form),
    ..._channelProblems(),
    ..._endpointProblems(),
    ..._otpProblems(),
  ];

  Iterable<String> _signUpShapeProblems() sync* {
    final signUp = this.signUp;
    if (signUp == null) return;
    if (signUp.steps.length != 1) {
      yield 'Sign-up must have exactly one step for now; '
          'found ${signUp.steps.length}.';
    }
    final identifiers = signUp.fields.whereType<IdentifierFieldSpec>().length;
    if (identifiers != 1) {
      yield 'Sign-up needs exactly one identifier field; found $identifiers.';
    }
    final passwords = signUp.fields
        .whereType<PasswordFieldSpec>()
        .where((field) => field.isNew)
        .length;
    if (passwords != 1) {
      yield 'Sign-up needs exactly one new-password field; found $passwords.';
    }
    final signUpKind = signUp.fields
        .whereType<IdentifierFieldSpec>()
        .firstOrNull
        ?.identifier;
    if (signUpKind != null && !_signInAccepts(signUpKind)) {
      yield 'Sign-up collects ${_describe(signUpKind)} as identifier, but '
          'sign-in takes ${_describe(signIn.identifier)}: new users could not '
          'sign in. Use the same kind, or .emailOrPhone() for sign-in.';
    }
  }

  /// Whether every identifier sign-up can produce is one sign-in accepts.
  bool _signInAccepts(IdentifierSpec signUpKind) =>
      switch ((signIn.identifier, signUpKind)) {
        (EmailOrPhoneIdentifierSpec(), _) => true,
        (EmailIdentifierSpec(), EmailIdentifierSpec()) => true,
        (PhoneIdentifierSpec(), PhoneIdentifierSpec()) => true,
        _ => false,
      };

  static String _describe(IdentifierSpec kind) => switch (kind) {
    EmailIdentifierSpec() => 'an email',
    PhoneIdentifierSpec() => 'a phone number',
    EmailOrPhoneIdentifierSpec() => 'an email or a phone number',
  };

  Iterable<String> _fieldProblems(AuthFormId form) sync* {
    final fields = fieldsFor(form);
    final names = <String>{};
    for (final field in fields) {
      if (!names.add(field.name)) {
        yield '${form.name}: more than one field is named "${field.name}".';
      }
    }
    for (final field in fields) {
      for (final rule in field.effectiveRules) {
        final other = switch (rule) {
          SameAs(field: final other) ||
          Before(field: final other) ||
          After(field: final other) => other,
          _ => null,
        };
        if (other != null && !names.contains(other)) {
          yield '${form.name}.${field.name}: "${rule.id}" refers to '
              '"$other", which is not a field of this form.';
        }
      }
    }
  }

  Iterable<String> _channelProblems() sync* {
    if (signUp case SignUpConfig(
      :final fields,
      verification: OtpSignUpVerification(:final channel),
    )) {
      final identifier = fields
          .whereType<IdentifierFieldSpec>()
          .firstOrNull
          ?.identifier;
      bool hasText(TextPurpose purpose) =>
          fields.any((f) => f is TextFieldSpec && f.purpose == purpose);
      final reachable = switch (channel) {
        OtpChannel.email =>
          identifier is EmailIdentifierSpec || hasText(TextPurpose.email),
        OtpChannel.sms =>
          identifier is PhoneIdentifierSpec || hasText(TextPurpose.phone),
        OtpChannel.sameAsIdentifier => true,
      };
      if (!reachable) {
        yield 'Sign-up verification sends the code by ${channel.name}, but '
            'sign-up collects no ${channel == OtpChannel.email ? 'email address' : 'phone number'}: '
            'add a matching identifier or a text field with that purpose, '
            'or use OtpChannel.sameAsIdentifier.';
      }
    }
    if (forgotPassword case OtpForgotPassword(:final channel)) {
      final reachable = switch (channel) {
        OtpChannel.email => signIn.identifier is EmailIdentifierSpec,
        OtpChannel.sms => signIn.identifier is PhoneIdentifierSpec,
        OtpChannel.sameAsIdentifier => true,
      };
      if (!reachable) {
        yield 'Password reset sends the code by ${channel.name}, but users '
            'sign in with "${signIn.identifier.defaultFieldName}", so the '
            'address may be unknown; use OtpChannel.sameAsIdentifier.';
      }
    }
  }

  Iterable<String> _endpointProblems() sync* {
    String missing(String name, String reason) =>
        'endpoints.$name is required $reason.';

    if (endpoints.signIn.parse == null) {
      yield 'endpoints.signIn needs a parse function: sign-in must return a '
          'session.';
    }
    if (signUp case final signUp?) {
      if (endpoints.signUp == null) {
        yield missing('signUp', 'because the config has sign-up');
      }
      if (signUp.verification is OtpSignUpVerification &&
          endpoints.verifySignUp == null) {
        yield missing('verifySignUp', 'by SignUpVerification.otp');
      }
    }
    if (signIn.secondFactor is OtpSecondFactor) {
      if (endpoints.signInChallenge == null) {
        yield missing('signInChallenge', 'by SecondFactor.otp');
      }
      if (endpoints.verifySignInChallenge case final verify?
          when verify.parse == null) {
        yield 'endpoints.verifySignInChallenge needs a parse function: the '
            'second factor must end with a session.';
      } else if (endpoints.verifySignInChallenge == null) {
        yield missing('verifySignInChallenge', 'by SecondFactor.otp');
      }
    }
    if (forgotPassword is OtpForgotPassword) {
      if (endpoints.requestReset == null) {
        yield missing('requestReset', 'by ForgotPassword.otp');
      }
      if (endpoints.resetPassword == null) {
        yield missing('resetPassword', 'by ForgotPassword.otp');
      }
    }
    for (final MapEntry(key: call, value: endpoint) in endpoints.all.entries) {
      if (!endpoint.path.startsWith('/')) {
        yield 'endpoints.${call.name}: path "${endpoint.path}" must start '
            'with "/".';
      }
    }
  }

  Iterable<String> _otpProblems() sync* {
    final settings = <String, OtpSettings>{
      if (signUp?.verification case final OtpSignUpVerification otp)
        'Sign-up verification': otp,
      if (signIn.secondFactor case final OtpSecondFactor otp)
        'The second factor': otp,
      if (forgotPassword case final OtpForgotPassword otp)
        'Password reset': otp,
    };
    for (final MapEntry(key: name, value: otp) in settings.entries) {
      if (otp.length < 4 || otp.length > 8) {
        yield '$name: codes must have 4 to 8 digits; got ${otp.length}.';
      }
      if (otp.resendAfter.isNegative) {
        yield '$name: resendAfter must not be negative.';
      }
    }
  }
}
