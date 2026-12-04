import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

void main() {
  group('Email', () {
    for (final valid in ['a@b.co', 'first.last+tag@sub.example.ma']) {
      test('accepts $valid', () {
        final email = Email.tryParse(valid);
        expect(email, isNotNull);
        // A zero-cost string: usable wherever a String is.
        final String asString = email!;
        expect(asString, valid);
      });
    }

    for (final invalid in [
      '',
      'a',
      'a@b',
      '@b.co',
      'a@.co',
      'a@b.',
      'a@@b.co',
      'a b@c.co',
      ' a@b.co',
    ]) {
      test('rejects "$invalid"', () => expect(Email.tryParse(invalid), isNull));
    }
  });

  group('PhoneNumber', () {
    test('accepts E.164', () {
      expect(PhoneNumber.tryParseE164('+212612345678'), '+212612345678');
    });

    for (final invalid in [
      '212612345678',
      '+0612345678',
      '+1',
      '+1234567890123456',
      '+21261234567a',
    ]) {
      test('rejects "$invalid"', () {
        expect(PhoneNumber.tryParseE164(invalid), isNull);
      });
    }
  });

  group('OtpCode', () {
    test('accepts exactly length digits and keeps leading zeros', () {
      expect(OtpCode.tryParse('012345', length: 6), '012345');
    });

    for (final invalid in ['12345', '1234567', '12345a', '١٢٣٤٥٦', '12 345']) {
      test('rejects "$invalid"', () {
        expect(OtpCode.tryParse(invalid, length: 6), isNull);
      });
    }
  });
}
