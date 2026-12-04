/// Pure Dart core of Authopia.
///
/// Holds everything that does not need Flutter: validation rules and errors,
/// auth flow configuration, and the auth flow state machine.
library;

export 'src/phone/phone_parser.dart';
export 'src/validation/field_error.dart';
export 'src/validation/form_snapshot.dart';
export 'src/validation/rule.dart';
export 'src/validation/rule_codec.dart';
export 'src/validation/rule_list.dart';
export 'src/values/email.dart';
export 'src/values/otp_code.dart';
export 'src/values/phone_number.dart';
