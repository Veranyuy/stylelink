import '../core/config/country_config.dart';

/// A completed-session platform fee owed by a provider.
class LeadFee {
  const LeadFee({
    required this.id,
    required this.providerId,
    required this.bookingId,
    required this.countryCode,
    required this.amount,
    required this.currency,
    required this.status,
    this.createdAt,
    this.paidAt,
  });

  final String id;
  final String providerId;
  final String bookingId;
  final String countryCode;
  final int amount;
  final String currency;
  final String status;
  final DateTime? createdAt;
  final DateTime? paidAt;

  bool get isUnpaid => status == 'unpaid';

  factory LeadFee.fromJson(Map<String, dynamic> json) {
    return LeadFee(
      id: json['id'] as String,
      providerId: json['provider_id'] as String,
      bookingId: json['booking_id'] as String,
      countryCode: json['country_code'] as String? ?? 'CM',
      amount: _asInt(json['amount']),
      currency:
          json['currency'] as String? ?? CountryConfig.current.currencySymbol,
      status: json['status'] as String? ?? 'unpaid',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      paidAt: DateTime.tryParse(json['paid_at']?.toString() ?? ''),
    );
  }

  static int _asInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
