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
