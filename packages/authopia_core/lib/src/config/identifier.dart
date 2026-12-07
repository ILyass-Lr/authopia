import '../phone/phone_parser.dart';
import '../validation/field_error.dart';
import '../values/email.dart';
import '../values/phone_number.dart';
import 'parse_result.dart';

// Input that only uses characters found in phone numbers. Used to pick the
// most helpful error for an email-or-phone field.
final _phoneLike = RegExp(r'^[+\d\s().-]+$');

/// What users identify themselves with: one axis of the auth config.
///
/// Use the factories through dot shorthands:
/// `identifier: .emailOrPhone(defaultRegion: 'MA')`.
sealed class IdentifierSpec {
  /// Base constructor for the identifier kinds.
  const IdentifierSpec();

  /// An email address. See [EmailIdentifierSpec].
  const factory IdentifierSpec.email() = EmailIdentifierSpec;

  /// A phone number. See [PhoneIdentifierSpec].
  const factory IdentifierSpec.phone({
    String? defaultRegion,
    PhoneParser parser,
  }) = PhoneIdentifierSpec;

  /// Either, told apart by an `@`. See [EmailOrPhoneIdentifierSpec].
  const factory IdentifierSpec.emailOrPhone({
    String? defaultRegion,
    PhoneParser parser,
  }) = EmailOrPhoneIdentifierSpec;

  /// The field name forms use for this identifier unless told otherwise:
  /// `email`, `phone` or `identifier`.
  String get defaultFieldName => switch (this) {
    EmailIdentifierSpec() => 'email',
    PhoneIdentifierSpec() => 'phone',
    EmailOrPhoneIdentifierSpec() => 'identifier',
  };

  /// Reads [raw] (trimmed) as an [Identifier], or returns `null` if it is
  /// not valid for this kind.
  Identifier? identify(String raw) {
    final input = raw.trim();
    return switch (this) {
      EmailIdentifierSpec() => _email(input),
      PhoneIdentifierSpec(:final defaultRegion, :final parser) => _phone(
        input,
        parser,
        defaultRegion,
      ),
      EmailOrPhoneIdentifierSpec(:final defaultRegion, :final parser) =>
        input.contains('@')
            ? _email(input)
            : _phone(input, parser, defaultRegion),
    };
  }

  /// The parse step of an identifier field: the canonical value (the email,
  /// or the E.164 number) or the most helpful error.
  ///
  /// Empty input parses to an empty value, leaving presence to `required`.
  ParseResult parse(String raw) {
    final input = raw.trim();
    if (input.isEmpty) return const Parsed('');
    if (identify(input) case final identifier?) return Parsed(identifier.value);
    return ParseFailed(switch (this) {
      EmailIdentifierSpec() => const InvalidEmail(),
      PhoneIdentifierSpec() => const InvalidPhone(),
      EmailOrPhoneIdentifierSpec() when input.contains('@') =>
        const InvalidEmail(),
      EmailOrPhoneIdentifierSpec() when _phoneLike.hasMatch(input) =>
        const InvalidPhone(),
      EmailOrPhoneIdentifierSpec() => const InvalidEmailOrPhone(),
    });
  }

  static Identifier? _email(String input) => switch (Email.tryParse(input)) {
    final email? => EmailIdentifier(email),
    null => null,
  };

  static Identifier? _phone(
    String input,
    PhoneParser parser,
    String? defaultRegion,
  ) => switch (parser.parse(input, defaultRegion: defaultRegion)) {
    final phone? => PhoneIdentifier(phone),
    null => null,
  };
}

/// Users identify themselves with an email address.
final class const EmailIdentifierSpec() extends IdentifierSpec {
  /// Creates an email identifier kind.
  this;
}

/// Users identify themselves with a phone number, stored as E.164.
final class const PhoneIdentifierSpec({
  /// The region national numbers belong to, such as `MA`.
  final String? defaultRegion,

  /// The parser that validates and normalizes numbers.
  final PhoneParser parser = const DefaultPhoneParser(),
}) extends IdentifierSpec {
  /// Creates a phone identifier kind.
  this;
}

/// Users identify themselves with an email address or a phone number in
/// the same field; input with an `@` is read as an email.
final class const EmailOrPhoneIdentifierSpec({
  /// The region national numbers belong to, such as `MA`.
  final String? defaultRegion,

  /// The parser that validates and normalizes numbers.
  final PhoneParser parser = const DefaultPhoneParser(),
}) extends IdentifierSpec {
  /// Creates an email-or-phone identifier kind.
  this;
}

/// The identifier a user entered, after validation.
///
/// Endpoint body mappers switch on it to build the request:
///
/// ```dart
/// body: (r) => switch (r.identifier) {
///   EmailIdentifier(:final email) => {'email': email, 'password': r.password},
///   PhoneIdentifier(:final phone) => {'phone': phone, 'password': r.password},
/// },
/// ```
sealed class Identifier {
  const Identifier();

  /// The canonical string: the email, or the E.164 number.
  String get value;

  @override
  bool operator ==(Object other) =>
      other is Identifier &&
      other.runtimeType == runtimeType &&
      other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);

  @override
  String toString() => '$runtimeType($value)';
}

/// An identifier that is an email address.
final class const EmailIdentifier(
  /// The email address.
  final Email email,
) extends Identifier {
  /// Creates an email identifier.
  this;

  @override
  String get value => email;
}

/// An identifier that is a phone number.
final class const PhoneIdentifier(
  /// The phone number, in E.164 form.
  final PhoneNumber phone,
) extends Identifier {
  /// Creates a phone identifier.
  this;

  @override
  String get value => phone;
}
