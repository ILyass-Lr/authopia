# authopia_testing

Test kit for [Authopia](../../README.md) auth flows. No widgets, no network.

- `RecordingTransport`: a scripted fake `AuthTransport` that records every
  call.
- `Scenario`: a list of user actions, each with the replies to give and the
  step and endpoint calls to expect.
- `pairwise` and `authMatrix()`: about 20 configs that cover every pair of
  auth options, each run through the standard journeys.

```dart
await Scenario('sign in', [
  .new(.submit({'email': 'a@b.co', 'password': 'secret'}),
      replies: [Reply(.signIn, body: {'token': 't'})],
      calls: [.signIn], expect: .authenticated),
]).run(myConfig);
```

## Install

Released from GitHub (not on pub.dev yet). Pin a release tag and replace
`OWNER`:

```yaml
dev_dependencies:
  authopia_testing:
    git:
      url: https://github.com/<you>/authopia.git
      path: packages/authopia_testing
      ref: v0.1.0
```

Requires Dart 3.14+. See [RELEASING.md](../../RELEASING.md) for versioning.
