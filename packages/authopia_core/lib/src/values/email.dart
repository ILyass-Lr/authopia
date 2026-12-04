final _emailPattern = RegExp(r'^[^\s@]+@[^\s@.]+(\.[^\s@.]+)+$');

/// An email address that passed [Email.tryParse].
///
/// A zero-cost wrapper over [String]. The check is pragmatic, not RFC 5322:
/// one `@`, a non-empty local part, a dotted domain and no whitespace. The
/// input is not trimmed; normalizing user input is the field's job.
extension type const Email._(String value) implements String {
  /// Returns [input] as an [Email], or `null` if it is not well formed.
  static Email? tryParse(String input) =>
      _emailPattern.hasMatch(input) ? Email._(input) : null;
}
