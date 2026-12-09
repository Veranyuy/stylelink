import '../core/config/country_config.dart';

/// Pure validation helpers shared by the auth screen, the provider onboarding
/// wizard, and unit tests.
///
/// Keeping these rules outside widgets makes the launch-critical flows
/// testable without initialising Supabase, Firebase, or platform plugins.
class Validators {
  const Validators._();

  /// A generic non-empty requirement.
  static String? required(String? value, {String message = 'Required'}) {
    return value == null || value.trim().isEmpty ? message : null;
  }

  /// Minimal email shape check used by sign-in, sign-up and password reset.
  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please enter your email.';
    final at = v.indexOf('@');
    if (at <= 0 || at != v.lastIndexOf('@') || at == v.length - 1) {
      return 'Please enter a valid email.';
    }
    final domain = v.substring(at + 1);
    if (!domain.contains('.') ||
        domain.startsWith('.') ||
        domain.endsWith('.')) {
      return 'Please enter a valid email.';
    }
    return null;
  }

  /// Supabase's default minimum password length.
  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Please enter your password.';
    if (value.length < 6) return 'Password must be at least 6 characters.';
    return null;
  }

  /// Normalise a local or international number to E.164 using the active
  /// country's dial code, or null when it is not plausible.
  static String? normalizePhone(String raw, {CountryConfig? country}) {
    final config = country ?? CountryConfig.current;
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final dial = config.dialCode.replaceAll('+', '');
    if (digits.length == config.phoneLength) return '${config.dialCode}$digits';
    if (digits.startsWith(dial) && digits.length > config.phoneLength) {
      return '+$digits';
    }
    return null;
  }

  /// Legacy Cameroon helper retained for callers and existing tests.
  static String? normalizeCameroonPhone(String raw) =>
      normalizePhone(raw, country: CountryConfig.cameroon);

  /// Step 1 of provider onboarding: a named shop with category and city.
  static bool canContinueShopDetails({
    required String businessName,
    required String? category,
    required String? city,
  }) {
    return businessName.trim().isNotEmpty &&
        category != null &&
        category.trim().isNotEmpty &&
        city != null &&
        city.trim().isNotEmpty;
  }

  /// Step 2 of provider onboarding: a named service with a positive price and
  /// duration. Returns a user-facing error, or null when the draft is valid.
  static String? serviceDraftError({
    required String name,
    required String priceText,
    required String durationText,
  }) {
    final price = int.tryParse(priceText.trim());
    final duration = int.tryParse(durationText.trim());
    if (name.trim().isEmpty || price == null || price <= 0) {
      return 'Enter a service name and a price above 0 '
          '${CountryConfig.current.currencySymbol}.';
    }
    if (duration == null || duration <= 0) {
      return 'Enter a duration in minutes (e.g. 30).';
    }
    return null;
  }

  /// A completed shop must list at least one bookable service; otherwise the
  /// database hides it from clients.
  static String? finishSetupError({required int serviceCount}) {
    return serviceCount == 0
        ? 'Add at least one service so clients can find and book your shop.'
        : null;
  }
}
