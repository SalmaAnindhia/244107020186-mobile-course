import 'package:flutter_test/flutter_test.dart';
import 'package:week_12_testing_quality_assurance/core/auth_validators.dart';

void main() {
  group('isValidCampusEmail', () {
    test('menerima email kampus yang valid dan mengabaikan spasi tepi', () {
      // Arrange
      const valid = 'salma@polinema.ac.id';
      const padded = '  salma@polinema.ac.id  ';

      // Act & Assert
      expect(isValidCampusEmail(valid), isTrue);
      expect(isValidCampusEmail(padded), isTrue);
    });

    test('menolak string kosong, spasi saja, atau tanpa @ / domain', () {
      expect(isValidCampusEmail(''), isFalse);
      expect(isValidCampusEmail('   '), isFalse);
      expect(isValidCampusEmail('salmapolinema.ac.id'), isFalse);
      expect(isValidCampusEmail('@polinema.ac.id'), isFalse);
      expect(isValidCampusEmail('salma@'), isFalse);
      expect(isValidCampusEmail('salma@localhost'), isFalse);
      expect(isValidCampusEmail('sal ma@polinema.ac.id'), isFalse);
    });
  });

  group('isValidPassword', () {
    test('nilai batas: 5 karakter ditolak, 6 karakter diterima', () {
      expect(isValidPassword(''), isFalse);
      expect(isValidPassword('12345'), isFalse);
      expect(isValidPassword('123456'), isTrue);
    });
  });

  group('validateCampusEmail & validatePassword', () {
    test(
      'mengembalikan pesan error saat null atau tidak valid, null saat valid',
      () {
        expect(validateCampusEmail(null), 'Format email tidak valid');
        expect(validateCampusEmail('bukan-email'), 'Format email tidak valid');
        expect(validateCampusEmail('salma@polinema.ac.id'), isNull);

        expect(validatePassword(null), 'Kata sandi minimal 6 karakter');
        expect(validatePassword('12345'), 'Kata sandi minimal 6 karakter');
        expect(validatePassword('123456'), isNull);
      },
    );
  });
}
