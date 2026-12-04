part of 'rule.dart';

/// An app-defined rule that serializes like a built-in one.
///
/// Apps usually get these from `RuleRegistry.create` or by decoding JSON,
/// not by calling this constructor. [id] must be namespaced
/// (`app:noDisposableEmail`), and [params] are what `toJson` writes next to
/// it. Equality compares [id] and [params], not [checker].
///
/// Unlike the built-ins, [checker] also receives empty values.
final class AppRule(
  /// The namespaced id, such as `app:noDisposableEmail`.
  @override final String id,

  /// The rule's parameters, as they appear in JSON.
  final Map<String, Object?> params,

  /// The check built from [params].
  final RuleCheck checker,
) extends Rule {
  /// Creates an app rule. [params] must not contain the key `id`.
  this
    : assert(
        namespacedRuleId.hasMatch(id),
        'App rule ids are namespaced, such as "app:name". Got "$id".',
      ),
      assert(!params.containsKey('id'), 'params must not contain "id".');

  @override
  FieldError? check(String value, FormSnapshot form) => checker(value, form);
}

/// An escape hatch: a hand-written check that is not serializable.
///
/// Use it for one-off rules in code. [toJson] throws, so a [Custom] rule
/// cannot be sent to or loaded from remote config; register an [AppRule]
/// for that. Equality is the identity of [fn].
///
/// Unlike the built-ins, [fn] also receives empty values.
final class const Custom(
  /// The check to run.
  final RuleCheck fn,
) extends Rule {
  /// Creates a custom rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) => fn(value, form);
}
