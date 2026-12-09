import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/lead_fee.dart';

/// Reads a provider's unpaid lead fees and starts Paystack checkout.
class LeadFeeService {
  LeadFeeService._();
  static final LeadFeeService instance = LeadFeeService._();

  SupabaseClient get _db => Supabase.instance.client;

  Future<List<LeadFee>> fetchUnpaid(String providerId) async {
    final rows = await _db
        .from('lead_fees')
        .select()
        .eq('provider_id', providerId)
        .eq('status', 'unpaid')
        .order('created_at', ascending: false);
    return rows.map(LeadFee.fromJson).toList();
  }

  /// Calls the trusted `lead-fee-checkout` Edge Function. The Paystack secret
  /// key never reaches the Flutter client.
  Future<String> createCheckout(String leadFeeId) async {
    final response = await _db.functions.invoke(
      'lead-fee-checkout',
      body: {'lead_fee_id': leadFeeId},
    );
    final data = response.data;
    if (data is Map && data['authorization_url'] is String) {
      return data['authorization_url'] as String;
    }
    throw StateError(
      data is Map && data['error'] != null
          ? data['error'].toString()
          : 'Payment checkout could not be created.',
    );
  }
}
