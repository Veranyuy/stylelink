import 'package:flutter_test/flutter_test.dart';
import 'package:stylelink/core/config/country_config.dart';
import 'package:stylelink/utils/validators.dart';

void main() {
  group('CountryConfig', () {
    test('Cameroon is the default launch configuration', () {
      expect(CountryConfig.forCode(null).code, 'CM');
      expect(CountryConfig.forCode('unknown').code, 'CM');
      expect(CountryConfig.cameroon.currencySymbol, 'FCFA');
      expect(CountryConfig.cameroon.dialCode, '+237');
      expect(CountryConfig.cameroon.defaultLeadFee, 100);
    });

    test('Ghana is ready with GHS and its lead fee', () {
      final ghana = CountryConfig.forCode('gh');
      expect(ghana.code, 'GH');
      expect(ghana.currencySymbol, 'GHS');
      expect(ghana.dialCode, '+233');
      expect(ghana.defaultLeadFee, 3);
      expect(ghana.money(3), '3 GHS');
    });

    test('money formatting uses the selected country', () {
      expect(CountryConfig.cameroon.money(100), '100 FCFA');
      expect(CountryConfig.cameroon.money(50000), contains('FCFA'));
      expect(CountryConfig.cameroon.money(50000), contains('50'));
    });

    test('phone normalization follows the active country dial code', () {
      expect(
        Validators.normalizePhone('24 123 4567', country: CountryConfig.ghana),
        '+233241234567',
      );
      expect(
        Validators.normalizePhone('6 12 34 56 78',
            country: CountryConfig.cameroon),
        '+237612345678',
      );
    });
  });
}
