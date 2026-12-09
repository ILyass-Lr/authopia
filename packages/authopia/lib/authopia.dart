/// Headless, configurable auth flows for Flutter.
///
/// Provides the controllers and widgets that drive sign in, sign up, OTP and
/// password reset. Visuals come from the app through an `AuthSkin`; this
/// library depends only on Flutter itself: no design system, no state
/// management package.
library;

export 'package:authopia_core/authopia_core.dart';

export 'src/auth_controller.dart';
export 'src/auth_flow.dart';
export 'src/auth_scope.dart';
export 'src/auth_skin.dart';
export 'src/back_confirmation.dart';
export 'src/form_controller.dart';
export 'src/forms.dart';
export 'src/otp_controller.dart';
export 'src/rule_overrides.dart';
export 'src/view_states.dart';
