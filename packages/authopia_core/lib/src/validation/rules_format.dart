part of 'rule.dart';

/// Fails with [InvalidEmail] unless the value is a well-formed email
/// address, as defined by [Email.tryParse].
final class const EmailRule() extends Rule {
  /// Creates an `email` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || Email.tryParse(value) != null
      ? null
      : const InvalidEmail();
}

/// Fails with [InvalidPhone] unless [parser] accepts the value.
///
/// National numbers are read as belonging to [defaultRegion] (an ISO 3166-1
/// alpha-2 code such as `MA`); without it, only international numbers
/// (`+212...`) pass.
final class const PhoneRule({
  /// The region national numbers belong to, such as `MA`.
  final String? defaultRegion,

  /// The parser that decides validity. Not serialized: `RuleCodec` supplies
  /// its own when decoding.
  final PhoneParser parser = const DefaultPhoneParser(),
}) extends Rule {
  /// Creates a `phone` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || parser.parse(value, defaultRegion: defaultRegion) != null
      ? null
      : const InvalidPhone();
}
