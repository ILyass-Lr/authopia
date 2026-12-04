final _e164Pattern = RegExp(r'^\+[1-9][0-9]{1,14}$');

/// A phone number in E.164 form, such as `+212612345678`.
///
/// A zero-cost wrapper over [String]. Get one from a `PhoneParser`, which
/// handles national formats and per-region validity. [tryParseE164] only
/// checks the E.164 shape and exists so custom parsers can build values.
extension type const PhoneNumber._(String value) implements String {
  /// Returns [input] as a [PhoneNumber] if it is already in E.164 form
  /// (`+`, then 2 to 15 digits, the first not zero), or `null` otherwise.
  static PhoneNumber? tryParseE164(String input) =>
      _e164Pattern.hasMatch(input) ? PhoneNumber._(input) : null;
}
