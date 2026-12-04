import 'dart:convert';

import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

RuleRegistry _registry() =>
    RuleRegistry()..register('app:noDisposableEmail', (params) {
      final domains = switch (params['domains']) {
        final List<Object?> list => list.cast<String>(),
        _ => throw const FormatException('"domains" must be a list'),
      };
      return (value, form) => domains.any(value.endsWith)
          ? const AppError('app:disposableEmail')
          : null;
    });

void main() {
  group('round trip', () {
    final codec = RuleCodec(registry: _registry());
    final rules = <Rule>[
      const RequiredRule(),
      const MinLength(8),
      const MaxLength(50),
      const MatchesPattern('zip', '[0-9]{5}'),
      const MatchesPattern('code', '[a-z]+', caseSensitive: false),
      const EmailRule(),
      const PhoneRule(),
      const PhoneRule(defaultRegion: 'MA'),
      const HasDigit(),
      const HasUppercase(),
      const HasLowercase(),
      const HasSymbol(),
      const SameAs('password'),
      const MustBeTrueRule(),
      const DateRule(),
      const TimeRule(),
      const DateTimeRule(),
      const Earliest('1900-01-01'),
      const Latest('18:00'),
      const NotInFuture(),
      const MinAge(18),
      const Before('end'),
      const After('start'),
      codec.registry.create('app:noDisposableEmail', {
        'domains': ['mailinator.com'],
      }),
    ];

    test('every rule survives encode and decode through a JSON string', () {
      final json = jsonEncode(codec.encode(rules));
      final decoded = codec.decode(jsonDecode(json) as Map<String, Object?>);
      expect(decoded, rules);
    });

    test('decoded app rules still check', () {
      final [rule] = codec.decode({
        'version': 1,
        'rules': [
          {
            'id': 'app:noDisposableEmail',
            'domains': ['mailinator.com'],
          },
        ],
      });
      expect(
        rule.check('a@mailinator.com', FormSnapshot.empty),
        const AppError('app:disposableEmail'),
      );
      expect(rule.check('a@acme.ma', FormSnapshot.empty), isNull);
    });

    test('encode writes the schema version and compact params', () {
      expect(codec.encode(const [MinLength(8), PhoneRule()]), {
        'version': 1,
        'rules': [
          {'id': 'minLength', 'min': 8},
          {'id': 'phone'},
        ],
      });
    });
  });

  test('decoded phone rules use the codec parser', () {
    final codec = RuleCodec(phoneParser: const _RejectEverything());
    final [rule] = codec.decode({
      'version': 1,
      'rules': [
        {'id': 'phone', 'defaultRegion': 'MA'},
      ],
    });
    expect(rule.check('0612345678', FormSnapshot.empty), const InvalidPhone());
  });

  test('decoded clock rules use the codec clock', () {
    final codec = RuleCodec(clock: () => DateTime(2026, 12, 4));
    final [notInFuture, minAge] = codec.decode({
      'version': 1,
      'rules': [
        {'id': 'notInFuture'},
        {'id': 'minAge', 'years': 18},
      ],
    });
    expect(
      notInFuture.check('2026-12-05', FormSnapshot.empty),
      const DateInFuture(),
    );
    expect(minAge.check('2008-12-05', FormSnapshot.empty), const TooYoung(18));
  });

  test('custom rules cannot be encoded', () {
    expect(
      () => RuleCodec().encode([Custom((_, _) => null)]),
      throwsUnsupportedError,
    );
  });

  group('unknown ids', () {
    const json = {
      'version': 1,
      'rules': [
        {'id': 'required'},
        {'id': 'app:fromTheFuture'},
      ],
    };

    test('fail closed under the fail policy', () {
      final codec = RuleCodec(unknownRulePolicy: UnknownRulePolicy.fail);
      expect(
        () => codec.decode(json),
        throwsA(
          isA<UnknownRuleException>().having(
            (e) => e.id,
            'id',
            'app:fromTheFuture',
          ),
        ),
      );
    });

    test('are dropped under the skip policy', () {
      final codec = RuleCodec(unknownRulePolicy: UnknownRulePolicy.skip);
      expect(codec.decode(json), const [RequiredRule()]);
    });

    test('the default policy fails when asserts are on', () {
      expect(UnknownRulePolicy.forCurrentMode, UnknownRulePolicy.fail);
      expect(RuleCodec().unknownRulePolicy, UnknownRulePolicy.fail);
    });
  });

  group('schema version', () {
    test('newer versions are rejected', () {
      expect(
        () => RuleCodec().decode({'version': 2, 'rules': <Object?>[]}),
        throwsA(isA<UnsupportedSchemaVersionException>()),
      );
    });

    test('a missing version is malformed', () {
      expect(
        () => RuleCodec().decode({'rules': <Object?>[]}),
        throwsFormatException,
      );
    });
  });

  group('malformed rules', () {
    final codec = RuleCodec(
      registry: _registry(),
      unknownRulePolicy: UnknownRulePolicy.skip,
    );

    Object? decode(Object? rule) => codec.decodeRule(rule);

    for (final (name, rule) in [
      ('not an object', 'required'),
      ('no id', {'min': 8}),
      ('missing param', {'id': 'minLength'}),
      ('wrong param type', {'id': 'minLength', 'min': '8'}),
      ('bad optional type', {'id': 'phone', 'defaultRegion': 212}),
      (
        'bad pattern flag',
        {'id': 'pattern', 'name': 'a', 'pattern': 'a', 'caseSensitive': 'no'},
      ),
      ('invalid date bound', {'id': 'earliest', 'bound': '2026-02-30'}),
      ('missing years', {'id': 'minAge'}),
      ('invalid regex', {'id': 'pattern', 'name': 'a', 'pattern': '('}),
      ('app factory rejects params', {'id': 'app:noDisposableEmail'}),
    ]) {
      test('$name throws even under skip', () {
        expect(() => decode(rule), throwsFormatException);
      });
    }
  });

  group('registry', () {
    test('rejects ids without a namespace', () {
      expect(
        () => RuleRegistry().register(
          'minLength',
          (_) =>
              (_, _) => null,
        ),
        throwsArgumentError,
      );
      expect(
        () => RuleRegistry().register(
          'noDisposable',
          (_) =>
              (_, _) => null,
        ),
        throwsArgumentError,
      );
    });

    test('rejects duplicates', () {
      expect(
        () => _registry().register(
          'app:noDisposableEmail',
          (_) =>
              (_, _) => null,
        ),
        throwsArgumentError,
      );
    });

    test('create rejects unregistered ids', () {
      expect(() => RuleRegistry().create('app:nope'), throwsArgumentError);
    });
  });
}

final class const _RejectEverything() implements PhoneParser {
  @override
  PhoneNumber? parse(String input, {String? defaultRegion}) => null;
}
