## 0.1.2 - 2026-12-07

- No changes; released with the other Authopia packages.

## 0.1.1 - 2026-12-07

- Fix the repository and issue tracker URLs (released with a
  placeholder in 0.1.0).

## 0.1.0 - 2026-12-07

First release.

- `RecordingTransport`: a scripted fake that records every call.
- `Scenario`: user actions, scripted replies, and the step and exact calls
  each must lead to; fails with a readable `ScenarioFailure` under any test
  framework.
- `TestClock` for deterministic resend cooldowns.
- `pairwise` generator and the auth matrix (22 cases over 7 axes), each run
  through `journeys`; `exhaustiveAuthMatrix()` for all 640 valid
  combinations.
