import 'package:authopia_core/authopia_core.dart';
import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';

import 'auth_controller.dart';

/// Replaces the app rules of some fields for every `AuthScope` (or
/// `AuthFlow`) below it, without touching the config.
///
/// ```dart
/// AuthRuleOverrides(
///   rules: {
///     (form: .signUp, field: 'password'): [.minLength(12), .hasSymbol()],
///   },
///   child: AuthFlow(config: config, skin: skin),
/// )
/// ```
///
/// Overrides nest: an inner one adds to the outer ones and wins for the
/// fields both name. Built-in rules (the field kind's type checks) always
/// stay.
class AuthRuleOverrides extends StatelessWidget {
  /// Overrides [rules] for the subtree [child].
  const AuthRuleOverrides({
    super.key,
    required this.rules,
    required this.child,
  });

  /// The replacement rules, by form and field.
  final Map<FieldKey, List<Rule>> rules;

  /// The subtree they apply to.
  final Widget child;

  /// The overrides in effect at [context] (empty when there are none).
  static Map<FieldKey, List<Rule>> of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_InheritedRuleOverrides>()
          ?.rules ??
      const {};

  @override
  Widget build(BuildContext context) =>
      _InheritedRuleOverrides(rules: {...of(context), ...rules}, child: child);
}

class _InheritedRuleOverrides extends InheritedWidget {
  const _InheritedRuleOverrides({required this.rules, required super.child});

  final Map<FieldKey, List<Rule>> rules;

  @override
  bool updateShouldNotify(_InheritedRuleOverrides old) =>
      !const DeepCollectionEquality().equals(rules, old.rules);
}
