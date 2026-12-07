/// Pure Dart core of Authopia.
///
/// Holds everything that does not need Flutter: validation rules and errors,
/// auth flow configuration, and the auth flow state machine.
library;

export 'src/config/auth_config.dart';
export 'src/config/auth_endpoints.dart';
export 'src/config/axes.dart';
export 'src/config/endpoint.dart';
export 'src/config/field_spec.dart';
export 'src/config/form_validation.dart';
export 'src/config/identifier.dart';
export 'src/config/parse_result.dart';
export 'src/config/requests.dart';
export 'src/flow/auth_event.dart';
export 'src/flow/auth_failure.dart';
export 'src/flow/auth_machine.dart';
export 'src/flow/auth_state.dart';
export 'src/flow/auth_step.dart';
export 'src/phone/phone_parser.dart';
export 'src/transport/auth_transport.dart';
export 'src/transport/default_failure.dart';
export 'src/transport/http_auth_transport.dart';
export 'src/validation/field_error.dart';
export 'src/validation/form_snapshot.dart';
export 'src/validation/rule.dart';
export 'src/validation/rule_codec.dart';
export 'src/validation/rule_list.dart';
export 'src/values/email.dart';
export 'src/values/otp_code.dart';
export 'src/values/phone_number.dart';
