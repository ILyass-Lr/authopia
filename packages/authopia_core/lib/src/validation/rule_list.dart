import 'field_error.dart';
import 'form_snapshot.dart';
import 'rule.dart';

/// Runs a field's rules, in order.
extension RuleListValidation on Iterable<Rule> {
  /// The first error for [value], or `null` if every rule passes.
  ///
  /// This is what a field shows under its input.
  FieldError? firstError(
    String value, [
    FormSnapshot form = FormSnapshot.empty,
  ]) {
    for (final rule in this) {
      if (rule.check(value, form) case final error?) return error;
    }
    return null;
  }

  /// Every error for [value], in rule order.
  ///
  /// Useful for checklists such as live password-strength hints.
  List<FieldError> allErrors(
    String value, [
    FormSnapshot form = FormSnapshot.empty,
  ]) => [for (final rule in this) ?rule.check(value, form)];
}
