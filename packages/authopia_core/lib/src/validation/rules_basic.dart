part of 'rule.dart';

/// Fails with [Required] when the value is empty or only whitespace.
final class const RequiredRule() extends Rule {
  /// Creates a `required` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.trim().isEmpty ? const Required() : null;
}

/// Fails with [TooShort] when the value has fewer than [min] characters.
///
/// Characters are Unicode code points, so an emoji counts once.
final class const MinLength(
  /// The minimum number of characters.
  final int min,
) extends Rule {
  /// Creates a `minLength` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isNotEmpty && value.runes.length < min ? TooShort(min) : null;
}

/// Fails with [TooLong] when the value has more than [max] characters.
///
/// Characters are Unicode code points, so an emoji counts once.
final class const MaxLength(
  /// The maximum number of characters.
  final int max,
) extends Rule {
  /// Creates a `maxLength` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.runes.length > max ? TooLong(max) : null;
}

final _patternCache = <(String, bool), RegExp>{};

/// Fails with [PatternMismatch] when the whole value does not match
/// [pattern].
///
/// The pattern is anchored for you: `[0-9]{5}` accepts `12345` but not
/// `x12345`. [name] identifies the pattern to the app's error messages, for
/// example `postalCode`.
final class const MatchesPattern(
  /// The name the app keys its error message on.
  final String name,

  /// A regular expression (JavaScript-style syntax, as in [RegExp]).
  final String pattern, {

  /// Whether letters must match case exactly.
  final bool caseSensitive = true,
}) extends Rule {
  /// Creates a `pattern` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) {
    if (value.isEmpty) return null;
    final key = (pattern, caseSensitive);
    final regex = _patternCache[key] ??= RegExp(
      '^(?:$pattern)\$',
      caseSensitive: caseSensitive,
    );
    return regex.hasMatch(value) ? null : PatternMismatch(name);
  }
}

/// Fails with [MustMatch] when the value differs from the value of [field].
///
/// Also fails when the form has no field named [field], so a typo in the
/// name cannot make the check pass silently.
final class const SameAs(
  /// The name of the field this value must equal.
  final String field,
) extends Rule {
  /// Creates a `sameAs` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || value == form[field] ? null : MustMatch(field);
}

/// Fails with [MustBeTrue] unless the value is `'true'`.
///
/// Meant for checkboxes, whose value is `'true'` or `'false'`.
final class const MustBeTrueRule() extends Rule {
  /// Creates a `mustBeTrue` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value == 'true' ? null : const MustBeTrue();
}
