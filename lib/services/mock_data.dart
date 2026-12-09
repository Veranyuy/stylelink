import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;

import '../models/booking.dart';
import '../models/message.dart';
import '../models/profile.dart';
import '../models/provider.dart';
import '../models/service.dart';
import '../models/showcase_post.dart';

/// Demo fixtures for reviewing the app without a live backend.
///
/// Opting in takes two flags:
///  * `--dart-define=MOCK_DATA=true` requests the fixtures (any build mode).
///  * Release builds also need `--dart-define=ALLOW_DEMO_RELEASE=true`.
///    A release compiled with only `MOCK_DATA` refuses to start rather than
///    quietly serving fake data in production.
///
/// `--dart-define=MOCK_ROLE=provider` opens the provider workspace as the demo
/// shop. Active demo builds show a DEMO badge in the shell app bar.
///
/// Nothing here is written back to Supabase: likes, saves, favorites and
/// messages are kept in memory for the session only.
class MockData {
  MockData._();

  /// Fixtures were requested with `--dart-define=MOCK_DATA=true`.
  static const bool requested = bool.fromEnvironment('MOCK_DATA');

  /// Release builds must repeat the intent explicitly.
  static const bool releaseOptIn =
      bool.fromEnvironment('ALLOW_DEMO_RELEASE');

  /// Fixtures are live only in debug builds or with the release opt-in.
  static const bool enabled = requested && (!kReleaseMode || releaseOptIn);

  /// A release build asked for fixtures without the release opt-in: `main()`
  /// shows a refusal screen instead of mounting the app.
  static const bool misconfigured = requested && !enabled;

  static const String mockRole = String.fromEnvironment(
    'MOCK_ROLE',
    defaultValue: 'client',
  );

  /// True when the provider workspace should be shown instead of the client one.
  static bool get providerMode => mockRole == 'provider';

  static const String clientId = 'mock-client-001';
  static const String _providerUserId = 'mock-provider-001-user';

  // ---------------------------------------------------------------------------
  // Live updates
  // ---------------------------------------------------------------------------

  static final StreamController<void> _changes =
      StreamController<void>.broadcast();

  /// Signal that the fixtures changed (new message, booking status, favorite).
  static void notifyChanged() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// A snapshot stream that emits immediately and again after each mutation —
  /// the stand-in for Supabase Realtime in demo builds.
  static Stream<T> liveStream<T>(T Function() snapshot) {
    late StreamController<T> controller;
    StreamSubscription<void>? subscription;
    controller = StreamController<T>(
      onListen: () {
        controller.add(snapshot());
        subscription = _changes.stream.listen((_) {
          if (!controller.isClosed) controller.add(snapshot());
        });
      },
      onCancel: () async {
        await subscription?.cancel();
        subscription = null;
      },
    );
    return controller.stream;
  }

  static String _img(int seed, {int width = 900, int height = 1100}) =>
      'https://picsum.photos/seed/stylelink-$seed/$width/$height';

  // ---------------------------------------------------------------------------
  // People
  // ---------------------------------------------------------------------------

  static final Profile profile = Profile(
    id: clientId,
    fullName: 'Aïcha Ngo Bell',
    email: 'aicha.ngobell@example.com',
    phoneNumber: '+237 6 99 12 34 56',
    role: UserRole.client,
    avatarUrl: _img(31, width: 240, height: 240),
    city: 'Douala',
    countryCode: 'CM',
    createdAt: DateTime(2025, 3, 14),
  );

  static final List<Profile> otherClients = [
    Profile(
      id: 'mock-client-ava',
      fullName: 'Ava Mbappé',
      role: UserRole.client,
      avatarUrl: _img(32, width: 240, height: 240),
      city: 'Douala',
      countryCode: 'CM',
    ),
    Profile(
      id: 'mock-client-lea',
      fullName: 'Léa Fotso',
      role: UserRole.client,
      avatarUrl: _img(33, width: 240, height: 240),
      city: 'Yaoundé',
      countryCode: 'CM',
    ),
    Profile(
      id: 'mock-client-nadia',
      fullName: 'Nadia Tchoumi',
      role: UserRole.client,
      avatarUrl: _img(34, width: 240, height: 240),
      city: 'Douala',
      countryCode: 'CM',
    ),
  ];

  // ---------------------------------------------------------------------------
  // Providers
  // ---------------------------------------------------------------------------

  static final List<Provider> providers = [
    Provider(
      id: 'mock-provider-1',
      userId: _providerUserId,
      businessName: 'Maison de Beauté Akwa',
      category: 'Braids',
      city: 'Douala',
      countryCode: 'CM',
      quarter: 'Bonapriso',
      bio: 'Knotless braids, cornrows and silk-press finishes in a calm '
          'air-conditioned studio in Bonapriso.',
      rating: 4.9,
      reviewCount: 128,
      serviceType: ServiceType.both,
      priceFrom: 8500,
      coverUrl: _img(11),
      avatarUrl: _img(21, width: 240, height: 240),
      isVerified: true,
      isAvailable: true,
      portfolioImages: [
        _img(41),
        _img(42),
        _img(43),
        _img(44),
      ],
      workingHours: const {
        'Mon': '09:00-19:00',
        'Tue': '09:00-19:00',
        'Wed': '09:00-19:00',
        'Thu': '09:00-19:00',
        'Fri': '09:00-19:00',
        'Sat': '08:00-20:00',
        'Sun': null,
      },
      createdAt: DateTime(2024, 11, 2),
    ),
    Provider(
      id: 'mock-provider-2',
      userId: 'mock-provider-2-user',
      businessName: 'Fade Factory Barber',
      category: 'Barber & Scalp',
      city: 'Douala',
      countryCode: 'CM',
      quarter: 'Bonamoussadi',
      bio: 'Precision fades, beard sculpting and scalp care for men and boys.',
      rating: 4.8,
      reviewCount: 96,
      serviceType: ServiceType.studio,
      priceFrom: 5000,
      coverUrl: _img(12),
      avatarUrl: _img(22, width: 240, height: 240),
      isVerified: true,
      isAvailable: true,
      portfolioImages: [_img(45), _img(46), _img(47)],
      workingHours: const {
        'Mon': '08:00-20:00',
        'Tue': '08:00-20:00',
        'Wed': '08:00-20:00',
        'Thu': '08:00-20:00',
        'Fri': '08:00-20:00',
        'Sat': '08:00-21:00',
        'Sun': '10:00-16:00',
      },
      createdAt: DateTime(2025, 1, 8),
    ),
    Provider(
      id: 'mock-provider-3',
      userId: 'mock-provider-3-user',
      businessName: 'Ngozi Braid Studio',
      category: 'Braids',
      city: 'Yaoundé',
      countryCode: 'CM',
      quarter: 'Bastos',
      bio: 'Box braids, twists and kids styles. Gentle on the scalp, built to '
          'last six weeks.',
      rating: 4.7,
      reviewCount: 74,
      serviceType: ServiceType.studio,
      priceFrom: 12000,
      coverUrl: _img(13),
      avatarUrl: _img(23, width: 240, height: 240),
      isVerified: true,
      isAvailable: false,
      portfolioImages: [_img(48), _img(49)],
      workingHours: const {
        'Mon': '09:00-18:00',
        'Wed': '09:00-18:00',
        'Thu': '09:00-18:00',
        'Fri': '09:00-18:00',
        'Sat': '09:00-19:00',
      },
      createdAt: DateTime(2025, 2, 19),
    ),
    Provider(
      id: 'mock-provider-4',
      userId: 'mock-provider-4-user',
      businessName: 'Serenity Massage & Spa',
      category: 'Massage',
      city: 'Douala',
      countryCode: 'CM',
      quarter: 'Bonanjo',
      bio: 'Deep-tissue, prenatal and hot-stone massage by certified therapists.',
      rating: 4.9,
      reviewCount: 61,
      serviceType: ServiceType.both,
      priceFrom: 15000,
      coverUrl: _img(14),
      avatarUrl: _img(24, width: 240, height: 240),
      isVerified: true,
      isAvailable: true,
      portfolioImages: [_img(50), _img(51), _img(52)],
      workingHours: const {
        'Mon': '10:00-20:00',
        'Tue': '10:00-20:00',
        'Wed': '10:00-20:00',
        'Thu': '10:00-20:00',
        'Fri': '10:00-20:00',
        'Sat': '10:00-20:00',
      },
      createdAt: DateTime(2025, 4, 3),
    ),
    Provider(
      id: 'mock-provider-5',
      userId: 'mock-provider-5-user',
      businessName: 'Gloss Nail Atelier',
      category: 'Nails',
      city: 'Yaoundé',
      countryCode: 'CM',
      quarter: 'Nlongkak',
      bio: 'Gel extensions, chrome finishes and spa pedicures in a bright studio.',
      rating: 4.6,
      reviewCount: 43,
      serviceType: ServiceType.studio,
      priceFrom: 7000,
      coverUrl: _img(15),
      avatarUrl: _img(25, width: 240, height: 240),
      isVerified: false,
      isAvailable: true,
      portfolioImages: [_img(53), _img(54)],
      workingHours: const {
        'Tue': '09:00-19:00',
        'Wed': '09:00-19:00',
        'Thu': '09:00-19:00',
        'Fri': '09:00-19:00',
        'Sat': '09:00-19:00',
      },
      createdAt: DateTime(2025, 5, 21),
    ),
    Provider(
      id: 'mock-provider-6',
      userId: 'mock-provider-6-user',
      businessName: 'Beauty by Adaeze',
      category: 'Makeup',
      city: 'Douala',
      countryCode: 'CM',
      quarter: 'Deido',
      bio: 'Bridal and editorial makeup, plus soft glam lessons at home.',
      rating: 4.8,
      reviewCount: 52,
      serviceType: ServiceType.home,
      priceFrom: 20000,
      coverUrl: _img(16),
      avatarUrl: _img(26, width: 240, height: 240),
      isVerified: true,
      isAvailable: true,
      portfolioImages: [_img(55), _img(56), _img(57)],
      workingHours: const {
        'Mon': '10:00-18:00',
        'Thu': '10:00-18:00',
        'Fri': '10:00-18:00',
        'Sat': '08:00-20:00',
        'Sun': '08:00-16:00',
      },
      createdAt: DateTime(2025, 6, 12),
    ),
    Provider(
      id: 'mock-provider-7',
      userId: 'mock-provider-7-user',
      businessName: 'Home Cuts with Emmanuel',
      category: 'Private Home Barber',
      city: 'Buea',
      countryCode: 'CM',
      quarter: 'Molyko',
      bio: 'I bring the barbershop to your living room — clippers, cape and '
          'clean-up included.',
      rating: 4.5,
      reviewCount: 39,
      serviceType: ServiceType.home,
      priceFrom: 6000,
      coverUrl: _img(17),
      avatarUrl: _img(27, width: 240, height: 240),
      isVerified: false,
      isAvailable: true,
      portfolioImages: [_img(58), _img(59)],
      workingHours: const {
        'Mon': '09:00-18:00',
        'Tue': '09:00-18:00',
        'Wed': '09:00-18:00',
        'Thu': '09:00-18:00',
        'Fri': '09:00-18:00',
      },
      createdAt: DateTime(2025, 8, 30),
    ),
  ];

  static Provider? providerById(String id) {
    for (final provider in providers) {
      if (provider.id == id) return provider;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Services
  // ---------------------------------------------------------------------------

  static final List<Service> services = [
    Service(
      id: 'mock-service-1a',
      providerId: 'mock-provider-1',
      name: 'Knotless braids',
      description: 'Medium-length knotless braids, wash and finish included.',
      price: 15000,
      durationMinutes: 150,
    ),
    Service(
      id: 'mock-service-1b',
      providerId: 'mock-provider-1',
      name: 'Silk press',
      price: 8500,
      durationMinutes: 60,
    ),
    Service(
      id: 'mock-service-2a',
      providerId: 'mock-provider-2',
      name: "Gentleman's cut",
      description: 'Skin fade, line-up and beard trim.',
      price: 5000,
      durationMinutes: 45,
    ),
    Service(
      id: 'mock-service-2b',
      providerId: 'mock-provider-2',
      name: 'Scalp treatment',
      price: 7500,
      durationMinutes: 40,
    ),
    Service(
      id: 'mock-service-3a',
      providerId: 'mock-provider-3',
      name: 'Box braids',
      price: 18000,
      durationMinutes: 210,
    ),
    Service(
      id: 'mock-service-3b',
      providerId: 'mock-provider-3',
      name: 'Kids cornrows',
      price: 12000,
      durationMinutes: 90,
    ),
    Service(
      id: 'mock-service-4a',
      providerId: 'mock-provider-4',
      name: 'Deep-tissue massage',
      description: 'Sixty minutes of full-body deep-tissue work.',
      price: 20000,
      durationMinutes: 60,
    ),
    Service(
      id: 'mock-service-4b',
      providerId: 'mock-provider-4',
      name: 'Hot-stone ritual',
      price: 25000,
      durationMinutes: 75,
    ),
    Service(
      id: 'mock-service-5a',
      providerId: 'mock-provider-5',
      name: 'Gel extensions',
      price: 12000,
      durationMinutes: 90,
    ),
    Service(
      id: 'mock-service-5b',
      providerId: 'mock-provider-5',
      name: 'Spa pedicure',
      price: 7000,
      durationMinutes: 45,
    ),
    Service(
      id: 'mock-service-6a',
      providerId: 'mock-provider-6',
      name: 'Bridal glam',
      price: 45000,
      durationMinutes: 120,
    ),
    Service(
      id: 'mock-service-6b',
      providerId: 'mock-provider-6',
      name: 'Soft glam',
      price: 20000,
      durationMinutes: 75,
    ),
    Service(
      id: 'mock-service-7a',
      providerId: 'mock-provider-7',
      name: 'Home cut & beard',
      price: 6000,
      durationMinutes: 45,
    ),
    Service(
      id: 'mock-service-7b',
      providerId: 'mock-provider-7',
      name: 'Kids home cut',
      price: 4000,
      durationMinutes: 30,
    ),
  ];

  static Service? serviceById(String id) {
    for (final service in services) {
      if (service.id == id) return service;
    }
    return null;
  }

  static List<Service> servicesForProvider(String providerId) => services
      .where((s) => s.providerId == providerId && s.isActive)
      .toList(growable: false);

  /// Demo counterpart of `SupabaseService.searchProviders`: the same filters,
  /// applied in memory.
  static List<Provider> searchProviders({
    String? query,
    String? category,
    String? city,
    String? quarter,
    String? countryCode,
    int? maxPrice,
    int limit = 50,
  }) {
    final q = query?.trim().toLowerCase() ?? '';

    bool matches(Provider p) {
      if (countryCode != null &&
          countryCode.isNotEmpty &&
          p.countryCode != countryCode) {
        return false;
      }
      if (city != null && city.isNotEmpty && p.city != city) return false;
      if (quarter != null && quarter.isNotEmpty && p.quarter != quarter) {
        return false;
      }
      if (category != null && category.isNotEmpty && p.category != category) {
        return false;
      }
      if (maxPrice != null && maxPrice > 0 && p.priceFrom > maxPrice) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.businessName.toLowerCase().contains(q) ||
          p.city.toLowerCase().contains(q) ||
          (p.quarter ?? '').toLowerCase().contains(q) ||
          servicesForProvider(p.id)
              .any((s) => s.name.toLowerCase().contains(q));
    }

    final list = providers.where(matches).toList()
      ..sort((a, b) => b.rating.compareTo(a.rating));
    return list.take(limit).toList();
  }

  // ---------------------------------------------------------------------------
  // Showcase posts
  // ---------------------------------------------------------------------------

  static final Set<String> likedPostIds = {'mock-post-2'};
  static final Set<String> savedPostIds = {'mock-post-1', 'mock-post-4'};

  // Mutable: the demo heart toggles edit this set in place.
  static final Set<String> favoriteProviderIds = {
    'mock-provider-1',
    'mock-provider-4',
  };

  static final Set<String> blockedProviderIds = <String>{};

  static final List<ShowcasePost> _basePosts = [
    ShowcasePost(
      id: 'mock-post-1',
      providerId: 'mock-provider-1',
      serviceId: 'mock-service-1a',
      countryCode: 'CM',
      category: 'Braids',
      imageUrl: _img(101),
      storagePath: 'mock/1.jpg',
      caption: 'Knotless braids, freshly finished in Bonapriso.',
      likesCount: 184,
      createdAt: DateTime.now().subtract(const Duration(hours: 3)),
      provider: providerById('mock-provider-1'),
      service: serviceById('mock-service-1a'),
    ),
    ShowcasePost(
      id: 'mock-post-2',
      providerId: 'mock-provider-2',
      serviceId: 'mock-service-2a',
      countryCode: 'CM',
      category: 'Barber & Scalp',
      imageUrl: _img(102),
      storagePath: 'mock/2.jpg',
      caption: 'Mid fade with a clean line-up — 45 minutes, no waiting.',
      likesCount: 97,
      createdAt: DateTime.now().subtract(const Duration(hours: 7)),
      provider: providerById('mock-provider-2'),
      service: serviceById('mock-service-2a'),
    ),
    ShowcasePost(
      id: 'mock-post-3',
      providerId: 'mock-provider-6',
      serviceId: 'mock-service-6a',
      countryCode: 'CM',
      category: 'Makeup',
      imageUrl: _img(103),
      storagePath: 'mock/3.jpg',
      caption: 'Bridal glam for Sandra’s traditional wedding in Deido.',
      likesCount: 412,
      createdAt: DateTime.now().subtract(const Duration(days: 1, hours: 2)),
      provider: providerById('mock-provider-6'),
      service: serviceById('mock-service-6a'),
    ),
    ShowcasePost(
      id: 'mock-post-4',
      providerId: 'mock-provider-4',
      serviceId: 'mock-service-4b',
      countryCode: 'CM',
      category: 'Massage',
      imageUrl: _img(104),
      storagePath: 'mock/4.jpg',
      caption: 'Hot-stone ritual — the seventy-five minute reset.',
      likesCount: 233,
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
      provider: providerById('mock-provider-4'),
      service: serviceById('mock-service-4b'),
    ),
    ShowcasePost(
      id: 'mock-post-5',
      providerId: 'mock-provider-5',
      serviceId: 'mock-service-5a',
      countryCode: 'CM',
      category: 'Nails',
      imageUrl: _img(105),
      storagePath: 'mock/5.jpg',
      caption: 'Milky chrome set from the Nlongkak studio.',
      likesCount: 158,
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
      provider: providerById('mock-provider-5'),
      service: serviceById('mock-service-5a'),
    ),
    ShowcasePost(
      id: 'mock-post-6',
      providerId: 'mock-provider-3',
      serviceId: 'mock-service-3a',
      countryCode: 'CM',
      category: 'Braids',
      imageUrl: _img(106),
      storagePath: 'mock/6.jpg',
      caption: 'Box braids with a centre part, six-week hold.',
      likesCount: 76,
      createdAt: DateTime.now().subtract(const Duration(days: 4)),
      provider: providerById('mock-provider-3'),
      service: serviceById('mock-service-3a'),
    ),
    ShowcasePost(
      id: 'mock-post-7',
      providerId: 'mock-provider-7',
      serviceId: 'mock-service-7a',
      countryCode: 'CM',
      category: 'Private Home Barber',
      imageUrl: _img(107),
      storagePath: 'mock/7.jpg',
      caption: 'Saturday home cut in Molyko — chair, cape and all.',
      likesCount: 64,
      createdAt: DateTime.now().subtract(const Duration(days: 5)),
      provider: providerById('mock-provider-7'),
      service: serviceById('mock-service-7a'),
    ),
  ];

  /// The demo feed with the current like/save state applied.
  static List<ShowcasePost> feed({
    String? category,
    String? city,
    bool savedOnly = false,
  }) {
    var posts = _basePosts
        .map((post) => post.copyWith(
              likedByMe: likedPostIds.contains(post.id),
              savedByMe: savedPostIds.contains(post.id),
            ))
        .toList();
    if (savedOnly) {
      posts = posts.where((p) => savedPostIds.contains(p.id)).toList();
    }
    if (category != null && category.isNotEmpty && category != 'All') {
      posts = posts.where((p) => p.category == category).toList();
    }
    if (city != null && city.isNotEmpty) {
      posts = posts.where((p) => p.provider?.city == city).toList();
    }
    return posts;
  }

  // ---------------------------------------------------------------------------
  // Bookings
  // ---------------------------------------------------------------------------

  static DateTime _at(int daysFromNow, int hour, [int minute = 0]) {
    final day = DateTime.now().add(Duration(days: daysFromNow));
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  static final List<Booking> bookings = [
    Booking(
      id: 'mock-booking-1',
      clientId: clientId,
      providerId: 'mock-provider-1',
      serviceIds: const ['mock-service-1a'],
      scheduledAt: _at(2, 10),
      status: BookingStatus.confirmed,
      totalPriceFcfa: 15000,
      notes: 'Please use the soft hold gel.',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
      respondedAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    Booking(
      id: 'mock-booking-2',
      clientId: clientId,
      providerId: 'mock-provider-2',
      serviceIds: const ['mock-service-2a', 'mock-service-2b'],
      scheduledAt: _at(5, 16, 30),
      status: BookingStatus.pending,
      totalPriceFcfa: 12500,
      createdAt: DateTime.now().subtract(const Duration(hours: 5)),
    ),
    Booking(
      id: 'mock-booking-3',
      clientId: clientId,
      providerId: 'mock-provider-4',
      serviceIds: const ['mock-service-4a'],
      scheduledAt: _at(-9, 15),
      status: BookingStatus.completed,
      totalPriceFcfa: 20000,
      createdAt: DateTime.now().subtract(const Duration(days: 12)),
      arrivedAt: _at(-9, 14, 55),
      startedAt: _at(-9, 15, 5),
      completedAt: _at(-9, 16, 10),
    ),
    Booking(
      id: 'mock-booking-4',
      clientId: clientId,
      providerId: 'mock-provider-3',
      serviceIds: const ['mock-service-3b'],
      scheduledAt: _at(-24, 11),
      status: BookingStatus.completed,
      totalPriceFcfa: 12000,
      createdAt: DateTime.now().subtract(const Duration(days: 27)),
      completedAt: _at(-24, 12, 40),
    ),
    Booking(
      id: 'mock-booking-5',
      clientId: clientId,
      providerId: 'mock-provider-5',
      serviceIds: const ['mock-service-5b'],
      scheduledAt: _at(-40, 13),
      status: BookingStatus.cancelled,
      totalPriceFcfa: 7000,
      createdAt: DateTime.now().subtract(const Duration(days: 43)),
    ),
    // Incoming requests for the provider demo workspace.
    Booking(
      id: 'mock-booking-6',
      clientId: 'mock-client-ava',
      providerId: 'mock-provider-1',
      serviceIds: const ['mock-service-1b'],
      scheduledAt: _at(1, 9, 30),
      status: BookingStatus.pending,
      totalPriceFcfa: 8500,
      notes: 'First time — I have shoulder-length hair.',
      createdAt: DateTime.now().subtract(const Duration(minutes: 40)),
    ),
    Booking(
      id: 'mock-booking-7',
      clientId: 'mock-client-lea',
      providerId: 'mock-provider-1',
      serviceIds: const ['mock-service-1a', 'mock-service-1b'],
      scheduledAt: _at(3, 14),
      status: BookingStatus.confirmed,
      totalPriceFcfa: 23500,
      createdAt: DateTime.now().subtract(const Duration(hours: 9)),
      respondedAt: DateTime.now().subtract(const Duration(hours: 8)),
    ),
    // Already-confirmed visit for today, so the provider dashboard and the
    // calendar's default (today) selection both have content in the demo.
    Booking(
      id: 'mock-booking-9',
      clientId: 'mock-client-nadia',
      providerId: 'mock-provider-1',
      serviceIds: const ['mock-service-1b'],
      scheduledAt: _at(0, 15, 30),
      status: BookingStatus.confirmed,
      totalPriceFcfa: 8500,
      notes: 'Silk press before the wedding rehearsal.',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
      respondedAt: DateTime.now().subtract(const Duration(hours: 20)),
    ),
    Booking(
      id: 'mock-booking-8',
      clientId: 'mock-client-nadia',
      providerId: 'mock-provider-1',
      serviceIds: const ['mock-service-1b'],
      scheduledAt: _at(-4, 11),
      status: BookingStatus.completed,
      totalPriceFcfa: 8500,
      createdAt: DateTime.now().subtract(const Duration(days: 7)),
      completedAt: _at(-4, 12, 5),
    ),
  ];

  static final Set<String> reviewedBookingIds = {'mock-booking-4'};

  // ---------------------------------------------------------------------------
  // Messages
  // ---------------------------------------------------------------------------

  static final List<Message> messages = [
    Message(
      id: 'mock-message-1',
      clientId: clientId,
      providerId: 'mock-provider-1',
      senderId: clientId,
      body: 'Hi! Do you have a slot on Saturday morning for knotless braids?',
      createdAt: DateTime.now().subtract(const Duration(days: 1, hours: 4)),
    ),
    Message(
      id: 'mock-message-2',
      clientId: clientId,
      providerId: 'mock-provider-1',
      senderId: 'mock-provider-1-user',
      body: 'Hello Aïcha — yes, 9:30 works. Medium or small braids?',
      createdAt: DateTime.now().subtract(const Duration(days: 1, hours: 3)),
    ),
    Message(
      id: 'mock-message-3',
      clientId: clientId,
      providerId: 'mock-provider-1',
      senderId: clientId,
      body: 'Medium please. I booked the 10:00 confirmation you sent.',
      createdAt: DateTime.now().subtract(const Duration(days: 1, hours: 2)),
    ),
    Message(
      id: 'mock-message-4',
      clientId: clientId,
      providerId: 'mock-provider-1',
      senderId: 'mock-provider-1-user',
      body: 'Perfect, see you then — I’ll have the soft hold gel ready. 💛',
      createdAt: DateTime.now().subtract(const Duration(hours: 6)),
    ),
    Message(
      id: 'mock-message-5',
      clientId: clientId,
      providerId: 'mock-provider-2',
      senderId: 'mock-provider-2-user',
      body: 'Your fade is confirmed for Thursday at 4:30, Aïcha.',
      createdAt: DateTime.now().subtract(const Duration(hours: 20)),
    ),
    Message(
      id: 'mock-message-6',
      clientId: clientId,
      providerId: 'mock-provider-2',
      senderId: clientId,
      body: 'Thank you! Can you keep the top a little longer this time?',
      createdAt: DateTime.now().subtract(const Duration(hours: 18)),
    ),
    Message(
      id: 'mock-message-7',
      clientId: 'mock-client-ava',
      providerId: 'mock-provider-1',
      senderId: 'mock-client-ava',
      body: 'Hello! Is the silk press still 8 500 for tomorrow?',
      createdAt: DateTime.now().subtract(const Duration(minutes: 25)),
    ),
  ];

  // ---------------------------------------------------------------------------
  // Reviews & provider stats
  // ---------------------------------------------------------------------------

  static final List<Map<String, dynamic>> reviews = [
    {
      'id': 'mock-review-1',
      'rating': 5,
      'comment': 'The braids lasted six weeks and the studio is spotless.',
      'created_at': DateTime.now().subtract(const Duration(days: 6)).toIso8601String(),
      'client_id': 'mock-client-lea',
      'profiles': {'full_name': 'Léa Fotso', 'avatar_url': _img(33, width: 240, height: 240)},
    },
    {
      'id': 'mock-review-2',
      'rating': 5,
      'comment': 'Painless, quick and exactly the style I asked for.',
      'created_at': DateTime.now().subtract(const Duration(days: 19)).toIso8601String(),
      'client_id': 'mock-client-nadia',
      'profiles': {'full_name': 'Nadia Tchoumi', 'avatar_url': _img(34, width: 240, height: 240)},
    },
    {
      'id': 'mock-review-3',
      'rating': 4,
      'comment': 'Lovely result. Ran a little over time but worth it.',
      'created_at': DateTime.now().subtract(const Duration(days: 34)).toIso8601String(),
      'client_id': 'mock-client-ava',
      'profiles': {'full_name': 'Ava Mbappé', 'avatar_url': _img(32, width: 240, height: 240)},
    },
  ];
}
