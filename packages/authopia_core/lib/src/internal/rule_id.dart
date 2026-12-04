/// Ids of app-defined rules: `namespace:name`, for example
/// `app:noDisposableEmail`. Built-in ids have no namespace, so the two can
/// never collide.
final namespacedRuleId = RegExp(r'^[a-z][a-z0-9_]*:[A-Za-z0-9_.-]+$');
