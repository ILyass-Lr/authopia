import 'package:authopia_core/authopia_core.dart';
import 'package:test/test.dart';

void main() {
  const parser = DefaultPhoneParser();

  test('reads national numbers in the default region', () {
    expect(parser.parse('0612345678', defaultRegion: 'MA'), '+212612345678');
    expect(
      parser.parse('06 12 34 56 78', defaultRegion: 'ma'),
      '+212612345678',
    );
  });

  test('reads international numbers without a region', () {
    expect(parser.parse('+212 6 12 34 56 78'), '+212612345678');
    expect(parser.parse('+33 6 12 34 56 78'), '+33612345678');
  });

  test('international numbers win over the default region', () {
    expect(parser.parse('+33612345678', defaultRegion: 'MA'), '+33612345678');
  });

  for (final invalid in ['', 'not a phone', '123', '+212 12']) {
    test('rejects "$invalid"', () {
      expect(parser.parse(invalid, defaultRegion: 'MA'), isNull);
    });
  }

  test('rejects an unknown region instead of ignoring it', () {
    expect(parser.parse('0612345678', defaultRegion: 'XX'), isNull);
  });
}
