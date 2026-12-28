import 'package:flutter_test/flutter_test.dart';
import 'package:smartshop/core/utils/whatsapp.dart';

void main() {
  group('WhatsApp numbers', () {
    test('Malaysian numbers get the 60 country code', () {
      expect(whatsAppNumber('012-345 6789'), '60123456789');
      expect(whatsAppNumber('011-2345 6789'), '601123456789');
      expect(whatsAppNumber('12-345 6789'), '60123456789');
    });
    test('international numbers stay as they are', () {
      expect(whatsAppNumber('+60 12-345 6789'), '60123456789');
      expect(whatsAppNumber('0060123456789'), '60123456789');
      expect(whatsAppNumber('+65 9123 4567'), '6591234567');
    });
    test('anything else is not a number', () {
      expect(whatsAppNumber(''), isNull);
      expect(whatsAppNumber('abc'), isNull);
      expect(whatsAppNumber('012'), isNull);
    });
    test('the link opens a chat, or asks which contact', () {
      expect(
        whatsAppLink('Hi Ali & co', phone: '60123456789').toString(),
        'https://wa.me/60123456789?text=Hi%20Ali%20%26%20co',
      );
      expect(whatsAppLink('Hi').toString(), 'https://wa.me/?text=Hi');
    });
  });
}
