import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/country_config.dart';
import '../models/booking.dart';
import '../models/service.dart';
import '../services/supabase_service.dart';
import '../utils/formatters.dart';

/// Contact actions that only render after the provider has confirmed. Phone
/// numbers are fetched through the privacy-first `get_booking_contacts` RPC.
class BookingContactActions extends StatefulWidget {
  const BookingContactActions({
    super.key,
    required this.booking,
    this.services = const [],
  });

  final Booking booking;
  final List<Service> services;

  @override
  State<BookingContactActions> createState() => _BookingContactActionsState();
}

class _BookingContactActionsState extends State<BookingContactActions> {
  Future<Map<String, String>?>? _contacts;

  bool get _unlocked =>
      widget.booking.status == BookingStatus.confirmed ||
      widget.booking.status == BookingStatus.arrived ||
      widget.booking.status == BookingStatus.inProgress ||
      widget.booking.status == BookingStatus.completed;

  @override
  void initState() {
    super.initState();
    if (_unlocked) {
      _contacts =
          SupabaseService.instance.fetchBookingContacts(widget.booking.id);
    }
  }

  Future<void> _whatsApp(String phone, String name) async {
    final country = CountryConfig.forCode(widget.booking.countryCode);
    final serviceNames = widget.services.isEmpty
        ? 'my appointment'
        : widget.services.map((s) => s.name).join(' + ');
    final message = 'Hi $name, this is about $serviceNames on '
        '${formatBookingDateTime(widget.booking.scheduledAt)}. '
        'Booked through StyleLink.';
    final uri = Uri.parse(
      'https://wa.me/${country.whatsAppNumber(phone)}'
      '?text=${Uri.encodeComponent(message)}',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      _snack('Could not open WhatsApp.');
    }
  }

  Future<void> _call(String phone) async {
    final country = CountryConfig.forCode(widget.booking.countryCode);
    final uri = Uri.parse('tel:${country.internationalPhone(phone)}');
    if (!await launchUrl(uri) && mounted) {
      _snack('Could not open the phone dialler.');
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_unlocked) return const SizedBox.shrink();
    return FutureBuilder<Map<String, String>?>(
      future: _contacts,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        final data = snapshot.data;
        final phone = data?['phone_number'] ?? '';
        if (snapshot.hasError || data == null || phone.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Contact details are available once the booking is confirmed.',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
            ),
          );
        }

        final name = data['display_name']?.isNotEmpty == true
            ? data['display_name']!
            : (data['counterpart_role'] == 'provider'
                ? 'there'
                : 'the provider');
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _whatsApp(phone, name),
                  icon: const Icon(Icons.chat_bubble_rounded, size: 17),
                  label: const Text('Chat on WhatsApp'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => _call(phone),
                icon: const Icon(Icons.call_outlined, size: 17),
                label: const Text('Call'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF2A7A4B),
                  side: const BorderSide(color: Color(0x332A7A4B)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
