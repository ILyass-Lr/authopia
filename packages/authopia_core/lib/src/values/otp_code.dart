final _digits = RegExp(r'^[0-9]+$');

/// A one-time password made only of ASCII digits.
///
/// A zero-cost wrapper over [String]; it stays a string so leading zeros
/// survive.
extension type const OtpCode._(String value) implements String {
  /// Returns [input] as an [OtpCode] if it is exactly [length] ASCII digits,
  /// or `null` otherwise.
  static OtpCode? tryParse(String input, {required int length}) =>
      input.length == length && _digits.hasMatch(input)
      ? OtpCode._(input)
      : null;
}
