import '../validation/field_error.dart';

/// Turns what the user typed into a field's canonical value.
///
/// Runs before the field's rules. Return [ParseFailed] when the input cannot
/// be understood at all (the rules then do not run).
typedef FieldParser = ParseResult Function(String raw);

/// The outcome of a field's parse step.
sealed class ParseResult {
  const ParseResult();
}

/// The input was understood; [value] is the canonical form rules see and
/// requests carry (a trimmed name, an E.164 phone number, an ISO date).
final class const Parsed(
  /// The canonical value.
  final String value,
) extends ParseResult {
  /// Creates a successful parse result.
  this;

  @override
  bool operator ==(Object other) => other is Parsed && other.value == value;

  @override
  int get hashCode => Object.hash(Parsed, value);

  @override
  String toString() => 'Parsed($value)';
}

/// The input could not be understood; [error] is what the field shows.
final class const ParseFailed(
  /// Why the input was rejected.
  final FieldError error,
) extends ParseResult {
  /// Creates a failed parse result.
  this;

  @override
  bool operator ==(Object other) =>
      other is ParseFailed && other.error == error;

  @override
  int get hashCode => Object.hash(ParseFailed, error);

  @override
  String toString() => 'ParseFailed($error)';
}
