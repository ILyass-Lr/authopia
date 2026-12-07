/// A clock tests move by hand. Pass [call] as an `AuthMachine` clock to
/// make resend cooldowns deterministic.
final class TestClock({DateTime? start}) {
  /// Creates a clock at [start] (2026-01-01 by default).
  this;

  /// The current time.
  DateTime now = start ?? DateTime(2026);

  /// Returns [now]. Matches the `Clock` typedef.
  DateTime call() => now;

  /// Moves [now] forward by [duration].
  void advance(Duration duration) => now = now.add(duration);
}
