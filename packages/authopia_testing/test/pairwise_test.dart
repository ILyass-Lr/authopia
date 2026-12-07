import 'package:authopia_testing/authopia_testing.dart';
import 'package:test/test.dart';

/// Every pair of values (across two axes) that appears in [cases].
Set<(String, Object, String, Object)> _coveredPairs(
  List<Map<String, Object>> cases,
) => {
  for (final row in cases)
    for (final a in row.keys)
      for (final b in row.keys)
        if (a.compareTo(b) < 0) (a, row[a]!, b, row[b]!),
};

/// Every pair [allowed] accepts.
Set<(String, Object, String, Object)> _allowedPairs(
  Map<String, List<Object>> axes,
  bool Function(Map<String, Object>) allowed,
) => {
  for (final a in axes.keys)
    for (final b in axes.keys)
      if (a.compareTo(b) < 0)
        for (final x in axes[a]!)
          for (final y in axes[b]!)
            if (allowed({a: x, b: y})) (a, x, b, y),
};

void main() {
  group('small axis sets', () {
    test('2 × 2 needs all 4 cases', () {
      final cases = pairwise({
        'a': [1, 2],
        'b': ['x', 'y'],
      });
      expect(cases, hasLength(4));
    });

    test('3 binary axes need 4 cases, not 8', () {
      final axes = {
        'a': [true, false],
        'b': [true, false],
        'c': [true, false],
      };
      final cases = pairwise(axes);
      expect(cases.length, lessThanOrEqualTo(6));
      expect(_coveredPairs(cases), _allowedPairs(axes, (_) => true));
    });

    test('3 × 3 × 3 covers every pair in well under 27 cases', () {
      final axes = {
        'a': [1, 2, 3],
        'b': [1, 2, 3],
        'c': [1, 2, 3],
      };
      final cases = pairwise(axes);
      expect(cases.length, lessThanOrEqualTo(12));
      expect(_coveredPairs(cases), _allowedPairs(axes, (_) => true));
    });

    test('a constraint removes pairs and never produces them', () {
      final axes = {
        'os': ['ios', 'android'],
        'store': ['appStore', 'play'],
        'tablet': [true, false],
      };
      bool allowed(Map<String, Object> row) =>
          switch ((row['os'], row['store'])) {
            ('ios', 'play') || ('android', 'appStore') => false,
            _ => true,
          };
      final cases = pairwise(axes, allowed: allowed);
      expect(cases.every(allowed), isTrue);
      expect(_coveredPairs(cases), _allowedPairs(axes, allowed));
    });

    test('an impossible axis is reported', () {
      expect(
        () => pairwise({
          'a': [1],
          'b': [1],
          'c': [1],
        }, allowed: (row) => !row.containsKey('c')),
        throwsStateError,
      );
    });
  });

  group('the auth matrix', () {
    final rows = pairwise(authAxes, allowed: allowedAuthCombination);

    test('covers every allowed pair of auth options', () {
      expect(
        _coveredPairs(rows),
        _allowedPairs(authAxes, allowedAuthCombination),
      );
    });

    test('never produces an invalid combination', () {
      expect(rows.every(allowedAuthCombination), isTrue);
      for (final matrixCase in authMatrix()) {
        // Building the config runs every AuthConfig check.
        expect(matrixCase.config, isNotNull);
      }
    });

    test('is small (${rows.length} cases) and stable', () {
      expect(rows.length, lessThanOrEqualTo(25));
      expect(pairwise(authAxes, allowed: allowedAuthCombination), rows);
      expect(exhaustiveAuthMatrix().length, greaterThan(rows.length * 20));
    });
  });
}
