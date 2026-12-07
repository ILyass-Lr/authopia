/// A pairwise (all-pairs) cover of [axes]: a small list of cases such that
/// every pair of values from any two axes appears together in at least one
/// case.
///
/// Bugs usually need two options to interact, so this finds most of them
/// with a fraction of the full product (about 20 cases instead of hundreds
/// for the auth config).
///
/// [allowed] rejects impossible combinations. It receives *partial* cases
/// (some axes missing) and must only reject what it can already tell is
/// invalid. Excluded pairs are not required to be covered.
///
/// Deterministic: the same input always gives the same cases, so CI runs
/// are stable. A greedy IPO-style construction: seed each case with the
/// first uncovered pair, then give every other axis the allowed value that
/// covers the most uncovered pairs (ties go to declaration order).
///
/// Throws a [StateError] if [allowed] leaves some axis with no possible
/// value for a case.
List<Map<String, Object>> pairwise(
  Map<String, List<Object>> axes, {
  bool Function(Map<String, Object> partial)? allowed,
}) {
  final names = axes.keys.toList();
  bool ok(Map<String, Object> partial) => allowed?.call(partial) ?? true;

  // Every allowed pair, as (axis i, value, axis j, value) with i < j. A
  // LinkedHashSet keeps insertion order, which keeps the result stable.
  final uncovered = <(int, Object, int, Object)>{
    for (var i = 0; i < names.length; i++)
      for (var j = i + 1; j < names.length; j++)
        for (final a in axes[names[i]]!)
          for (final b in axes[names[j]]!)
            if (ok({names[i]: a, names[j]: b})) (i, a, j, b),
  };

  int gain(Map<int, Object> chosen, int axis, Object value) => [
    for (final MapEntry(key: other, value: otherValue) in chosen.entries)
      other < axis
          ? (other, otherValue, axis, value)
          : (axis, value, other, otherValue),
  ].where(uncovered.contains).length;

  Map<String, Object> named(Map<int, Object> chosen) => {
    for (final MapEntry(:key, :value) in chosen.entries) names[key]: value,
  };

  final cases = <Map<String, Object>>[];
  while (uncovered.isNotEmpty) {
    final (i, a, j, b) = uncovered.first;
    final chosen = <int, Object>{i: a, j: b};
    for (var axis = 0; axis < names.length; axis++) {
      if (chosen.containsKey(axis)) continue;
      Object? best;
      var bestGain = -1;
      for (final value in axes[names[axis]]!) {
        if (!ok(named({...chosen, axis: value}))) continue;
        final score = gain(chosen, axis, value);
        if (score > bestGain) {
          best = value;
          bestGain = score;
        }
      }
      if (best == null) {
        throw StateError(
          'No allowed value for "${names[axis]}" in ${named(chosen)}.',
        );
      }
      chosen[axis] = best;
    }
    final full = {for (var k = 0; k < names.length; k++) names[k]: chosen[k]!};
    cases.add(full);
    for (var x = 0; x < names.length; x++) {
      for (var y = x + 1; y < names.length; y++) {
        uncovered.remove((x, chosen[x]!, y, chosen[y]!));
      }
    }
  }
  return cases;
}
