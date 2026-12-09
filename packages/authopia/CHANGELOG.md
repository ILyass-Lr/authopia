## Unreleased

**Breaking:** no more Riverpod. A public package must not dictate the app's
state-management version; an app on Riverpod 2 could not install 0.1.x.

- `AuthController<S>` (a `ChangeNotifier` and `ValueListenable` of the flow
  state) replaces `authEnvironmentProvider`, `authMachineProvider` and
  `authStateProvider`. Create one yourself to share it with your router
  (`AuthScope.controller`, `AuthFlow.controller`).
- `AuthFormController` and `OtpController` replace `authFormProvider` and
  `otpProvider`; get them from `AuthController.form(...)` and `.otp`.
- `AuthRuleOverrides(rules: {(form: .signUp, field: 'password'): [...]})`
  replaces `fieldRulesProvider(...).overrideWithValue(...)`. Overrides nest;
  the inner one wins per field.
- `AuthScope.of(context)` returns the controller; `AuthScope.stateOf(context)`
  rebuilds on every change.
- No generated code and no build_runner.

Added:

- `AuthFlow(onSignedIn:)`: the session plus `Authenticated.credentials`
  (identifier and form values, never the password).
- `AuthFlow(onFailure:, onNotice:)`: called once per failure or notice, for
  snackbars and dialogs.
- `AuthFlow(confirmBack:)` and the `AuthBackConfirmation` widget: asked
  before the back link, the sign-in link and the system back leave a step.
- `AuthFlow(codePresentation: .overlay)`: the code step sits over the form
  that sent the code (a sheet), which keeps what the user typed. The form
  underneath does not show the code step's failure.
- `initialValues` on `AuthController`, `AuthScope` and `AuthFlow`: values
  fields start with, per form and field.
- `AuthScreen.field(name)`, `AuthScreen.link(kind)` and `AuthScreen.busy`,
  for layouts that place parts apart (remember-me next to the
  forgot-password link) or disable the whole screen during a call.

## 0.1.2 - 2026-12-07

- No changes; released with the other Authopia packages.

## 0.1.1 - 2026-12-07

- The example puts the first name before the email.
- Fix the repository and issue tracker URLs (released with a
  placeholder in 0.1.0).

## 0.1.0 - 2026-12-07

First release. The headless Flutter layer.

- `AuthFlow`: the drop-in auth UI, drawn by an `AuthSkin`, with system back
  support and `onAuthenticated`.
- `AuthScope` and the form builders (`SignInForm.builder`, …,
  `OtpForm.builder`) for custom screens and routing; `authStateProvider`.
- `AuthSkin` with named layout parts (`AuthScreen`) and one method per
  input kind; sealed `FieldViewState`s with keyboard, autofill, formatters
  and errors.
- Riverpod view models (generated with `riverpod_generator`; the generated
  files ship with the package): controllers and focus per field, errors
  after leaving a field or submitting, server errors until the field is
  edited, OTP auto-submit and resend countdown.
- `fieldRulesProvider` for per-form rule overrides from any
  `ProviderScope`.
- Never depends on a design system (`material_ui`, `cupertino_ui` or the
  framework's deprecated Material/Cupertino libraries).
- Example app: the email-password preset with a Material skin over an
  in-memory demo backend.
