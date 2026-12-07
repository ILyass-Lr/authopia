# Authopia example

A complete app on the email-password preset:

- `lib/src/demo_config.dart`: the config an app writes (preset, extra
  sign-up fields, endpoint mapping, error mapping).
- `lib/src/material_skin.dart`: an `AuthSkin` built with `material_ui`,
  holding every label and message.
- `lib/src/demo_backend.dart`: an in-memory `AuthTransport` that behaves like
  a REST API, so the app runs with no server.

```bash
flutter run
```

Sign in with `demo@example.com` / `Str0ng!pass`, or create an account. Every
code is `123456`.
