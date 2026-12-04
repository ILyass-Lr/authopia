import 'dart:developer' as developer;

import '../internal/iso_temporal.dart';
import '../internal/rule_id.dart';
import '../phone/phone_parser.dart';
import 'rule.dart';

/// Builds the check for an app rule from its JSON parameters.
///
/// Throw a [FormatException] if [params] are malformed.
typedef AppRuleFactory = RuleCheck Function(Map<String, Object?> params);

/// The app-defined rules a [RuleCodec] can decode.
///
/// Ids must be namespaced (`app:noDisposableEmail`), which keeps them apart
/// from built-in ids:
///
/// ```dart
/// final registry = RuleRegistry()
///   ..register('app:noDisposableEmail', (params) {
///     final domains = (params['domains']! as List).cast<String>();
///     return (value, form) => domains.any(value.endsWith)
///         ? const AppError('app:disposableEmail')
///         : null;
///   });
/// ```
final class RuleRegistry {
  final Map<String, AppRuleFactory> _factories = {};

  /// Registers [factory] under [id].
  ///
  /// Throws an [ArgumentError] if [id] is not namespaced or is already
  /// registered.
  void register(String id, AppRuleFactory factory) {
    if (!namespacedRuleId.hasMatch(id)) {
      throw ArgumentError.value(
        id,
        'id',
        'App rule ids are namespaced, such as "app:name"',
      );
    }
    if (_factories.containsKey(id)) {
      throw ArgumentError.value(id, 'id', 'Already registered');
    }
    _factories[id] = factory;
  }

  /// Whether a rule is registered under [id].
  bool contains(String id) => _factories.containsKey(id);

  /// Builds the rule registered under [id] with [params].
  ///
  /// Throws an [ArgumentError] if nothing is registered under [id], and
  /// whatever the factory throws for malformed [params].
  AppRule create(String id, [Map<String, Object?> params = const {}]) {
    final factory = _factories[id];
    if (factory == null) {
      throw ArgumentError.value(id, 'id', 'No rule registered under this id');
    }
    return AppRule(id, params, factory(params));
  }
}

/// What [RuleCodec] does with a rule id it does not know.
enum UnknownRulePolicy {
  /// Throw an [UnknownRuleException]. Catches typos and missing
  /// registrations during development.
  fail,

  /// Log the id and drop the rule, so an older app keeps working when
  /// remote config adds a rule it does not know yet.
  skip;

  /// [fail] when assertions are enabled (debug builds and tests), [skip]
  /// otherwise.
  static UnknownRulePolicy get forCurrentMode {
    var assertsEnabled = false;
    assert(assertsEnabled = true, 'Only runs when assertions are enabled');
    return assertsEnabled ? fail : skip;
  }
}

/// Thrown when decoding meets a rule id that is neither built in nor
/// registered, under [UnknownRulePolicy.fail].
final class UnknownRuleException(
  /// The unknown id.
  final String id,
) implements Exception {
  /// Creates the exception for [id].
  this;

  @override
  String toString() =>
      'UnknownRuleException: no rule "$id" is built in or registered. '
      'Register app rules on the RuleRegistry passed to RuleCodec.';
}

/// Thrown when a rule list declares a schema version this package cannot
/// read.
final class UnsupportedSchemaVersionException(
  /// The version found in the JSON.
  final int version,
) implements Exception {
  /// Creates the exception for [version].
  this;

  @override
  String toString() =>
      'UnsupportedSchemaVersionException: rule schema version $version is '
      'not supported (supported: 1 to ${RuleCodec.schemaVersion}).';
}

const _builtInIds = {
  'required',
  'minLength',
  'maxLength',
  'pattern',
  'email',
  'phone',
  'hasDigit',
  'hasUppercase',
  'hasLowercase',
  'hasSymbol',
  'sameAs',
  'mustBeTrue',
  'date',
  'time',
  'dateTime',
  'earliest',
  'latest',
  'notInFuture',
  'minAge',
  'before',
  'after',
};

/// Converts rule lists to and from JSON, so rules can come from remote
/// config or a backend.
///
/// The format is versioned:
///
/// ```json
/// {
///   "version": 1,
///   "rules": [
///     {"id": "required"},
///     {"id": "minLength", "min": 8},
///     {"id": "app:noDisposableEmail", "domains": ["mailinator.com"]}
///   ]
/// }
/// ```
///
/// Malformed JSON (a missing or wrongly typed parameter, a bad regular
/// expression) always throws a [FormatException]. An unknown id follows
/// [unknownRulePolicy].
final class RuleCodec({
  RuleRegistry? registry,

  /// The parser given to decoded `phone` rules.
  final PhoneParser phoneParser = const DefaultPhoneParser(),

  /// The clock given to decoded `notInFuture` and `minAge` rules.
  final Clock clock = DateTime.now,
  UnknownRulePolicy? unknownRulePolicy,
}) {
  /// Creates a codec. [registry] defaults to an empty one and
  /// [unknownRulePolicy] to [UnknownRulePolicy.forCurrentMode].
  this;

  /// The newest schema version this codec reads, and the one it writes.
  static const int schemaVersion = 1;

  /// The app rules this codec can decode.
  final RuleRegistry registry = registry ?? RuleRegistry();

  /// What decoding does with an unknown rule id.
  final UnknownRulePolicy unknownRulePolicy =
      unknownRulePolicy ?? UnknownRulePolicy.forCurrentMode;

  /// Encodes [rules] as a versioned rule list.
  ///
  /// Throws [UnsupportedError] if [rules] contains a [Custom] rule.
  Map<String, Object?> encode(Iterable<Rule> rules) => {
    'version': schemaVersion,
    'rules': [for (final rule in rules) rule.toJson()],
  };

  /// Decodes a versioned rule list, as written by [encode].
  ///
  /// Throws an [UnsupportedSchemaVersionException] if the version is newer
  /// than [schemaVersion] (or below 1).
  List<Rule> decode(Map<String, Object?> json) {
    final version = json['version'];
    if (version is! int) {
      throw FormatException('A rule list needs an integer "version"', json);
    }
    if (version < 1 || version > schemaVersion) {
      throw UnsupportedSchemaVersionException(version);
    }
    return switch (json['rules']) {
      final List<Object?> rules => [
        for (final rule in rules) ?decodeRule(rule),
      ],
      _ => throw FormatException('A rule list needs a "rules" array', json),
    };
  }

  /// Decodes one rule, as written by [Rule.toJson].
  ///
  /// Returns `null` when the id is unknown and [unknownRulePolicy] is
  /// [UnknownRulePolicy.skip].
  Rule? decodeRule(Object? json) {
    if (json case final Map<String, Object?> map) {
      if (map['id'] case final String id) {
        return _builtInIds.contains(id)
            ? _decodeBuiltIn(id, map)
            : _decodeOther(id, map);
      }
    }
    throw FormatException('A rule must be an object with a string "id"', json);
  }

  Rule _decodeBuiltIn(String id, Map<String, Object?> json) => switch (json) {
    {'id': 'required'} => const RequiredRule(),
    {'id': 'minLength', 'min': final int min} => MinLength(min),
    {'id': 'maxLength', 'max': final int max} => MaxLength(max),
    {
      'id': 'pattern',
      'name': final String name,
      'pattern': final String pattern,
    } =>
      _pattern(name, pattern, _optional<bool>(json, 'caseSensitive')),
    {'id': 'email'} => const EmailRule(),
    {'id': 'phone'} => PhoneRule(
      defaultRegion: _optional<String>(json, 'defaultRegion'),
      parser: phoneParser,
    ),
    {'id': 'hasDigit'} => const HasDigit(),
    {'id': 'hasUppercase'} => const HasUppercase(),
    {'id': 'hasLowercase'} => const HasLowercase(),
    {'id': 'hasSymbol'} => const HasSymbol(),
    {'id': 'sameAs', 'field': final String field} => SameAs(field),
    {'id': 'mustBeTrue'} => const MustBeTrueRule(),
    {'id': 'date'} => const DateRule(),
    {'id': 'time'} => const TimeRule(),
    {'id': 'dateTime'} => const DateTimeRule(),
    {'id': 'earliest', 'bound': final String bound} => Earliest(
      _bound(bound, json),
    ),
    {'id': 'latest', 'bound': final String bound} => Latest(
      _bound(bound, json),
    ),
    {'id': 'notInFuture'} => NotInFuture(clock: clock),
    {'id': 'minAge', 'years': final int years} => MinAge(years, clock: clock),
    {'id': 'before', 'field': final String field} => Before(field),
    {'id': 'after', 'field': final String field} => After(field),
    _ => throw FormatException('Invalid parameters for rule "$id"', json),
  };

  Rule? _decodeOther(String id, Map<String, Object?> json) {
    if (registry.contains(id)) {
      return registry.create(id, Map.of(json)..remove('id'));
    }
    switch (unknownRulePolicy) {
      case UnknownRulePolicy.fail:
        throw UnknownRuleException(id);
      case UnknownRulePolicy.skip:
        developer.log(
          'Skipping unknown validation rule "$id"',
          name: 'authopia',
        );
        return null;
    }
  }

  static String _bound(String bound, Map<String, Object?> json) =>
      isoKindOf(bound) != null
      ? bound
      : throw FormatException(
          '"bound" must be an ISO date, time or date-time, got "$bound"',
          json,
        );

  static MatchesPattern _pattern(String name, String pattern, bool? cs) {
    // Compile once here so a bad expression fails at load time, not on the
    // first keystroke.
    RegExp(pattern);
    return MatchesPattern(name, pattern, caseSensitive: cs ?? true);
  }

  static T? _optional<T extends Object>(
    Map<String, Object?> json,
    String key,
  ) => switch (json[key]) {
    null => null,
    final T value => value,
    final other => throw FormatException(
      '"$key" must be a $T, got ${other.runtimeType}',
      json,
    ),
  };
}
