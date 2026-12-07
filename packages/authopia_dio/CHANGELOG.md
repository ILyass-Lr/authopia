## 0.1.2 - 2026-12-07

- No changes; released with the other Authopia packages.

## 0.1.1 - 2026-12-07

- Fix the repository and issue tracker URLs (released with a
  placeholder in 0.1.0).

## 0.1.0 - 2026-12-07

First release.

- `DioAuthTransport`: runs the auth calls through the app's own `Dio`
  instance, with its interceptors and options. Every status comes back as a
  response; only "no response" throws.
- Cancels the Dio request (through a `CancelToken`) when the flow abandons
  the call.
