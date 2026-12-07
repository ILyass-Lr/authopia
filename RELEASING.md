# Releasing

Authopia is released from GitHub (not pub.dev yet). Apps install it as a git
dependency pinned to a release tag.

## Versioning

**Semantic versioning, in lockstep.** The packages (`authopia_core`, `authopia`,
`authopia_dio`, `authopia_testing`) always share one version and one tag,
`v<version>`. They depend on each other by path inside the repository, so one
tag pins all of them consistently. `dart run tool/release.dart check` enforces
both rules, and CI runs it on every push.

While the version is `0.x`:

| Change | Bump | Example |
|---|---|---|
| Breaking | minor | 0.1.3 → 0.2.0 |
| Feature or fix, not breaking | patch | 0.1.3 → 0.1.4 |

From `1.0.0` on: breaking → major, feature → minor, fix → patch.

**What counts as breaking here:**
- Removing or renaming anything public, or changing a signature or a default
  that changes behavior.
- **Adding a subtype to a sealed class that apps switch on exhaustively**:
  `FieldError`, `AuthFailure`, `AuthStep`, `OtpPurpose`, `FieldViewState`, or
  a value to `AuthNotice`, `AuthAction`, `AuthLink`. A new case breaks every
  exhaustive `switch` in apps.
- Adding a method to `AuthSkin` or `AuthTransport` (apps implement them).
- Raising the minimum Dart or Flutter SDK.

New optional parameters, new presets, new rules (`Rule` subtypes are not meant
to be switched on by apps) and new standalone classes are not breaking.

## Making a release

1. While working, add entries under `## Unreleased` at the top of each
   affected package's `CHANGELOG.md`.
2. Bump every package, and turn each `## Unreleased` into the new version:

   ```bash
   dart run tool/release.dart bump 0.2.0
   ```

   Packages with no `Unreleased` entry get "No changes; released with the
   other Authopia packages."
3. Run the checks (see CLAUDE.md), plus:

   ```bash
   dart run tool/release.dart check --tag v0.2.0
   ```

4. Commit, tag and push:

   ```bash
   git commit -am "Release v0.2.0"
   git tag -a v0.2.0 -m "Authopia 0.2.0"
   git push origin main v0.2.0
   ```

Pushing the tag runs `.github/workflows/release.yaml`, which:
- runs the full CI
- checks that the tag matches the package versions
- checks that the packages install from git at the tag (`tool/install_check.dart`)
- publishes a GitHub Release whose notes come from the changelogs.

A tag with a pre-release suffix (`v0.2.0-beta.1`) becomes a GitHub
pre-release.

## How apps install a release

```yaml
dependencies:
  authopia:
    git:
      url: https://github.com/<you>/authopia.git
      path: packages/authopia
      ref: v0.1.0
```

`authopia_core` comes along from the same tag. Add `authopia_dio` or
`authopia_testing` the same way with their own `path:`, at the same `ref:`.
To upgrade, change `ref:` and run `flutter pub upgrade authopia`.

## Moving to pub.dev later

1. Choose the final name (renaming after apps adopt it breaks every import).
2. In each pubspec:
   - replace `path: ../authopia_core` (and `../authopia_testing`) by version
     constraints (`authopia_core: ^0.x.0`)
   - remove `publish_to: none`.

   Update the sibling check in `tool/release.dart` to require version
   constraints instead of paths.
3. Replace `OWNER` with the real repository.
4. Run `dart pub global run pana --no-warning .` in each package.
   `authopia_core` already scores 160/160. The other three can only be
   scored once `authopia_core` is on pub.dev: with path siblings, pana cannot
   resolve them.
5. Publish in dependency order with `dart pub publish`: `authopia_core`,
   then `authopia`, `authopia_dio` and `authopia_testing`.
