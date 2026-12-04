import 'package:collection/collection.dart';

import '../internal/iso_temporal.dart';
import '../internal/rule_id.dart';
import '../phone/phone_parser.dart';
import '../values/email.dart';
import 'field_error.dart';
import 'form_snapshot.dart';

part 'rules_app.dart';
part 'rules_basic.dart';
part 'rules_date.dart';
part 'rules_format.dart';
part 'rules_password.dart';

/// The signature of a hand-written check: returns the error for [value], or
/// `null` if it is valid. [form] holds every field of the form.
typedef RuleCheck = FieldError? Function(String value, FormSnapshot form);

/// A validation rule for one field.
///
/// Rules are data: each has a stable [id], compares by value, and (except
/// [Custom]) round-trips through [toJson] and `RuleCodec`. A rule sees the
/// whole form, so cross-field checks such as [SameAs] use the same mechanism
/// as everything else.
///
/// **Empty values pass every rule except [RequiredRule] and
/// [MustBeTrueRule].** Presence is the job of `required`, so an optional
/// field with `[.minLength(8)]` accepts an empty value. [AppRule] and
/// [Custom] receive every value and decide for themselves.
///
/// The factory constructors enable dot shorthands where a [Rule] is
/// expected: `rules: [.required(), .maxLength(50)]`.
sealed class Rule {
  /// Base constructor for the built-in rules.
  const Rule();

  /// The value must not be empty or only whitespace. See [RequiredRule].
  const factory Rule.required() = RequiredRule;

  /// At least [min] characters. See [MinLength].
  const factory Rule.minLength(int min) = MinLength;

  /// At most [max] characters. See [MaxLength].
  const factory Rule.maxLength(int max) = MaxLength;

  /// The whole value matches [pattern]. See [MatchesPattern].
  const factory Rule.pattern(
    String name,
    String pattern, {
    bool caseSensitive,
  }) = MatchesPattern;

  /// A well-formed email address. See [EmailRule].
  const factory Rule.email() = EmailRule;

  /// A valid phone number. See [PhoneRule].
  const factory Rule.phone({String? defaultRegion, PhoneParser parser}) =
      PhoneRule;

  /// Contains a digit. See [HasDigit].
  const factory Rule.hasDigit() = HasDigit;

  /// Contains an uppercase letter. See [HasUppercase].
  const factory Rule.hasUppercase() = HasUppercase;

  /// Contains a lowercase letter. See [HasLowercase].
  const factory Rule.hasLowercase() = HasLowercase;

  /// Contains a symbol. See [HasSymbol].
  const factory Rule.hasSymbol() = HasSymbol;

  /// Equals the value of [field]. See [SameAs].
  const factory Rule.sameAs(String field) = SameAs;

  /// The value is `'true'`. See [MustBeTrueRule].
  const factory Rule.mustBeTrue() = MustBeTrueRule;

  /// A `YYYY-MM-DD` calendar date. See [DateRule].
  const factory Rule.date() = DateRule;

  /// A 24-hour `HH:MM` time. See [TimeRule].
  const factory Rule.time() = TimeRule;

  /// A `YYYY-MM-DDTHH:MM` local date and time. See [DateTimeRule].
  const factory Rule.dateTime() = DateTimeRule;

  /// Not before [bound]. See [Earliest].
  const factory Rule.earliest(String bound) = Earliest;

  /// Not after [bound]. See [Latest].
  const factory Rule.latest(String bound) = Latest;

  /// Not after today (or now). See [NotInFuture].
  const factory Rule.notInFuture({Clock clock}) = NotInFuture;

  /// A birth date at least [years] years ago. See [MinAge].
  const factory Rule.minAge(int years, {Clock clock}) = MinAge;

  /// Strictly before the value of [field]. See [Before].
  const factory Rule.before(String field) = Before;

  /// Strictly after the value of [field]. See [After].
  const factory Rule.after(String field) = After;

  /// A hand-written, non-serializable check. See [Custom].
  const factory Rule.custom(RuleCheck fn) = Custom;

  /// A common password policy: at least 8 characters with a digit, an
  /// uppercase letter, a lowercase letter and a symbol.
  static const List<Rule> strongPassword = [
    MinLength(8),
    HasDigit(),
    HasUppercase(),
    HasLowercase(),
    HasSymbol(),
  ];

  /// The stable id this rule is serialized under.
  ///
  /// Built-in ids have no namespace (`minLength`); [AppRule] ids always do
  /// (`app:noDisposableEmail`).
  String get id => switch (this) {
    RequiredRule() => 'required',
    MinLength() => 'minLength',
    MaxLength() => 'maxLength',
    MatchesPattern() => 'pattern',
    EmailRule() => 'email',
    PhoneRule() => 'phone',
    HasDigit() => 'hasDigit',
    HasUppercase() => 'hasUppercase',
    HasLowercase() => 'hasLowercase',
    HasSymbol() => 'hasSymbol',
    SameAs() => 'sameAs',
    MustBeTrueRule() => 'mustBeTrue',
    DateRule() => 'date',
    TimeRule() => 'time',
    DateTimeRule() => 'dateTime',
    Earliest() => 'earliest',
    Latest() => 'latest',
    NotInFuture() => 'notInFuture',
    MinAge() => 'minAge',
    Before() => 'before',
    After() => 'after',
    AppRule(:final id) => id,
    Custom() => 'custom',
  };

  /// Returns the error for [value], or `null` if it is valid.
  ///
  /// [form] holds every field of the form, keyed by name.
  FieldError? check(String value, FormSnapshot form);

  /// This rule as JSON: `{"id": ..., ...params}`.
  ///
  /// Throws [UnsupportedError] for [Custom], which wraps a function.
  Map<String, Object?> toJson() => switch (this) {
    RequiredRule() ||
    EmailRule() ||
    HasDigit() ||
    HasUppercase() ||
    HasLowercase() ||
    HasSymbol() ||
    MustBeTrueRule() ||
    DateRule() ||
    TimeRule() ||
    DateTimeRule() ||
    NotInFuture() => {'id': id},
    MinLength(:final min) => {'id': id, 'min': min},
    MaxLength(:final max) => {'id': id, 'max': max},
    MatchesPattern(:final name, :final pattern, :final caseSensitive) => {
      'id': id,
      'name': name,
      'pattern': pattern,
      if (!caseSensitive) 'caseSensitive': false,
    },
    PhoneRule(:final defaultRegion) => {
      'id': id,
      'defaultRegion': ?defaultRegion,
    },
    SameAs(:final field) ||
    Before(:final field) ||
    After(:final field) => {'id': id, 'field': field},
    Earliest(:final bound) ||
    Latest(:final bound) => {'id': id, 'bound': bound},
    MinAge(:final years) => {'id': id, 'years': years},
    AppRule(:final params) => {...params, 'id': id},
    Custom() => throw UnsupportedError(
      'Custom rules wrap a function and cannot be serialized. '
      'Register an AppRule instead.',
    ),
  };

  List<Object?> get _props => switch (this) {
    PhoneRule(:final defaultRegion, :final parser) => [defaultRegion, parser],
    NotInFuture(:final clock) => [clock],
    MinAge(:final years, :final clock) => [years, clock],
    AppRule(:final id, :final params) => [id, params],
    Custom(:final fn) => [fn],
    _ => [toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is Rule &&
      other.runtimeType == runtimeType &&
      const DeepCollectionEquality().equals(_props, other._props);

  @override
  int get hashCode =>
      Object.hash(runtimeType, const DeepCollectionEquality().hash(_props));

  @override
  String toString() => switch (this) {
    Custom() => 'Custom(<function>)',
    _ => '$runtimeType(${toJson()})',
  };
}
