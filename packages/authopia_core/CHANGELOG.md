## Unreleased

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
