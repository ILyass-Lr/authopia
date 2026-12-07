# Authopia

Headless, configurable auth flows for Flutter: sign in, sign up, OTP
verification and password reset.

You declare a config (identifier, fields, validation rules, endpoints) and
provide a skin (your widgets). Authopia handles validation, flow navigation,
OTP purposes, resend cooldowns and request cancellation.

> **0.1.0**, released from GitHub; not on pub.dev yet. See
> [RELEASING.md](RELEASING.md) for versioning.

## Install

Pin a release tag (replace `OWNER`):

```yaml
dependencies:
  authopia:
    git:
      url: https://github.com/<you>/authopia.git
      path: packages/authopia
      ref: v0.1.0
```

`authopia_core` comes along automatically. Add `authopia_dio` or
`authopia_testing` the same way, with their own `path:` and the same `ref:`.
Requires Dart 3.14+ (Flutter 3.50+).

## Quick start

```dart
final config = AuthConfig<SessionDto>.emailPassword(
  endpoints: AuthEndpoints(
    baseUrl: Uri.parse('https://api.example.com'),
    signIn: .post('/auth/login',
        body: (r) => LoginDto(r.identifier.value, r.password).toJson(),
        parse: SessionDto.fromJson),
    signUp: .post('/auth/register', body: (r) => RegisterDto.from(r).toJson()),
    verifySignUp: .post('/auth/verify',
        body: (r) => {'email': r.target, 'code': r.code},
        parse: SessionDto.fromJson),
    requestReset: .post('/auth/forgot', body: (r) => {'email': r.identifier.value}),
    resetPassword: .post('/auth/reset', body: (r) => {...}),
    failure: (call, response) => ..., // your API's error codes
  ),
  extraSignUpFields: [
    .text('firstName', purpose: .givenName, rules: [.required()]),
    .date('birthDate', rules: [.required(), .minAge(18)]),
  ],
);

AuthFlow<SessionDto>(
  config: config,
  skin: MySkin(),          // implements AuthSkin with your widgets
  onAuthenticated: (session) => goHome(session),
)
```

The constructor checks the config: a missing endpoint, a rule naming a field
that doesn't exist, or a code channel nothing can receive throws an
`AuthConfigException` listing every problem.

Change one field's rules for part of the app without touching the config:

```dart
ProviderScope(
  overrides: [
    fieldRulesProvider((form: .signUp, field: 'password'))
        .overrideWithValue([.minLength(12), .hasDigit(), .hasSymbol()]),
  ],
  child: AuthFlow(config: config, skin: MySkin()),
)
```

## Packages

| Package | What it is |
|---|---|
| [`authopia_core`](packages/authopia_core) | Pure Dart: validation rules and error codes, the checked config, the flow machine, `HttpAuthTransport`. |
| [`authopia`](packages/authopia) | Flutter: `AuthFlow`, `AuthScope`, form builders, Riverpod view models. Never depends on Material or Cupertino. |
| [`authopia_dio`](packages/authopia_dio) | `DioAuthTransport`: auth calls through your app's own `Dio`. |
| [`authopia_testing`](packages/authopia_testing) | `RecordingTransport`, `Scenario`, and the pairwise config matrix. |

## Example

A complete app with a Material skin over an in-memory demo backend
(`demo@example.com` / `Str0ng!pass`, every code `123456`):

```bash
cd packages/authopia/example
flutter run
```

## Development

This repo is a [pub workspace](https://dart.dev/tools/pub/workspaces). Run
everything from the root unless noted.

```bash
flutter pub get
dart format .
dart analyze --fatal-infos
(cd packages/authopia_core && dart test)
(cd packages/authopia_dio && dart test)
(cd packages/authopia_testing && dart test)
(cd packages/authopia && flutter test)
(cd packages/authopia/example && flutter test)
dart run tool/release.dart check
dart run tool/install_check.dart   # installs HEAD as a git dependency
```

After changing a Riverpod provider in `authopia`, regenerate with
`(cd packages/authopia && dart run build_runner build)`.
