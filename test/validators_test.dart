import 'package:flutter_test/flutter_test.dart';
import 'package:societyplay/core/utils/validators.dart';

void main() {
  group('Validators', () {
    test('username validates length, starting letter, and allowed chars', () {
      expect(Validators.username('debasish_mahato'), isNull);
      expect(Validators.username('abc'), isNotNull);
      expect(Validators.username('1user'), isNotNull);
      expect(Validators.username('user-name'), isNotNull);
      expect(Validators.username('a' * 21), isNotNull);
    });

    test('password requires 8+ chars, letter, and number', () {
      expect(Validators.password('Pass1234'), isNull);
      expect(Validators.password('Pass@123'), isNull);
      expect(Validators.password('short1'), isNotNull);
      expect(Validators.password('onlyletters'), isNotNull);
      expect(Validators.password('12345678'), isNotNull);
    });

    test('email validates format', () {
      expect(Validators.email('user@example.com'), isNull);
      expect(Validators.email('  USER@EXAMPLE.COM '), isNull);
      expect(Validators.email('invalid-email'), isNotNull);
    });

    test('fullName enforces 2-80 chars', () {
      expect(Validators.fullName('Debasish Mahato'), isNull);
      expect(Validators.fullName('A'), isNotNull);
      expect(Validators.fullName('A' * 81), isNotNull);
    });
  });
}
