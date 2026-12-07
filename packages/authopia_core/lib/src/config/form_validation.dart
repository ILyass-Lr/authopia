import '../validation/field_error.dart';
import '../validation/form_snapshot.dart';
import '../validation/rule_list.dart';
import 'field_spec.dart';
import 'parse_result.dart';

/// The result of validating a whole form.
final class FormValidation(
  /// Every field's canonical value (or its raw input when parsing failed),
  /// ready to build a request from.
  final FormSnapshot values,

  /// The first error of each invalid field, by field name.
  final Map<String, FieldError> errors,
) {
  /// Creates a validation result.
  this;

  /// Whether no field has an error.
  bool get isValid => errors.isEmpty;
}

/// Validates a form's fields together.
extension FieldSpecListValidation on Iterable<FieldSpec> {
  /// Parses every field of [input], then runs each field's rules against a
  /// snapshot of the canonical values.
  ///
  /// Parsing everything first means cross-field rules compare like with
  /// like: `confirmPassword` against the password as parsed, `before`
  /// against the other date as parsed. A field missing from [input] takes
  /// its [FieldSpec.initialValue]. A field whose parse fails reports that
  /// error and skips its rules.
  FormValidation validate(Map<String, String> input) {
    final values = <String, String>{};
    final errors = <String, FieldError>{};
    for (final field in this) {
      final raw = input[field.name] ?? field.initialValue;
      switch (field.parse(raw)) {
        case Parsed(:final value):
          values[field.name] = value;
        case ParseFailed(:final error):
          values[field.name] = raw;
          errors[field.name] = error;
      }
    }
    final snapshot = FormSnapshot(Map.unmodifiable(values));
    for (final field in this) {
      if (errors.containsKey(field.name)) continue;
      final value = values[field.name]!;
      if (field.effectiveRules.firstError(value, snapshot) case final error?) {
        errors[field.name] = error;
      }
    }
    return FormValidation(snapshot, Map.unmodifiable(errors));
  }
}
