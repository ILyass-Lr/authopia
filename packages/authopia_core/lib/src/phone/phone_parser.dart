import 'package:phone_numbers_parser/phone_numbers_parser.dart' as lib;

import '../values/phone_number.dart';

/// Parses user-typed phone numbers into E.164 [PhoneNumber]s.
///
/// Phone numbering is too irregular to hand-roll, so this stays behind an
/// interface. [DefaultPhoneParser] wraps a libphonenumber port; apps can
/// inject their own implementation (for example one backed by a platform
/// plugin).
abstract interface class PhoneParser {
  /// Parses [input], reading national numbers (`0612345678`) as belonging to
  /// [defaultRegion] (an ISO 3166-1 alpha-2 code such as `MA`).
  ///
  /// Returns `null` if [input] is not a valid number.
  PhoneNumber? parse(String input, {String? defaultRegion});
}

/// The default [PhoneParser], backed by `package:phone_numbers_parser`.
final class const DefaultPhoneParser() implements PhoneParser {
  /// Creates the default parser. It holds no state.
  this;

  @override
  PhoneNumber? parse(String input, {String? defaultRegion}) {
    final region = defaultRegion == null
        ? null
        : lib.isoCodeConversionMap[defaultRegion.toUpperCase()];
    // An unknown region would otherwise be silently ignored.
    if (defaultRegion != null && region == null) return null;
    try {
      final number = lib.PhoneNumber.parse(input, callerCountry: region);
      if (!number.isValid()) return null;
      return PhoneNumber.tryParseE164(number.international);
    } on lib.PhoneNumberException {
      return null;
    }
  }
}
