import 'package:bed_care/content/bed_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a bed sticker is the code itself', () {
    expect(parseBedCode('bed-001'), 'BED-001');
    expect(parseBedCode('  BED-001 '), 'BED-001');
  });

  test('a link can carry the same bed code', () {
    expect(parseBedCode('https://bed.care/b/BED-001'), 'BED-001');
    expect(parseBedCode('https://bed.care/pair?bed=bed-002'), 'BED-002');
  });

  test('other text is not a bed code', () {
    expect(parseBedCode('สวัสดี'), isNull);
    expect(parseBedCode(''), isNull);
  });
}
