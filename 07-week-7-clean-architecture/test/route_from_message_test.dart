import 'package:flutter_test/flutter_test.dart';
import 'package:week_7_clean_architecture/core/token_mask.dart';
import 'package:week_7_clean_architecture/messaging/route_from_message.dart';
import 'package:week_7_clean_architecture/routes.dart';

void main() {
  group('routeFromMessage', () {
    test('mengembalikan Routes.home saat route null atau kosong', () {
      expect(routeFromMessage({}), Routes.home);
      expect(routeFromMessage({'route': ''}), Routes.home);
      expect(routeFromMessage({'route': '   '}), Routes.home);
    });

    test('menambahkan awalan slash jika belum ada', () {
      expect(routeFromMessage({'route': 'pengumuman/3'}), '/pengumuman/3');
    });

    test('mempertahankan route valid dan memangkas spasi', () {
      expect(routeFromMessage({'route': '  /pengumuman/3  '}), '/pengumuman/3');
    });
  });

  group('maskToken', () {
    test('memotong token lebih dari 12 karakter dengan akhiran ...', () {
      expect(maskToken('1234567890123456'), '123456789012...');
    });

    test('mengembalikan token utuh jika panjang <= 12 karakter', () {
      expect(maskToken('short-token'), 'short-token');
    });
  });
}

