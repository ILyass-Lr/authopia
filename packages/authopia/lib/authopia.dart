/// Headless, configurable auth flows for Flutter.
///
/// Provides the view models and widgets that drive sign in, sign up, OTP and
/// password reset. Visuals come from the app through an `AuthSkin`; this
/// library never imports Material or Cupertino.
library;

export 'package:authopia_core/authopia_core.dart';

export 'src/auth_flow.dart';
export 'src/auth_scope.dart';
export 'src/auth_skin.dart';
export 'src/form_view_model.dart'
    show AuthFormNotifier, AuthFormState, authFormProvider;
export 'src/forms.dart';
export 'src/otp_view_model.dart' show OtpInputState, OtpNotifier, otpProvider;
export 'src/providers.dart'
    show
        AuthEnvironment,
        AuthStateNotifier,
        FieldKey,
        authEnvironmentProvider,
        authStateProvider,
        fieldRulesProvider;
export 'src/view_states.dart';
