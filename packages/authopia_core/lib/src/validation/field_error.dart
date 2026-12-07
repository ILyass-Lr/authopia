import 'package:collection/collection.dart';

/// Why a field value failed validation.
///
/// Errors are codes, not messages: the app maps each one to localized text.
/// The hierarchy is sealed, so an exhaustive `switch` makes the compiler flag
/// any error the app forgot to translate:
///
/// ```dart
/// String message(FieldError error) => switch (error) {
///   Required() => 'This field is required',
///   TooShort(:final min) => 'At least $min characters',
///   // ...
/// };
/// ```
///
/// Errors compare by value, so tests can write
/// `expect(error, const TooShort(8))`.
sealed class FieldError {
  const FieldError();

  List<Object?> get _props => switch (this) {
    Required() ||
    InvalidEmail() ||
    InvalidPhone() ||
    InvalidEmailOrPhone() ||
    InvalidChoice() ||
    MissingDigit() ||
    MissingUppercase() ||
    MissingLowercase() ||
    MissingSymbol() ||
    MustBeTrue() ||
    InvalidDate() ||
    InvalidTime() ||
    InvalidDateTime() ||
    DateInFuture() => const [],
    TooEarly(:final earliest) => [earliest],
    TooLate(:final latest) => [latest],
    TooYoung(:final minAge) => [minAge],
    MustBeBefore(:final otherField) => [otherField],
    MustBeAfter(:final otherField) => [otherField],
    InvalidOtpCode(:final length) => [length],
    ServerMessage(:final text) => [text],
    TooShort(:final min) => [min],
    TooLong(:final max) => [max],
    PatternMismatch(:final name) => [name],
    MustMatch(:final otherField) => [otherField],
    AppError(:final code, :final params) => [code, params],
  };

  @override
  bool operator ==(Object other) =>
      other is FieldError &&
      other.runtimeType == runtimeType &&
      const DeepCollectionEquality().equals(_props, other._props);

  @override
  int get hashCode =>
      Object.hash(runtimeType, const DeepCollectionEquality().hash(_props));

  @override
  String toString() => '$runtimeType(${_props.join(', ')})';
}

/// The value is empty or only whitespace.
final class const Required() extends FieldError {
  /// Creates a [Required] error.
  this;
}

/// The value has fewer than [min] characters.
final class const TooShort(
  /// The minimum number of characters.
  final int min,
) extends FieldError {
  /// Creates a [TooShort] error.
  this;
}

/// The value has more than [max] characters.
final class const TooLong(
  /// The maximum number of characters.
  final int max,
) extends FieldError {
  /// Creates a [TooLong] error.
  this;
}

/// The value does not match the pattern called [name].
///
/// [name] is what the app keys its message on, for example `postalCode`.
final class const PatternMismatch(
  /// The name given to the pattern rule.
  final String name,
) extends FieldError {
  /// Creates a [PatternMismatch] error.
  this;
}

/// The value is not a well-formed email address.
final class const InvalidEmail() extends FieldError {
  /// Creates an [InvalidEmail] error.
  this;
}

/// The value is not a valid phone number.
final class const InvalidPhone() extends FieldError {
  /// Creates an [InvalidPhone] error.
  this;
}

/// The value contains no digit.
final class const MissingDigit() extends FieldError {
  /// Creates a [MissingDigit] error.
  this;
}

/// The value contains no uppercase letter.
final class const MissingUppercase() extends FieldError {
  /// Creates a [MissingUppercase] error.
  this;
}

/// The value contains no lowercase letter.
final class const MissingLowercase() extends FieldError {
  /// Creates a [MissingLowercase] error.
  this;
}

/// The value contains no symbol (a character that is not a letter, a digit
/// or whitespace).
final class const MissingSymbol() extends FieldError {
  /// Creates a [MissingSymbol] error.
  this;
}

/// The value differs from the value of [otherField].
final class const MustMatch(
  /// The name of the field this value must equal.
  final String otherField,
) extends FieldError {
  /// Creates a [MustMatch] error.
  this;
}

/// The value must be `'true'` (for example an accepted terms checkbox).
final class const MustBeTrue() extends FieldError {
  /// Creates a [MustBeTrue] error.
  this;
}

/// An error raised by an app-defined rule.
///
/// [code] is namespaced like the rule ids (`app:disposableEmail`) and
/// [params] carries whatever the message needs.
final class const AppError(
  /// The namespaced error code.
  final String code, [

  /// Values for the localized message.
  final Map<String, Object?> params = const {},
]) extends FieldError {
  /// Creates an [AppError] error.
  this;
}

/// The value is not a `YYYY-MM-DD` calendar date.
final class const InvalidDate() extends FieldError {
  /// Creates an [InvalidDate] error.
  this;
}

/// The value is not a 24-hour `HH:MM` time.
final class const InvalidTime() extends FieldError {
  /// Creates an [InvalidTime] error.
  this;
}

/// The value is not a `YYYY-MM-DDTHH:MM` date and time.
final class const InvalidDateTime() extends FieldError {
  /// Creates an [InvalidDateTime] error.
  this;
}

/// The value is before [earliest].
final class const TooEarly(
  /// The earliest accepted value, in the same ISO form as the field.
  final String earliest,
) extends FieldError {
  /// Creates a [TooEarly] error.
  this;
}

/// The value is after [latest].
final class const TooLate(
  /// The latest accepted value, in the same ISO form as the field.
  final String latest,
) extends FieldError {
  /// Creates a [TooLate] error.
  this;
}

/// The value is a date or date-time in the future.
final class const DateInFuture() extends FieldError {
  /// Creates a [DateInFuture] error.
  this;
}

/// The birth date makes the user younger than [minAge] years.
final class const TooYoung(
  /// The minimum age in whole years.
  final int minAge,
) extends FieldError {
  /// Creates a [TooYoung] error.
  this;
}

/// The value is not strictly before the value of [otherField].
final class const MustBeBefore(
  /// The name of the field this value must precede.
  final String otherField,
) extends FieldError {
  /// Creates a [MustBeBefore] error.
  this;
}

/// The value is not strictly after the value of [otherField].
final class const MustBeAfter(
  /// The name of the field this value must follow.
  final String otherField,
) extends FieldError {
  /// Creates a [MustBeAfter] error.
  this;
}

/// The value is neither a well-formed email address nor something that
/// looks like a phone number (a field that accepts either).
final class const InvalidEmailOrPhone() extends FieldError {
  /// Creates an [InvalidEmailOrPhone] error.
  this;
}

/// The value is not one of the field's options.
final class const InvalidChoice() extends FieldError {
  /// Creates an [InvalidChoice] error.
  this;
}

/// A submitted one-time code is not exactly [length] digits.
final class const InvalidOtpCode(
  /// The number of digits a code has.
  final int length,
) extends FieldError {
  /// Creates an [InvalidOtpCode] error.
  this;
}

/// An error the server described in words, for backends that return field
/// errors as text (often already translated) instead of codes.
///
/// The one deliberate exception to "errors are codes": the text comes from
/// the server, so the app shows it as-is.
final class const ServerMessage(
  /// The server's message.
  final String text,
) extends FieldError {
  /// Creates a [ServerMessage] error.
  this;
}
