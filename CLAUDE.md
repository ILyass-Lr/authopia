# Authopia

Flutter packages for headless, configurable auth flows: sign in, sign up,
OTP verification, forgot/reset password. Released from GitHub (0.1.0); not on
pub.dev yet (see RELEASING.md).

The goal for consumers: declare a config (identifier type, fields, validation
rules, endpoints + DTO mappers), provide a skin, drop in a widget, done.

## Why it exists

In client projects, auth ate the most time and testing:
- Clients keep changing validation rules per field.
- Navigation bugs between sign-up / sign-in / forgot-password flows.
- OTP endpoint confusion: the same "verify OTP" screen/endpoint reused for
  sign-up verification, sign-in challenge and password reset.

## Core design decisions (settled — don't re-litigate)

- **Compose, don't enumerate.** Config is built from independent axes
  (identifier kind × sign-up verification × sign-in second factor × reset
  channel). No preset per combination. Ship 3–4 named presets as shortcuts.
- **Runtime config, no build_runner.** Rules change too often for codegen,
  so nothing an app writes (config, rules, skin) needs a generator, and the
  packages themselves use none.
  Mason only later, for one-off per-app scaffolding (config + skin stubs).
- **Validation rules are data.** Sealed `Rule` with `check(value, FormSnapshot)`
  so cross-field rules (confirm password) work. Each rule has a stable id and
  `toJson`/`fromJson` so rules can be loaded from JSON (remote config/backend).
  Custom rules register under a namespaced id (`app:...`). JSON has a schema
  `version`. Unknown rule id: fail closed in debug, log and skip in release.
  A `Custom(fn)` escape hatch exists but is not serializable.
- **Errors are codes, not strings.** Sealed `FieldError` (`Required`,
  `TooShort(min)`, `MustMatch(field)`, ...). The app maps them to localized text.
- **Value types as extension types:** `Email`, `PhoneNumber`, `OtpCode`.
- **Field values are strings.** A checkbox is `'true'`/`'false'`; dates and
  times are fixed-width ISO 8601 (`YYYY-MM-DD`, `HH:MM`,
  `YYYY-MM-DDTHH:MM`, no zone), so ordering rules compare strings. Display
  format and locale belong to the skin. Turning typed input (`04/12/2026`)
  into the canonical string is a field-level parse step that runs before
  rules and can fail with its own error (Phase 2); rules never parse locales.
- **Empty values pass every rule except `required` and `mustBeTrue`.** Rules
  don't trim; normalization is the field's job.
- **Flows are a pure-Dart state machine.** Sealed `AuthStep` (`SignInStep`,
  `SignUpStep(index)`, `ForgotPasswordStep`, `OtpStep(purpose, target)`,
  `NewPasswordStep(identifier, code, resetToken?)`, `Authenticated(session)`).
  Navigation is derived from state; the package never pushes routes.
  `AuthMachine.dispatch(event)` drives it; events that don't apply to the
  current step are ignored; `back`/`goToSignIn` (and `restart`/`dispose`)
  work mid-call: they cancel the request via a `CancelSignal` that each
  transport maps to its own abort (`abortTrigger`, Dio `CancelToken`), and
  any late response is dropped anyway. Every transition is listed in `auth_machine.dart` and
  tested in `test/flow/`.
- **OTP purpose is explicit:** sealed `OtpPurpose` (`VerifySignUp(identifier)`,
  `SignInChallenge(challengeId)`, `ResetPassword(identifier)`), and the
  endpoint is chosen by an exhaustive switch on it.
- **Unverified account at sign-in** (`AccountNotVerified` from the app's
  mapper) jumps to the sign-up code step and resends the code.
- **Sign-up is a list of steps** (`steps: [SignUpStepSpec(fields: ...)]`).
  v1 allows exactly one step; multi-step comes later without breaking the API.
- **Networking:** one base URL. Each endpoint = method + path + `body:` mapper
  (form → JSON via the app's DTO) + `parse:` mapper (JSON → app DTO).
  HTTP goes through an injected `AuthTransport`: `HttpAuthTransport` (on
  `package:http`, in core, zero setup) or `DioAuthTransport` in the separate
  `authopia_dio` package, which takes the app's own `Dio` instance so its
  interceptors and options apply. Dio stays out of core so non-Dio apps
  don't pull it in. Transports return every status as a response; only "no
  response" throws. DTOs stay in the app.
- **Headless UI.** `authopia` imports only `package:flutter/widgets.dart` and
  `package:flutter/services.dart`, never a design system: not
  `flutter/material.dart`/`cupertino.dart` (deprecated since Flutter 3.47)
  and not the `material_ui`/`cupertino_ui` packages that replace them, in
  imports or in `dependencies` (a test enforces both). Apps implement
  `AuthSkin`: `layout(context, AuthScreen)` gets named parts (step, fields,
  primary, links, failure, notice), plus `textField`, `checkbox`,
  `dateField`, `choiceField`, `otpInput`, `primaryAction`, `link`, `failure`,
  `notice`. The package provides controllers, focus nodes and sealed
  `FieldViewState`s (keyboard, autofill, obscure, capitalization, input
  action, formatters, error); labels and messages are the skin's (it maps
  the enums and error codes). Two levels: drop-in `AuthFlow(config:, skin:)`
  and `XForm.builder((context, view) => ...)` inside an `AuthScope`.
- **Errors show after a field loses focus or after submit**, then update
  live. Errors from the last submit (incl. server `ServerMessage`s) stay
  until their field is edited. The machine re-validates on submit and is
  the authority.
- **No state-management package (decided 0.2.0, replacing Riverpod).** A
  public package must not dictate the app's Riverpod/Bloc/Provider version:
  the first real client (Riverpod 2) could not install authopia on
  Riverpod 3. `authopia` depends only on Flutter, `authopia_core` and
  `collection` (a test enforces the list). `AuthController<S>`
  (`ChangeNotifier` + `ValueListenable<AuthState<S>>`) owns the machine, one
  `AuthFormController` per form (kept for the controller's life, so back
  keeps entered values) and the `OtpController` (countdown runs only on a
  code step). `AuthScope` (an `InheritedNotifier`) creates one or takes an
  app-owned one (`AuthScope.controller`, e.g. a go_router
  `refreshListenable`); `AuthScope.of` doesn't rebuild, `stateOf` does.
  Rule overrides: `AuthRuleOverrides(rules: {(form:, field:): [...]})`
  widgets, nestable (inner wins per field), built-in rules always kept.
  Inside `AuthScope` the session type is erased to `Object?`;
  `AuthFlow<S>` casts back. A config object is a flow: create it once,
  never inside `build` (a new object restarts the flow). Riverpod apps may
  get an optional `authopia_riverpod` adapter later.
- **Architecture: MVVM**, not Clean Architecture. Model = config, rules,
  repository over `AuthTransport`. ViewModel = `ChangeNotifier`
  controllers. View = headless widgets + skin.
- **Phone parsing** goes behind a `PhoneParser` interface (libphonenumber port
  as default); never hand-rolled.
- **Config is checked at construction.** `AuthConfig` collects every
  inconsistency (missing endpoint for an axis, rule naming a field that
  doesn't exist, unreachable OTP channel, ...) into one
  `AuthConfigException`. A config that builds is one the flows can run.
- **Field kinds own their parse step and built-in rules** (identifier
  validity, required password, ISO shape, choice membership); `rules` are
  the app's and are what per-form overrides replace.
- **An endpoint that may return a session but has no `parse`** sends the
  user to sign-in instead. Reset supports both "verify → token → reset" and
  single-call APIs (`verifyReset` optional).
- **Session type `S` is generic** (`AuthConfig<S>`); name it explicitly when
  endpoints use dot shorthands, inference can't see through them.
- **Failures: app mapper first, status defaults second.** Production
  backends put meaning in body codes (Firebase/Cognito always 400) or
  per-field text (Laravel/Django), so `AuthEndpoints.failure` is the main
  path; `defaultFailure` is reliable only for 429, 5xx and network errors.
  No `AccountNotFound` (don't reveal accounts). `ServerMessage(text)` is the
  one deliberate exception to "errors are codes": server-written field text.
- **Out of scope for v1:** token refresh/session storage (expose a
  `SessionStore` interface only), social login, passkeys.
- **Out of scope entirely: file uploads.** No auth flow needs them (uploads
  happen in post-auth forms), so no `FileRule`, file errors or multipart
  transport. If the validation layer is ever reused for general forms, split
  it into its own package and add file rules there, not in authopia.
- **Combinatorics belongs in testing.** `authopia_testing` provides
  `RecordingTransport` (scripted fake), `Scenario` (actions + replies →
  expected `StepKind` and exact endpoint calls; throws `ScenarioFailure`, so
  it works under `test` and `flutter_test`), a deterministic `pairwise`
  generator, and the auth matrix: 7 axes (identifier, sign-up, second
  factor, reset, verifyReset, resend, sessionAfter), 22 pairwise cases
  instead of 640 valid ones. Each case runs `journeys(case)`, which are
  written from the axes alone (an independent oracle for the transition
  table, not a replay of the machine). The full 640 run is opt-in:
  `dart test -t exhaustive --run-skipped` in `authopia_testing`.
- **Fakes over mocks for the transport** (mocktail considered and rejected
  for it: scripted protocol, and it would be a dependency forced on apps).
  Not used in Phase 5 either: `AuthMachine` is final, and widget tests over
  the real machine with `RecordingTransport` check more than mocks would.

## Language and style

- Dart 3.14+ (Flutter 3.50+). Use primary constructors, sealed classes,
  exhaustive switches, patterns, records, extension types, dot shorthands.
- Strict analysis (see root `analysis_options.yaml`); public APIs need docs.
- The name `authopia` is kept for the GitHub releases; renaming after apps
  adopt it breaks their imports, so decide before pub.dev. `publish_to: none`
  stays while releases are GitHub-only.

## Releases

- **Semantic versioning in lockstep:** every package shares one version and
  one tag `v<version>`. Siblings depend on each other by `path:` so a git
  dependency pinned to a tag pulls consistent versions of all of them (a
  version constraint would send pub to pub.dev, where they don't exist).
- **Breaking includes adding a subtype to a sealed type apps switch on**
  (`FieldError`, `AuthFailure`, `AuthStep`, ...) and a method to `AuthSkin` or
  `AuthTransport`. While `0.x`: breaking → minor, otherwise → patch.
- Changelog entries go under `## Unreleased` (CI's `check` accepts it;
  `check --tag` at release time requires versioned headings);
  `dart run tool/release.dart bump X.Y.Z` versions everything;
  `check [--tag vX.Y.Z]` verifies; pushing the tag runs the release workflow
  (CI, tag check, install check, GitHub Release from the changelogs).
- `tool/install_check.dart` installs HEAD (or a ref) into a throwaway app
  as git dependencies and analyzes code using all public packages.

## Repo layout

Pub workspace. Run `flutter pub get` from the root.

```
packages/authopia_core   # pure Dart: rules, errors, config, flow machine
packages/authopia_dio    # pure Dart: DioAuthTransport on the app's Dio
packages/authopia        # Flutter: view models, headless widgets, AuthSkin
packages/authopia_testing  # pure Dart: recording transport, scenarios, pairwise matrix
packages/authopia/example  # Flutter app: material_ui skin over an in-memory demo backend
tool/                    # release.dart (check/bump/notes), install_check.dart
```

Checks (same as CI):

```bash
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
(cd packages/authopia_core && dart test)
(cd packages/authopia_dio && dart test)
(cd packages/authopia_testing && dart test)
(cd packages/authopia && flutter test)
(cd packages/authopia/example && flutter test)
dart run tool/release.dart check
dart run tool/install_check.dart   # committed HEAD only
```

## Plan

Build bottom-up: pure Dart first, Flutter last.

| Phase | Scope | Done when | Status |
|---|---|---|---|
| 0. Setup | Workspace, packages, strict lints, CI, license | CI green on empty project | Done |
| 1. Validation (core) | `FieldError`, `Rule`, built-in rules (required, length, pattern, email, phone, password strength, sameAs, date/time + minAge), value types, JSON codec + custom rule registry | Unit tests incl. JSON round-trip and unknown-rule handling | Done |
| 2. Config (core) | Identifier kinds, field specs (incl. parse/normalize step before rules), sign-up steps (1 in v1), endpoint specs + mappers, 3–4 presets | Last three client projects expressible as preset + small overrides | Done |
| 3. Flow machine (core) | `AuthStep`, `OtpPurpose`, events, transitions, `AuthTransport` | Transition tests for sign-in, sign-up, OTP, reset, back, resend | Done |
| 4. Testing package | `authopia_testing`: recording fake transport, pairwise generator, scenario runner | Pairwise matrix runs in CI | Done |
| 5. Flutter layer | `ChangeNotifier` controllers (Riverpod until 0.1.x), controllers/focus, `FieldViewState`, `AuthSkin`, `AuthFlow`, builder API, overrides | Widget tests pass with a test skin | Done |
| 6. Ship 0.1.0 (GitHub) | Example app (`material_ui` skin + demo backend), dartdoc, CHANGELOGs, `pana`, lockstep semver tooling, release workflow, install check | dartdoc 0 warnings; core pana 160/160; release + install checks pass; tag `v0.1.0` | Done (tag on push) |
| Later | pub.dev publishing (RELEASING.md checklist), multi-step sign-up, `material_ui`/`cupertino_ui` skin packages, Mason brick, maybe a standalone validation package for non-auth forms | | |

Update the Status column when a phase lands.
