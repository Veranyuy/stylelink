import 'package:intl/intl.dart';

import '../core/config/country_config.dart';

/// Formats using the active country: "8 000 FCFA" (CM) or "8 000 GHS" (GH).
String formatMoney(int amount, {CountryConfig? config}) =>
    (config ?? CountryConfig.current).money(amount);

/// Backwards-compatible alias used across the existing booking screens.
String formatFcfa(int amount) => formatMoney(amount);

/// Provider "starting from" price, or a bilingual "Price on request" fallback.
String formatPriceFrom(int priceFrom) {
  if (priceFrom <= 0) return 'Price on request / Prix sur demande';
  return 'from ${formatMoney(priceFrom)}';
}

/// "Tue, Aug 18 · 10:30 AM" — used across booking cards.
String formatBookingDateTime(DateTime dt) {
  final local = dt.toLocal();
  final date = DateFormat('EEE, MMM d').format(local);
  final time = DateFormat('h:mm a').format(local);
  return '$date · $time';
}

/// "10:30 AM" — used on provider dashboard time pills.
String formatTime(DateTime dt) => DateFormat('h:mm a').format(dt.toLocal());

/// "Tue, Aug 18" — used for date-only chips.
String formatDate(DateTime dt) => DateFormat('EEE, MMM d').format(dt.toLocal());

/// "Aug 18" — compact date used in conversation lists.
String formatShortDate(DateTime dt) => DateFormat('MMM d').format(dt.toLocal());
