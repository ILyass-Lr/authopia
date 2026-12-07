# authopia_dio

Runs [Authopia](../../README.md)'s auth calls through your app's own `Dio`
instance, so its interceptors (logging, headers, certificate pinning,
retries) and options (timeouts, proxy) apply to sign-in, sign-up and reset
too.

```dart
final machine = AuthMachine(
  config: config,
  transport: DioAuthTransport(dio),
);
```

## Install

Released from GitHub (not on pub.dev yet). Pin a release tag and replace
`OWNER`:

```yaml
dependencies:
  authopia_dio:
    git:
      url: https://github.com/<you>/authopia.git
      path: packages/authopia_dio
      ref: v0.1.0
```

Requires Dart 3.14+. See [RELEASING.md](../../RELEASING.md) for versioning.
