## 0.1.2 - 2026-12-07

- `AuthConfig` rejects a sign-up identifier that sign-in does not accept
  (for example sign-up by phone, sign-in by email), so new users can't be
  left unable to sign in. Such configs never worked; they now fail at
  startup with an `AuthConfigException` instead.

## 0.1.1 - 2026-12-07

- Presets take `leadingSignUpFields` (before the identifier) and
  `trailingSignUpFields` (after the password confirmation), so names can
  come first. The order is: leading, identifier, `extraSignUpFields`,
  password, confirmation, trailing, terms.
- Fix the repository and issue tracker URLs (released with a
  placeholder in 0.1.0).

## 0.1.0 - 2026-12-07

First release. Pure Dart: validation, configuration, the flow machine and
transports.

### Validation

- Sealed `FieldError` codes and sealed `Rule` with built-in rules:
  `required`, `minLength`, `maxLength`, `pattern`, `email`, `phone`,
  `hasDigit`, `hasUppercase`, `hasLowercase`, `hasSymbol`, `sameAs`,
  `mustBeTrue`, and `Rule.strongPassword`.
- Date and time rules on fixed-width ISO 8601 strings: `date`, `time`,
  `dateTime`, `earliest`, `latest`, `notInFuture`, `minAge`, `before`,
  `after`, with an injectable `Clock`.
- `FormSnapshot` for cross-field rules; `firstError` / `allErrors`.
- `RuleCodec`: versioned JSON for rule lists, namespaced app rules through
  `RuleRegistry`, `UnknownRulePolicy` (fail in debug, skip in release).
- Value types `Email`, `PhoneNumber` (E.164) and `OtpCode`; `PhoneParser`
  with `DefaultPhoneParser` over `package:phone_numbers_parser`.

### Configuration

- `AuthConfig<S>` built from independent axes (`IdentifierSpec`,
  `SignUpVerification`, `SecondFactor`, `ForgotPassword`), checked at
  construction: `AuthConfigException` lists every problem.
- Presets: `AuthConfig.emailPassword`, `.phonePassword`,
  `.emailOrPhonePassword`.
- Field specs (`identifier`, `text`, `password`, `confirmPassword`,
  `checkbox`, `date`, `choice`) with a parse step before rules, built-in
  rules, `withRules`, and whole-form validation on canonical values.
- Endpoints: `Endpoint<Req, Res>` with `body`/`parse` mappers, typed request
  objects and `AuthEndpoints<S>`.

### Flow machine

- `AuthMachine<S>` with `dispatch(AuthEvent)`, `state` and a `states`
  stream over sealed `AuthStep`, `OtpPurpose`, `AuthEvent` and
  `AuthFailure`, plus `AuthNotice`.
- Sign-in (with a second factor, and unverified accounts sent to the code
  step), sign-up with or without a code, password reset with or without
  `verifyReset`, back, resend cooldowns.
- Abandoned calls are cancelled (`CancelSignal`) and their late responses
  dropped.

### Transport

- `AuthTransport` and `HttpAuthTransport` on `package:http` (aborts
  through `abortTrigger`); `AuthCall`, `FailureMapper` and the
  `defaultFailure` fallback.
