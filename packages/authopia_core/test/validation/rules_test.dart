import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

FieldError? _check(Rule rule, String value, [Map<String, String>? form]) =>
    rule.check(value, FormSnapshot(form ?? const {}));

void main() {
  group('empty values', () {
    const optional = <Rule>[
      MinLength(3),
      MaxLength(3),
      MatchesPattern('zip', '[0-9]{5}'),
      EmailRule(),
      PhoneRule(defaultRegion: 'MA'),
      HasDigit(),
      HasUppercase(),
      HasLowercase(),
      HasSymbol(),
      SameAs('password'),
    ];

    for (final rule in optional) {
      test('${rule.id} passes an empty value', () {
        expect(_check(rule, '', {'password': 'x'}), isNull);
      });
    }

    test('required and mustBeTrue reject an empty value', () {
      expect(_check(const RequiredRule(), ''), const Required());
      expect(_check(const MustBeTrueRule(), ''), const MustBeTrue());
    });
  });

  test('required rejects whitespace and accepts text', () {
    expect(_check(const RequiredRule(), '  \n'), const Required());
    expect(_check(const RequiredRule(), ' a '), isNull);
  });

  test('length rules count code points', () {
    expect(_check(const MinLength(3), 'ab'), const TooShort(3));
    expect(_check(const MinLength(3), 'abc'), isNull);
    expect(_check(const MaxLength(3), 'abcd'), const TooLong(3));
    expect(_check(const MaxLength(3), 'abc'), isNull);
    // One emoji is two UTF-16 units but one character.
    expect(_check(const MaxLength(1), '😀'), isNull);
  });

  group('pattern', () {
    test('matches the whole value', () {
      const zip = MatchesPattern('zip', '[0-9]{5}');
      expect(_check(zip, '12345'), isNull);
      expect(_check(zip, 'x12345'), const PatternMismatch('zip'));
      expect(_check(zip, '123456'), const PatternMismatch('zip'));
    });

    test('anchoring wraps alternations', () {
      const ab = MatchesPattern('ab', 'a|b');
      expect(_check(ab, 'a'), isNull);
      expect(_check(ab, 'ax'), const PatternMismatch('ab'));
    });

    test('respects caseSensitive', () {
      expect(
        _check(const MatchesPattern('abc', 'abc'), 'ABC'),
        const PatternMismatch('abc'),
      );
      expect(
        _check(const MatchesPattern('abc', 'abc', caseSensitive: false), 'ABC'),
        isNull,
      );
    });
  });

  test('email', () {
    expect(_check(const EmailRule(), 'a@b.co'), isNull);
    expect(_check(const EmailRule(), 'a@b'), const InvalidEmail());
  });

  test('phone uses the default region', () {
    expect(_check(const PhoneRule(defaultRegion: 'MA'), '0612345678'), isNull);
    expect(_check(const PhoneRule(), '0612345678'), const InvalidPhone());
    expect(_check(const PhoneRule(), '+212612345678'), isNull);
  });

  test('phone uses the injected parser', () {
    const rule = PhoneRule(parser: _AcceptEverything());
    expect(_check(rule, 'anything'), isNull);
  });

  test('password character classes', () {
    expect(_check(const HasDigit(), 'abc'), const MissingDigit());
    expect(_check(const HasDigit(), 'ab1'), isNull);
    expect(_check(const HasUppercase(), 'abc'), const MissingUppercase());
    expect(_check(const HasUppercase(), 'Ébc'), isNull);
    expect(_check(const HasLowercase(), 'ABC'), const MissingLowercase());
    expect(_check(const HasLowercase(), 'ABé'), isNull);
    expect(_check(const HasSymbol(), 'Ab1 x'), const MissingSymbol());
    expect(_check(const HasSymbol(), 'Ab1!'), isNull);
  });

  group('sameAs', () {
    const rule = SameAs('password');

    test('compares against the other field', () {
      expect(_check(rule, 'secret', {'password': 'secret'}), isNull);
      expect(
        _check(rule, 'secreT', {'password': 'secret'}),
        const MustMatch('password'),
      );
    });

    test('fails when the other field is missing', () {
      expect(
        _check(rule, 'secret', {'pasword': 'secret'}),
        const MustMatch('password'),
      );
    });
  });

  test('mustBeTrue accepts only "true"', () {
    expect(_check(const MustBeTrueRule(), 'true'), isNull);
    expect(_check(const MustBeTrueRule(), 'false'), const MustBeTrue());
  });

  test('custom and app rules see every value, including empty', () {
    final seen = <String>[];
    FieldError? record(String value, FormSnapshot form) {
      seen.add(value);
      return null;
    }

    _check(Custom(record), '');
    _check(AppRule('app:x', const {}, record), '');
    expect(seen, ['', '']);
  });

  test('app rule ids must be namespaced', () {
    expect(
      () => AppRule('minLength', const {}, (_, _) => null),
      throwsA(isA<AssertionError>()),
    );
  });

  test('dot shorthands build rules', () {
    const List<Rule> rules = [.required(), .maxLength(50), .sameAs('a')];
    expect(rules, const [RequiredRule(), MaxLength(50), SameAs('a')]);
  });

  test('rules compare by value', () {
    expect(const MinLength(8), const MinLength(8));
    expect(const MinLength(8), isNot(const MinLength(9)));
    expect(const MinLength(8), isNot(const MaxLength(8)));
    expect(const MinLength(8).hashCode, const MinLength(8).hashCode);
    expect(
      const PhoneRule(defaultRegion: 'MA'),
      isNot(const PhoneRule(defaultRegion: 'MA', parser: _AcceptEverything())),
    );
  });

  group('rule lists', () {
    final rules = [...Rule.strongPassword];

    test('firstError returns the first failure in order', () {
      expect(rules.firstError('ab'), const TooShort(8));
      expect(rules.firstError('abcdefgh'), const MissingDigit());
      expect(rules.firstError('Abcdefg1!'), isNull);
    });

    test('allErrors returns every failure in order', () {
      expect(rules.allErrors('abc'), const [
        TooShort(8),
        MissingDigit(),
        MissingUppercase(),
        MissingSymbol(),
      ]);
      expect(rules.allErrors('Abcdefg1!'), isEmpty);
    });

    test('cross-field rules read the snapshot', () {
      const confirm = [RequiredRule(), SameAs('password')];
      const form = FormSnapshot({'password': 'a', 'confirm': 'b'});
      expect(confirm.firstError('b', form), const MustMatch('password'));
      expect(confirm.firstError('', form), const Required());
    });
  });
}

final class const _AcceptEverything() implements PhoneParser {
  @override
  PhoneNumber? parse(String input, {String? defaultRegion}) =>
      PhoneNumber.tryParseE164('+10000000000');
}
