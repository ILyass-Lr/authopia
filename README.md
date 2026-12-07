# Authopia

Headless, configurable auth flows for Flutter: sign in, sign up, OTP and
password reset, driven by composable validation rules.

> Status: early development. Not published yet.

## Packages

| Package | What it is |
|---|---|
| [`authopia_core`](packages/authopia_core) | Pure Dart. Validation rules and errors, flow configuration, the flow state machine. |
| [`authopia`](packages/authopia) | Flutter. Riverpod view models and headless widgets. You bring the visuals through an `AuthSkin`. |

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
```

Requires Dart 3.14+ (Flutter 3.50+). The code uses primary constructors,
sealed classes and dot shorthands.
