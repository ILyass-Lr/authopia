import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

void main() {
  group('parse step', () {
    test('identifier fields parse to the canonical identifier', () {
      final field = FieldSpec.identifier(const .phone(defaultRegion: 'MA'));
      expect(field.parse(' 0612345678 '), const Parsed('+212612345678'));
      expect(field.parse('06'), const ParseFailed(InvalidPhone()));
    });

    test('text is trimmed unless a parser is given', () {
      expect(
        const TextFieldSpec('name').parse('  Ilyass '),
        const Parsed('Ilyass'),
      );
      final upper = TextFieldSpec(
        'code',
        parser: (raw) => Parsed(raw.toUpperCase()),
      );
      expect(upper.parse(' ab '), const Parsed(' AB '));
    });

    test('passwords are never trimmed', () {
      expect(const PasswordFieldSpec().parse(' pass '), const Parsed(' pass '));
      expect(
        const ConfirmPasswordFieldSpec().parse(' pass '),
        const Parsed(' pass '),
      );
    });

    test('dates are trimmed', () {
      expect(
        const DateFieldSpec('birthDate').parse(' 2000-01-01 '),
        const Parsed('2000-01-01'),
      );
    });

    test('choices reject values outside the options', () {
      const field = ChoiceFieldSpec('gender', options: ['female', 'male']);
      expect(field.parse('female'), const Parsed('female'));
      expect(field.parse(''), const Parsed(''));
      expect(field.parse('other'), const ParseFailed(InvalidChoice()));
    });
  });

  group('built-in rules', () {
    test('identifier and password are required', () {
      expect(
        FieldSpec.identifier(const .email()).validate('').error,
        const Required(),
      );
      expect(const PasswordFieldSpec().validate('').error, const Required());
    });

    test('a new password defaults to the strong policy', () {
      expect(const PasswordFieldSpec().rules, Rule.strongPassword);
      expect(
        const SignInConfig(identifier: .email()).fields.last.rules,
        isEmpty,
      );
      expect(const PasswordFieldSpec(rules: [MinLength(4)]).rules, const [
        MinLength(4),
      ]);
    });

    test('confirmation is required and must match', () {
      expect(const ConfirmPasswordFieldSpec().builtInRules, const [
        RequiredRule(),
        SameAs('password'),
      ]);
      expect(
        const ConfirmPasswordFieldSpec(matches: 'pin').builtInRules.last,
        const SameAs('pin'),
      );
    });

    test('date fields check their ISO shape', () {
      expect(
        const DateFieldSpec('d').validate('04/12/2026').error,
        const InvalidDate(),
      );
      expect(
        const DateFieldSpec('t', mode: .time).validate('25:00').error,
        const InvalidTime(),
      );
      expect(
        const DateFieldSpec('dt', mode: .dateTime).validate('2026-12-04').error,
        const InvalidDateTime(),
      );
    });

    test('checkboxes start false', () {
      const terms = CheckboxFieldSpec('terms', rules: [MustBeTrueRule()]);
      expect(terms.initialValue, 'false');
      expect(const TextFieldSpec('a').initialValue, '');
    });
  });

  group('withRules', () {
    test('replaces the app rules and keeps built-in rules', () {
      final field = const PasswordFieldSpec().withRules(const [MinLength(12)]);
      expect(field.rules, const [MinLength(12)]);
      expect(field.effectiveRules, const [RequiredRule(), MinLength(12)]);
      expect(field.validate('').error, const Required());
    });

    test('keeps every other property', () {
      final text = const TextFieldSpec(
        'firstName',
        purpose: .givenName,
      ).withRules(const [RequiredRule()]);
      expect(text, isA<TextFieldSpec>());
      text as TextFieldSpec;
      expect(text.name, 'firstName');
      expect(text.purpose, TextPurpose.givenName);

      final id = FieldSpec.identifier(
        const .email(),
        name: 'login',
      ).withRules(const []);
      expect(id.name, 'login');
      expect(
        (id as IdentifierFieldSpec).identifier,
        isA<EmailIdentifierSpec>(),
      );
    });
  });

  test('identifier fields are named after their kind unless named', () {
    expect(FieldSpec.identifier(const .email()).name, 'email');
    expect(FieldSpec.identifier(const .emailOrPhone()).name, 'identifier');
    expect(FieldSpec.identifier(const .email(), name: 'login').name, 'login');
  });

  test('dot shorthands build a form', () {
    final fields = <FieldSpec>[
      .identifier(const .email()),
      const .text('firstName', purpose: .givenName, rules: [.required()]),
      const .password(),
      const .confirmPassword(),
      const .checkbox('terms', rules: [.mustBeTrue()]),
      const .date('birthDate', rules: [.minAge(18)]),
      const .choice('gender', options: ['female', 'male']),
    ];
    expect(fields.map((f) => f.name), [
      'email',
      'firstName',
      'password',
      'confirmPassword',
      'terms',
      'birthDate',
      'gender',
    ]);
  });

  group('form validation', () {
    final form = <FieldSpec>[
      FieldSpec.identifier(const .phone(defaultRegion: 'MA')),
      const TextFieldSpec('firstName', rules: [RequiredRule()]),
      const PasswordFieldSpec(rules: [MinLength(4)]),
      const ConfirmPasswordFieldSpec(),
      const CheckboxFieldSpec('terms', rules: [MustBeTrueRule()]),
      const DateFieldSpec('start'),
      const DateFieldSpec('end', rules: [After('start')]),
    ];

    test('a valid form yields canonical values', () {
      final result = form.validate({
        'phone': '06 12 34 56 78',
        'firstName': '  Ilyass ',
        'password': 'pass ',
        'confirmPassword': 'pass ',
        'terms': 'true',
        'start': ' 2026-01-01',
        'end': '2026-01-02 ',
      });
      expect(result.errors, isEmpty);
      expect(result.isValid, isTrue);
      expect(result.values['phone'], '+212612345678');
      expect(result.values['firstName'], 'Ilyass');
      expect(result.values['password'], 'pass ');
      expect(result.values['start'], '2026-01-01');
    });

    test('cross-field rules see canonical values', () {
      // Without parsing first, ' 2026-01-02' would not be a date and
      // `after` would pass silently.
      final result = form.validate({
        'start': ' 2026-01-02',
        'end': '2026-01-02',
      });
      expect(result.errors['end'], const MustBeAfter('start'));
    });

    test('reports one error per field, and missing fields take defaults', () {
      final result = form.validate({
        'phone': 'abc',
        'password': 'pass',
        'confirmPassword': 'pas',
      });
      expect(result.isValid, isFalse);
      expect(result.errors, {
        'phone': const InvalidPhone(),
        'firstName': const Required(),
        'confirmPassword': const MustMatch('password'),
        'terms': const MustBeTrue(),
      });
      expect(result.values['terms'], 'false');
      expect(result.values['phone'], 'abc');
    });
  });

  test('a single field validates against the rest of the form', () {
    const confirm = ConfirmPasswordFieldSpec();
    const form = FormSnapshot({'password': 'secret'});
    expect(confirm.validate('secret', form), (value: 'secret', error: null));
    expect(confirm.validate('secreT', form).error, const MustMatch('password'));
  });
}
