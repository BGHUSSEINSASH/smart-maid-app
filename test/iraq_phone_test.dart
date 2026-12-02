import 'package:flutter_test/flutter_test.dart';
import 'package:smart_maid_app/data/iraq.dart';

void main() {
  group('normalizeIraqiPhone', () {
    test('يبقي الرقم المحلي بصيغة 07xxxxxxxxx', () {
      expect(normalizeIraqiPhone('07701234567'), '07701234567');
    });

    test('يحوّل الرموز الدولية إلى الصيغة المحلية', () {
      expect(normalizeIraqiPhone('+9647701234567'), '07701234567');
      expect(normalizeIraqiPhone('009647701234567'), '07701234567');
    });

    test('يتجاهل المسافات والشرطات', () {
      expect(normalizeIraqiPhone('0770 123-45 67'), '07701234567');
    });
  });

  group('isValidIraqiMobile', () {
    test('يقبل الأرقام العراقية الصحيحة فقط', () {
      expect(isValidIraqiMobile('07701234567'), isTrue);
      expect(isValidIraqiMobile('+9647801234567'), isTrue);
    });

    test('يرفض الأرقام غير العراقية أو الناقصة', () {
      expect(isValidIraqiMobile('00966501234567'), isFalse);
      expect(isValidIraqiMobile('0770123456'), isFalse);
      expect(isValidIraqiMobile('12345678901'), isFalse);
      expect(isValidIraqiMobile(''), isFalse);
    });
  });
}
