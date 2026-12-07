# authopia

Headless, configurable auth flows for Flutter: sign in, sign up, OTP and
password reset. Authopia handles state, validation and flow navigation; your
app supplies the visuals through an `AuthSkin`, so it works with Material,
Cupertino or your own design system.

## Install

Released from GitHub (not on pub.dev yet). Pin a release tag and replace
`OWNER`:

```yaml
dependencies:
  authopia:
    git:
      url: https://github.com/<you>/authopia.git
      path: packages/authopia
      ref: v0.1.0
```

Requires Dart 3.14+. See [RELEASING.md](../../RELEASING.md) for versioning.
