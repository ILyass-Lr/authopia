part of 'rule.dart';

// Unicode-aware so non-Latin passwords are judged fairly.
final _digit = RegExp(r'\p{Nd}', unicode: true);
final _uppercase = RegExp(r'\p{Lu}', unicode: true);
final _lowercase = RegExp(r'\p{Ll}', unicode: true);
final _symbol = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);

/// Fails with [MissingDigit] unless the value contains a decimal digit.
final class const HasDigit() extends Rule {
  /// Creates a `hasDigit` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || _digit.hasMatch(value) ? null : const MissingDigit();
}

/// Fails with [MissingUppercase] unless the value contains an uppercase
/// letter.
final class const HasUppercase() extends Rule {
  /// Creates a `hasUppercase` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || _uppercase.hasMatch(value)
      ? null
      : const MissingUppercase();
}

/// Fails with [MissingLowercase] unless the value contains a lowercase
/// letter.
final class const HasLowercase() extends Rule {
  /// Creates a `hasLowercase` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || _lowercase.hasMatch(value)
      ? null
      : const MissingLowercase();
}

/// Fails with [MissingSymbol] unless the value contains a character that is
/// not a letter, a digit or whitespace.
final class const HasSymbol() extends Rule {
  /// Creates a `hasSymbol` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || _symbol.hasMatch(value) ? null : const MissingSymbol();
}
