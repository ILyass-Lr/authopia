import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

void main() {
  group('email', () {
    const spec = IdentifierSpec.email();

    test('trims and parses to the address', () {
      expect(spec.parse(' a@b.co '), const Parsed('a@b.co'));
      expect(spec.identify(' a@b.co '), isA<EmailIdentifier>());
    });

    test('rejects malformed addresses', () {
      expect(spec.parse('a@b'), const ParseFailed(InvalidEmail()));
      expect(spec.identify('a@b'), isNull);
    });
  });

  group('phone', () {
    const spec = IdentifierSpec.phone(defaultRegion: 'MA');

    test('national numbers become E.164', () {
      expect(spec.parse('06 12 34 56 78'), const Parsed('+212612345678'));
      expect(spec.identify('0612345678')?.value, '+212612345678');
    });

    test('rejects invalid numbers', () {
      expect(spec.parse('0612'), const ParseFailed(InvalidPhone()));
    });
  });

  group('email or phone', () {
    const spec = IdentifierSpec.emailOrPhone(defaultRegion: 'MA');

    test('tells the two apart by @', () {
      expect(spec.identify('a@b.co'), isA<EmailIdentifier>());
      expect(spec.identify('0612345678'), isA<PhoneIdentifier>());
    });

    test('picks the most helpful error', () {
      expect(spec.parse('a@b'), const ParseFailed(InvalidEmail()));
      expect(spec.parse('06 12'), const ParseFailed(InvalidPhone()));
      expect(spec.parse('+212 (6) 12'), const ParseFailed(InvalidPhone()));
      expect(spec.parse('john'), const ParseFailed(InvalidEmailOrPhone()));
    });
  });

  test('empty input parses to empty, leaving presence to required', () {
    for (final spec in const <IdentifierSpec>[
      IdentifierSpec.email(),
      IdentifierSpec.phone(),
      IdentifierSpec.emailOrPhone(),
    ]) {
      expect(spec.parse('  '), const Parsed(''));
    }
  });

  test('default field names follow the kind', () {
    expect(const IdentifierSpec.email().defaultFieldName, 'email');
    expect(const IdentifierSpec.phone().defaultFieldName, 'phone');
    expect(const IdentifierSpec.emailOrPhone().defaultFieldName, 'identifier');
  });

  test('identifiers compare by kind and value', () {
    const spec = IdentifierSpec.emailOrPhone(defaultRegion: 'MA');
    expect(spec.identify('a@b.co'), spec.identify(' a@b.co'));
    expect(spec.identify('0612345678'), spec.identify('+212612345678'));
    expect(spec.identify('a@b.co'), isNot(spec.identify('c@d.co')));
  });

  test('body mappers can switch on the identifier', () {
    String key(Identifier identifier) => switch (identifier) {
      EmailIdentifier() => 'email',
      PhoneIdentifier() => 'phone',
    };
    const spec = IdentifierSpec.emailOrPhone(defaultRegion: 'MA');
    expect(key(spec.identify('a@b.co')!), 'email');
    expect(key(spec.identify('0612345678')!), 'phone');
  });
}
