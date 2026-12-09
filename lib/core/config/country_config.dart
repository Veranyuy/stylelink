import 'package:intl/intl.dart';

/// Central country configuration for StyleLink.
///
/// Cameroon is the launch market. Ghana is fully configured here so the app
/// never needs to branch on hardcoded currency, dialling code or lead-fee
/// values when it expands.
class CountryConfig {
  const CountryConfig({
    required this.code,
    required this.name,
    required this.currencySymbol,
    required this.dialCode,
    required this.defaultLeadFee,
    required this.cities,
    required this.phoneLength,
    required this.phoneExample,
  });

  final String code;
  final String name;
  final String currencySymbol;
  final String dialCode;
  final int defaultLeadFee;
  final List<String> cities;
  final int phoneLength;
  final String phoneExample;

  static const cameroon = CountryConfig(
    code: 'CM',
    name: 'Cameroon',
    currencySymbol: 'FCFA',
    dialCode: '+237',
    defaultLeadFee: 100,
    cities: [
      'Douala',
      'Yaoundé',
      'Limbe',
      'Bafoussam',
      'Kribi',
      'Buea',
      'Bamenda'
    ],
    phoneLength: 9,
    phoneExample: '6XX XX XX XX',
  );

  static const ghana = CountryConfig(
    code: 'GH',
    name: 'Ghana',
    currencySymbol: 'GHS',
    dialCode: '+233',
    defaultLeadFee: 3,
    cities: ['Accra', 'Kumasi', 'Takoradi', 'Tamale', 'Cape Coast'],
    phoneLength: 9,
    phoneExample: '24X XXX XXXX',
  );

  static const supported = <CountryConfig>[cameroon, ghana];

  static String _currentCode = cameroon.code;

  /// The country currently driving prices, phone inputs and lead fees.
  static CountryConfig get current => supported
      .firstWhere((c) => c.code == _currentCode, orElse: () => cameroon);

  static CountryConfig forCode(String? code) {
    final normalized = (code ?? '').trim().toUpperCase();
    return supported.firstWhere(
      (c) => c.code == normalized,
      orElse: () => cameroon,
    );
  }

  /// Called after the signed-in profile resolves (or when the user changes
  /// country in the profile editor).
  static void use(String? code) {
    final next = forCode(code).code;
    if (next != _currentCode) _currentCode = next;
  }

  static void useConfig(CountryConfig config) {
    _currentCode = config.code;
  }

  String get leadFeeLabel => money(defaultLeadFee);

  String money(num amount) {
    final rounded = amount.round();
    // `fr` groups with U+202F (narrow no-break space), which reads as no gap at
    // all in tight, bold display type. Use a regular no-break space so prices
    // are grouped identically everywhere: "15 000 FCFA".
    final grouped = NumberFormat.decimalPattern('fr')
        .format(rounded)
        .replaceAll('\u202F', '\u00A0');
    return '$grouped $currencySymbol';
  }

  /// Formats a local or international number for a wa.me link.
  String whatsAppNumber(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    final dialDigits = dialCode.replaceAll('+', '');
    if (digits.startsWith(dialDigits)) return digits;
    if (digits.length == phoneLength) return '$dialDigits$digits';
    return digits;
  }

  /// Human-readable international number, or the original value when it is
  /// already an unrecognised international number.
  String internationalPhone(String raw) {
    final digits = whatsAppNumber(raw);
    return digits.isEmpty ? raw : '+$digits';
  }
}
