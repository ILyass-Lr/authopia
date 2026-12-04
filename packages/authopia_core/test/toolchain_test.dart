// Guards the SDK floor: if this file stops compiling, the package's language
// version no longer enables the features the codebase is written with.

import 'package:test/test.dart';

sealed class _Step;

final class _Otp(final String target) implements _Step;

final class _Done implements _Step;

String _describe(_Step step) => switch (step) {
  _Otp(:final target) => 'otp:$target',
  _Done() => 'done',
};

void main() {
  test('primary constructors and exhaustive switches compile', () {
    expect(_describe(_Otp('a@b.c')), 'otp:a@b.c');
    expect(_describe(_Done()), 'done');
  });
}
