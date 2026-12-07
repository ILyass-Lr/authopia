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

> Status: early development. Not published yet.
