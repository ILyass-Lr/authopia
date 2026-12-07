import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

// No default case: if a FieldError is added, this stops compiling. That is
// the guarantee apps get when they map errors to messages.
String _message(FieldError error) => switch (error) {
  Required() => 'required',
  TooShort(:final min) => 'min $min',
  TooLong(:final max) => 'max $max',
  PatternMismatch(:final name) => 'pattern $name',
  InvalidEmail() => 'email',
  InvalidPhone() => 'phone',
  InvalidEmailOrPhone() => 'emailOrPhone',
  InvalidChoice() => 'choice',
  MissingDigit() => 'digit',
  MissingUppercase() => 'upper',
  MissingLowercase() => 'lower',
  MissingSymbol() => 'symbol',
  MustMatch(:final otherField) => 'match $otherField',
  MustBeTrue() => 'true',
  InvalidDate() => 'date',
  InvalidTime() => 'time',
  InvalidDateTime() => 'dateTime',
  TooEarly(:final earliest) => 'earliest $earliest',
  TooLate(:final latest) => 'latest $latest',
  DateInFuture() => 'future',
  TooYoung(:final minAge) => 'age $minAge',
  MustBeBefore(:final otherField) => 'before $otherField',
  MustBeAfter(:final otherField) => 'after $otherField',
  InvalidOtpCode(:final length) => 'otp $length',
  ServerMessage(:final text) => text,
  AppError(:final code) => code,
};

void main() {
  test('errors map exhaustively to messages', () {
    expect(_message(const TooShort(8)), 'min 8');
    expect(_message(const AppError('app:x')), 'app:x');
  });

  test('errors compare by value', () {
    expect(const TooShort(8), const TooShort(8));
    expect(const TooShort(8), isNot(const TooShort(9)));
    expect(const TooShort(8), isNot(const TooLong(8)));

    // Built at runtime so const canonicalization cannot fake equality.
    AppError build() => AppError('app:x', {
      'list': List.of(const [1, 2]),
    });
    expect(identical(build(), build()), isFalse);
    expect(build(), build());
    expect(build().hashCode, build().hashCode);
    expect(const AppError('app:x', {'a': 1}), isNot(const AppError('app:x')));
  });

  test('toString is readable', () {
    expect(const TooShort(8).toString(), 'TooShort(8)');
    expect(const Required().toString(), 'Required()');
  });
}
