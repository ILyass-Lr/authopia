## Unreleased

- `AuthFlow`: the drop-in auth UI, drawn by an `AuthSkin`, with system back
  support and `onAuthenticated`.
- `AuthScope` and the form builders (`SignInForm.builder`, …, `OtpForm.builder`)
  for custom screens and routing.
- `AuthSkin` with named layout parts (`AuthScreen`) and a method per input
  kind; sealed `FieldViewState`s with keyboard, autofill and formatters.
- Riverpod view models: controllers and focus per field, errors after
  leaving a field or submitting, OTP auto-submit and resend countdown.
- `fieldRulesProvider` for per-form rule overrides from any `ProviderScope`.
- Providers are generated with `riverpod_generator` (`@riverpod`); the
  generated files ship with the package.

## 0.0.1

- Initial workspace setup. No public API yet.
