// Every valid config combination, not just the pairwise cover. Opt-in:
//   dart test -t exhaustive --run-skipped
@Tags(['exhaustive'])
library;

import 'package:authopia_testing/authopia_testing.dart';
import 'package:test/test.dart';

void main() {
  test('every valid combination passes every journey', () async {
    final failures = <String>[];
    for (final matrixCase in exhaustiveAuthMatrix()) {
      for (final journey in journeys(matrixCase)) {
        try {
          await journey.run(matrixCase.config);
        } on ScenarioFailure catch (failure) {
          failures.add('${matrixCase.name}\n$failure');
        }
      }
    }
    expect(failures, isEmpty, reason: failures.take(5).join('\n\n'));
  });
}
