// Phase 4 "done when": the pairwise matrix of auth configs, each run
// through the standard journeys, in CI.

import 'package:authopia_testing/authopia_testing.dart';
import 'package:test/test.dart';

void main() {
  final cases = authMatrix();

  for (final matrixCase in cases) {
    group(matrixCase.name, () {
      for (final journey in journeys(matrixCase)) {
        test(journey.name, () => journey.run(matrixCase.config));
      }
    });
  }
}
