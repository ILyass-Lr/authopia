part of 'rule.dart';

/// Returns the current time. Rules that depend on "now" take one so tests
/// can pin the date.
typedef Clock = DateTime Function();

/// Fails with [InvalidDate] unless the value is a real calendar date in the
/// form `YYYY-MM-DD`.
///
/// Date fields store this fixed format whatever the user sees or types;
/// turning localized input into it is the field's job, before rules run.
final class const DateRule() extends Rule {
  /// Creates a `date` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || isoKindOf(value) == IsoKind.date
      ? null
      : const InvalidDate();
}

/// Fails with [InvalidTime] unless the value is a 24-hour time in the form
/// `HH:MM`.
final class const TimeRule() extends Rule {
  /// Creates a `time` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || isoKindOf(value) == IsoKind.time
      ? null
      : const InvalidTime();
}

/// Fails with [InvalidDateTime] unless the value is a local date and time
/// in the form `YYYY-MM-DDTHH:MM`.
final class const DateTimeRule() extends Rule {
  /// Creates a `dateTime` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) =>
      value.isEmpty || isoKindOf(value) == IsoKind.dateTime
      ? null
      : const InvalidDateTime();
}

/// Fails with [TooEarly] when the value is before [bound].
///
/// Works for dates, times and date-times; [bound] must have the same shape
/// as the values it guards. Values of another shape pass, so pair this rule
/// with [DateRule], [TimeRule] or [DateTimeRule].
final class const Earliest(
  /// The earliest accepted value, such as `1900-01-01`.
  final String bound,
) extends Rule {
  /// Creates an `earliest` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) {
    assert(isoKindOf(bound) != null, 'Invalid bound "$bound"');
    return _sameKind(value, bound) && value.compareTo(bound) < 0
        ? TooEarly(bound)
        : null;
  }
}

/// Fails with [TooLate] when the value is after [bound].
///
/// Works for dates, times and date-times; [bound] must have the same shape
/// as the values it guards. Values of another shape pass, so pair this rule
/// with [DateRule], [TimeRule] or [DateTimeRule].
final class const Latest(
  /// The latest accepted value, such as `2030-12-31`.
  final String bound,
) extends Rule {
  /// Creates a `latest` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) {
    assert(isoKindOf(bound) != null, 'Invalid bound "$bound"');
    return _sameKind(value, bound) && value.compareTo(bound) > 0
        ? TooLate(bound)
        : null;
  }
}

/// Fails with [DateInFuture] when a date is after today, or a date-time is
/// after the current minute, according to [clock].
///
/// Times and invalid values pass.
final class const NotInFuture({
  /// The source of "now". Not serialized: `RuleCodec` supplies its own.
  final Clock clock = DateTime.now,
}) extends Rule {
  /// Creates a `notInFuture` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) {
    final now = switch (isoKindOf(value)) {
      IsoKind.date => isoDate(clock()),
      IsoKind.dateTime => isoDateTime(clock()),
      IsoKind.time || null => null,
    };
    return now != null && value.compareTo(now) > 0
        ? const DateInFuture()
        : null;
  }
}

/// Fails with [TooYoung] when a birth date is less than [years] years
/// before today, according to [clock].
///
/// Someone born on February 29 comes of age on March 1 in non-leap years.
/// Values that are not dates pass.
final class const MinAge(
  /// The minimum age in whole years.
  final int years, {

  /// The source of "now". Not serialized: `RuleCodec` supplies its own.
  final Clock clock = DateTime.now,
}) extends Rule {
  /// Creates a `minAge` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) {
    if (isoKindOf(value) != IsoKind.date) return null;
    final now = clock();
    final cutoff = isoDate(DateTime(now.year - years, now.month, now.day));
    return value.compareTo(cutoff) > 0 ? TooYoung(years) : null;
  }
}

/// Fails with [MustBeBefore] unless the value is strictly before the value
/// of [field] (both dates, both times or both date-times).
///
/// Passes when either value is empty or not of the same shape, since those
/// are the fields' own rules' job. Fails when the form has no field named
/// [field], so a typo cannot make the check pass silently.
final class const Before(
  /// The name of the field this value must precede.
  final String field,
) extends Rule {
  /// Creates a `before` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) {
    final order = _compareTo(value, form, field);
    return order != null && order >= 0 ? MustBeBefore(field) : null;
  }
}

/// Fails with [MustBeAfter] unless the value is strictly after the value of
/// [field] (both dates, both times or both date-times).
///
/// Passes when either value is empty or not of the same shape, since those
/// are the fields' own rules' job. Fails when the form has no field named
/// [field], so a typo cannot make the check pass silently.
final class const After(
  /// The name of the field this value must follow.
  final String field,
) extends Rule {
  /// Creates an `after` rule.
  this;

  @override
  FieldError? check(String value, FormSnapshot form) {
    final order = _compareTo(value, form, field);
    return order != null && order <= 0 ? MustBeAfter(field) : null;
  }
}

bool _sameKind(String a, String b) {
  final kind = isoKindOf(a);
  return kind != null && kind == isoKindOf(b);
}

/// [value] compared with the value of [field]; `0` (a failure for both
/// ordering rules) when the field is missing, `null` when there is nothing
/// to compare.
int? _compareTo(String value, FormSnapshot form, String field) {
  if (value.isEmpty) return null;
  final other = form[field];
  if (other == null) return 0;
  return _sameKind(value, other) ? value.compareTo(other) : null;
}
