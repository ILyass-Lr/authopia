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

> Status: early development. Not published yet.
