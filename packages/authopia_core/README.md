# authopia_core

Pure Dart core of [Authopia](../../README.md): composable validation rules,
auth flow configuration and the auth flow state machine. It has no Flutter
dependency, so it can also be used to share validation rules with a Dart
backend.

## Install

Released from GitHub (not on pub.dev yet). Pin a release tag and replace
`OWNER`:

```yaml
dependencies:
  authopia_core:
    git:
      url: https://github.com/<you>/authopia.git
      path: packages/authopia_core
      ref: v0.1.0
```

Requires Dart 3.14+. See [RELEASING.md](../../RELEASING.md) for versioning.
