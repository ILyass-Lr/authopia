## Unreleased

- Flow machine: `AuthMachine<S>` with `dispatch(AuthEvent)`, `state` and a
  `states` stream; sealed `AuthStep`, `OtpPurpose`, `AuthEvent`,
  `AuthFailure`, plus `AuthNotice`. Covers sign-in (with second factor and
  unverified accounts), sign-up with or without code, password reset with or
  without `verifyReset`, back, resend cooldowns and stale responses.
- Transport: `AuthTransport` interface, `HttpAuthTransport` on
  `package:http`, `AuthCall`, `FailureMapper` and `defaultFailure`.
- New errors: `InvalidOtpCode`, `ServerMessage`.
- Cancellation: `AuthTransport.send` takes a `CancelSignal`; the machine
  cancels the call in flight on back, go-to-sign-in, restart and dispose.
  `HttpAuthTransport` aborts through `package:http`'s `abortTrigger`.

- Config: `AuthConfig<S>` with independent axes (`IdentifierSpec`,
  `SignUpVerification`, `SecondFactor`, `ForgotPassword`), validated at
  construction (`AuthConfigException` lists every problem).
- Presets: `AuthConfig.emailPassword`, `.phonePassword`,
  `.emailOrPhonePassword`.
- Field specs (`identifier`, `text`, `password`, `confirmPassword`,
  `checkbox`, `date`, `choice`) with a parse step before rules, built-in
  rules, `withRules` and whole-form validation on canonical values.
- Endpoints: `Endpoint<Req, Res>` with `body`/`parse` mappers, typed
  request objects, `AuthEndpoints<S>`.
- New errors: `InvalidEmailOrPhone`, `InvalidChoice`.

- Validation: sealed `FieldError` codes, sealed `Rule` with built-in rules
  (`required`, `minLength`, `maxLength`, `pattern`, `email`, `phone`,
  `hasDigit`, `hasUppercase`, `hasLowercase`, `hasSymbol`, `sameAs`,
  `mustBeTrue`), `Rule.strongPassword`, `FormSnapshot` for cross-field rules,
  `firstError` / `allErrors`.
- Date and time rules on fixed-width ISO 8601 strings: `date`, `time`,
  `dateTime`, `earliest`, `latest`, `notInFuture`, `minAge`, `before`,
  `after`, with an injectable `Clock`.
- `RuleCodec`: versioned JSON for rule lists, namespaced app rules through
  `RuleRegistry`, `UnknownRulePolicy` (fail in debug, skip in release).
- Value types `Email`, `PhoneNumber` (E.164) and `OtpCode`.
- `PhoneParser` interface with `DefaultPhoneParser` over
  `package:phone_numbers_parser`.

## 0.0.1

- Initial workspace setup. No public API yet.
