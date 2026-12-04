import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

// Pinned "now": 2026-12-04 10:30 local time.
DateTime _now() => DateTime(2026, 12, 4, 10, 30);

FieldError? _check(Rule rule, String value, [Map<String, String>? form]) =>
    rule.check(value, FormSnapshot(form ?? const {}));

void main() {
  group('shape rules', () {
    test('date accepts real calendar dates only', () {
      for (final valid in ['2026-12-04', '2024-02-29', '0001-01-01']) {
        expect(_check(const DateRule(), valid), isNull, reason: valid);
      }
      for (final invalid in [
        '2026-02-30',
        '2025-02-29',
        '2026-13-01',
        '2026-00-10',
        '2026-1-4',
        '04/12/2026',
        '2026-12-04T10:30',
        '10:30',
        '٢٠٢٦-١٢-٠٤',
      ]) {
        expect(
          _check(const DateRule(), invalid),
          const InvalidDate(),
          reason: invalid,
        );
      }
    });

    test('time accepts 24-hour HH:MM only', () {
      for (final valid in ['00:00', '09:05', '23:59']) {
        expect(_check(const TimeRule(), valid), isNull, reason: valid);
      }
      for (final invalid in ['24:00', '9:05', '12:60', '10:30:00', '10h30']) {
        expect(
          _check(const TimeRule(), invalid),
          const InvalidTime(),
          reason: invalid,
        );
      }
    });

    test('dateTime accepts YYYY-MM-DDTHH:MM only', () {
      expect(_check(const DateTimeRule(), '2026-12-04T10:30'), isNull);
      for (final invalid in [
        '2026-12-04',
        '2026-12-04 10:30',
        '2026-02-30T10:30',
        '2026-12-04T24:00',
        '2026-12-04T10:30Z',
      ]) {
        expect(
          _check(const DateTimeRule(), invalid),
          const InvalidDateTime(),
          reason: invalid,
        );
      }
    });
  });

  group('bounds', () {
    test('earliest and latest are inclusive', () {
      const earliest = Earliest('1900-01-01');
      expect(_check(earliest, '1900-01-01'), isNull);
      expect(_check(earliest, '1899-12-31'), const TooEarly('1900-01-01'));

      const latest = Latest('18:00');
      expect(_check(latest, '18:00'), isNull);
      expect(_check(latest, '18:01'), const TooLate('18:00'));
    });

    test('values of another shape pass (the shape rule reports them)', () {
      expect(_check(const Earliest('1900-01-01'), '10:30'), isNull);
      expect(_check(const Earliest('1900-01-01'), 'garbage'), isNull);
    });

    test('an invalid bound is a programming error', () {
      expect(
        () => _check(const Earliest('1900-1-1'), '2000-01-01'),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('notInFuture', () {
    const rule = NotInFuture(clock: _now);

    test('dates compare against today', () {
      expect(_check(rule, '2026-12-04'), isNull);
      expect(_check(rule, '2026-12-05'), const DateInFuture());
    });

    test('date-times compare against the current minute', () {
      expect(_check(rule, '2026-12-04T10:30'), isNull);
      expect(_check(rule, '2026-12-04T10:31'), const DateInFuture());
    });

    test('times pass', () {
      expect(_check(rule, '23:59'), isNull);
    });
  });

  group('minAge', () {
    const rule = MinAge(18, clock: _now);

    test('comes of age on the birthday', () {
      expect(_check(rule, '2008-12-04'), isNull);
      expect(_check(rule, '2008-12-05'), const TooYoung(18));
      expect(_check(rule, '1990-06-15'), isNull);
    });

    test('a February 29 birthday comes of age on March 1', () {
      DateTime march1() => DateTime(2026, 3);
      DateTime feb28() => DateTime(2026, 2, 28);
      expect(_check(MinAge(18, clock: march1), '2008-02-29'), isNull);
      expect(
        _check(MinAge(18, clock: feb28), '2008-02-29'),
        const TooYoung(18),
      );
    });

    test('non-dates pass', () {
      expect(_check(rule, 'garbage'), isNull);
    });
  });

  group('before and after', () {
    const before = Before('end');
    const after = After('start');

    test('compare strictly against the other field', () {
      expect(_check(before, '2026-01-01', {'end': '2026-01-02'}), isNull);
      expect(
        _check(before, '2026-01-02', {'end': '2026-01-02'}),
        const MustBeBefore('end'),
      );
      expect(_check(after, '18:00', {'start': '09:00'}), isNull);
      expect(
        _check(after, '09:00', {'start': '09:00'}),
        const MustBeAfter('start'),
      );
    });

    test('pass when either side is empty or of another shape', () {
      expect(_check(before, '', {'end': '2026-01-01'}), isNull);
      expect(_check(before, '2026-01-02', {'end': ''}), isNull);
      expect(_check(before, '2026-01-02', {'end': '09:00'}), isNull);
    });

    test('fail when the other field is missing', () {
      expect(
        _check(before, '2026-01-01', {'ned': '2026-01-02'}),
        const MustBeBefore('end'),
      );
    });
  });

  test('every date rule passes an empty value', () {
    const rules = <Rule>[
      .date(),
      .time(),
      .dateTime(),
      .earliest('1900-01-01'),
      .latest('2030-12-31'),
      .notInFuture(clock: _now),
      .minAge(18, clock: _now),
      .before('end'),
      .after('start'),
    ];
    for (final rule in rules) {
      expect(_check(rule, '', {'end': 'x', 'start': 'x'}), isNull);
    }
  });

  test('a date-of-birth field reports the first problem', () {
    const dob = <Rule>[
      .required(),
      .date(),
      .notInFuture(clock: _now),
      .minAge(18, clock: _now),
    ];
    expect(dob.firstError(''), const Required());
    expect(dob.firstError('2026-02-30'), const InvalidDate());
    expect(dob.firstError('2027-01-01'), const DateInFuture());
    expect(dob.firstError('2010-01-01'), const TooYoung(18));
    expect(dob.firstError('1990-01-01'), isNull);
  });

  test('clock rules compare by value including the clock', () {
    expect(const MinAge(18), const MinAge(18));
    expect(const MinAge(18), isNot(const MinAge(18, clock: _now)));
  });
}
