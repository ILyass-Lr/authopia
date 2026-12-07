import '../validation/field_error.dart';
import '../validation/form_snapshot.dart';
import '../validation/rule.dart';
import '../validation/rule_list.dart';
import 'identifier.dart';
import 'parse_result.dart';

/// What a text field holds, so the view can pick a keyboard and autofill
/// hints. Core stays free of Flutter types; the Flutter layer maps these.
enum TextPurpose {
  /// Free text.
  plain,

  /// A first name.
  givenName,

  /// A last name.
  familyName,

  /// A full name.
  fullName,

  /// An email address that is not the identifier.
  email,

  /// A phone number that is not the identifier.
  phone,

  /// A street address.
  streetAddress,

  /// A city.
  city,

  /// A postal code.
  postalCode,

  /// A number.
  number,
}

/// What a date field holds, as fixed-width ISO 8601.
enum DateFieldMode {
  /// `YYYY-MM-DD`.
  date,

  /// `HH:MM`, 24-hour.
  time,

  /// `YYYY-MM-DDTHH:MM`.
  dateTime,
}

/// One field of a form: its name, how its input is parsed, and its rules.
///
/// A value goes through `raw → parse → canonical value → rules`. The parse
/// step and the [builtInRules] come from the field's kind and cannot be
/// removed; [rules] are the app's own and can be replaced with [withRules]
/// (which is what per-form rule overrides do).
///
/// Build fields with dot shorthands:
///
/// ```dart
/// fields: [
///   .identifier(.email()),
///   .text('firstName', purpose: .givenName, rules: [.required()]),
///   .password(),
///   .confirmPassword(),
///   .checkbox('terms', rules: [.mustBeTrue()]),
/// ],
/// ```
sealed class FieldSpec {
  /// Base constructor for the field kinds.
  const FieldSpec();

  /// The identifier field. See [IdentifierFieldSpec].
  factory FieldSpec.identifier(
    IdentifierSpec identifier, {
    String? name,
    List<Rule> rules,
  }) = IdentifierFieldSpec;

  /// A text field. See [TextFieldSpec].
  const factory FieldSpec.text(
    String name, {
    TextPurpose purpose,
    List<Rule> rules,
    FieldParser? parser,
  }) = TextFieldSpec;

  /// A password field. See [PasswordFieldSpec].
  const factory FieldSpec.password({
    String name,
    List<Rule> rules,
    bool isNew,
  }) = PasswordFieldSpec;

  /// A field repeating another one. See [ConfirmPasswordFieldSpec].
  const factory FieldSpec.confirmPassword({
    String name,
    String matches,
    List<Rule> rules,
  }) = ConfirmPasswordFieldSpec;

  /// A checkbox. See [CheckboxFieldSpec].
  const factory FieldSpec.checkbox(String name, {List<Rule> rules}) =
      CheckboxFieldSpec;

  /// A date, time or date-time. See [DateFieldSpec].
  const factory FieldSpec.date(
    String name, {
    DateFieldMode mode,
    List<Rule> rules,
  }) = DateFieldSpec;

  /// One value out of fixed options. See [ChoiceFieldSpec].
  const factory FieldSpec.choice(
    String name, {
    required List<String> options,
    List<Rule> rules,
  }) = ChoiceFieldSpec;

  /// The key of this field's value in the form.
  String get name;

  /// The app's rules for this field, run after [builtInRules].
  List<Rule> get rules;

  /// The rules that come with the field's kind (presence for identifiers
  /// and passwords, the ISO shape for dates, matching for confirmations).
  List<Rule> get builtInRules => switch (this) {
    IdentifierFieldSpec() || PasswordFieldSpec() => const [RequiredRule()],
    ConfirmPasswordFieldSpec(:final matches) => [
      const RequiredRule(),
      SameAs(matches),
    ],
    DateFieldSpec(:final mode) => [
      switch (mode) {
        DateFieldMode.date => const DateRule(),
        DateFieldMode.time => const TimeRule(),
        DateFieldMode.dateTime => const DateTimeRule(),
      },
    ],
    TextFieldSpec() || CheckboxFieldSpec() || ChoiceFieldSpec() => const [],
  };

  /// [builtInRules] followed by [rules]: everything a value is checked
  /// against.
  List<Rule> get effectiveRules => [...builtInRules, ...rules];

  /// The value of this field before the user touches it: `'false'` for a
  /// checkbox, empty otherwise.
  String get initialValue => switch (this) {
    CheckboxFieldSpec() => 'false',
    _ => '',
  };

  /// Turns [raw] input into this field's canonical value.
  ParseResult parse(String raw) => switch (this) {
    IdentifierFieldSpec(:final identifier) => identifier.parse(raw),
    TextFieldSpec(:final parser?) => parser(raw),
    TextFieldSpec() || DateFieldSpec() => Parsed(raw.trim()),
    // Passwords are taken as typed: trimming them is a classic bug.
    PasswordFieldSpec() ||
    ConfirmPasswordFieldSpec() ||
    CheckboxFieldSpec() => Parsed(raw),
    ChoiceFieldSpec(:final options) =>
      raw.isEmpty || options.contains(raw)
          ? Parsed(raw)
          : const ParseFailed(InvalidChoice()),
  };

  /// Parses [raw], then checks the canonical value against
  /// [effectiveRules].
  ///
  /// [form] must hold the other fields' canonical values, so cross-field
  /// rules compare like with like. When parsing fails, `value` is [raw].
  ({String value, FieldError? error}) validate(
    String raw, [
    FormSnapshot form = FormSnapshot.empty,
  ]) => switch (parse(raw)) {
    ParseFailed(:final error) => (value: raw, error: error),
    Parsed(:final value) => (
      value: value,
      error: effectiveRules.firstError(value, form),
    ),
  };

  /// A copy of this field with [rules] in place of its own. Built-in rules
  /// are kept.
  FieldSpec withRules(List<Rule> rules) => switch (this) {
    IdentifierFieldSpec(:final identifier, :final name) => IdentifierFieldSpec(
      identifier,
      name: name,
      rules: rules,
    ),
    TextFieldSpec(:final name, :final purpose, :final parser) => TextFieldSpec(
      name,
      purpose: purpose,
      rules: rules,
      parser: parser,
    ),
    PasswordFieldSpec(:final name, :final isNew) => PasswordFieldSpec(
      name: name,
      rules: rules,
      isNew: isNew,
    ),
    ConfirmPasswordFieldSpec(:final name, :final matches) =>
      ConfirmPasswordFieldSpec(name: name, matches: matches, rules: rules),
    CheckboxFieldSpec(:final name) => CheckboxFieldSpec(name, rules: rules),
    DateFieldSpec(:final name, :final mode) => DateFieldSpec(
      name,
      mode: mode,
      rules: rules,
    ),
    ChoiceFieldSpec(:final name, :final options) => ChoiceFieldSpec(
      name,
      options: options,
      rules: rules,
    ),
  };

  @override
  String toString() => '$runtimeType($name)';
}

/// The field users identify themselves with.
///
/// Parsing validates the identifier (see [IdentifierSpec.parse]) and stores
/// its canonical form; the field is always required. [name] defaults to
/// [IdentifierSpec.defaultFieldName].
final class IdentifierFieldSpec(
  /// The identifier kind.
  final IdentifierSpec identifier, {
  String? name,

  /// Extra rules, such as restricting the email domain.
  @override final List<Rule> rules = const [],
}) extends FieldSpec {
  /// Creates an identifier field.
  this;

  @override
  final String name = name ?? identifier.defaultFieldName;
}

/// A free text field. Input is trimmed unless [parser] says otherwise.
final class const TextFieldSpec(
  @override final String name, {

  /// What the text is, for keyboard and autofill.
  final TextPurpose purpose = TextPurpose.plain,

  @override final List<Rule> rules = const [],

  /// A custom parse step, replacing the trim.
  final FieldParser? parser,
}) extends FieldSpec {
  /// Creates a text field.
  this;
}

/// A password. Input is never trimmed and the field is always required.
///
/// [rules] default to [Rule.strongPassword]. The sign-in form builds its
/// password field with its own rules (usually none), so the policy only
/// applies where users choose a password.
final class const PasswordFieldSpec({
  @override final String name = 'password',

  /// The password policy.
  @override final List<Rule> rules = Rule.strongPassword,

  /// Whether the user is choosing this password (sign-up, reset) rather than
  /// entering an existing one (sign-in). Drives autofill.
  final bool isNew = true,
}) extends FieldSpec {
  /// Creates a password field.
  this;
}

/// A field that must repeat the value of [matches] (confirm password).
final class const ConfirmPasswordFieldSpec({
  @override final String name = 'confirmPassword',

  /// The name of the field to repeat.
  final String matches = 'password',

  @override final List<Rule> rules = const [],
}) extends FieldSpec {
  /// Creates a confirmation field.
  this;
}

/// A checkbox. Its value is `'true'` or `'false'`; it starts `'false'`.
final class const CheckboxFieldSpec(
  @override final String name, {
  @override final List<Rule> rules = const [],
}) extends FieldSpec {
  /// Creates a checkbox field.
  this;
}

/// A date, time or date-time, stored as fixed-width ISO 8601 (see
/// [DateFieldMode]).
///
/// The shape is checked by a built-in rule. Turning localized typed text
/// into ISO is the view's job, before this field sees the value.
final class const DateFieldSpec(
  @override final String name, {

  /// Which ISO shape the value has.
  final DateFieldMode mode = DateFieldMode.date,

  @override final List<Rule> rules = const [],
}) extends FieldSpec {
  /// Creates a date field.
  this;
}

/// One value out of [options]; anything else fails with [InvalidChoice].
///
/// [options] are value codes (`female`, `casablanca`); their labels are the
/// app's, so they can be localized.
final class const ChoiceFieldSpec(
  @override final String name, {

  /// The accepted values.
  required final List<String> options,

  @override final List<Rule> rules = const [],
}) extends FieldSpec {
  /// Creates a choice field.
  this;
}
