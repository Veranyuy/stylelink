import 'package:flutter/material.dart';

import '../../core/config/country_config.dart';
import '../../models/showcase_post.dart';
import '../../services/showcase_service.dart';
import '../../services/supabase_service.dart';
import '../widgets/state_views.dart';
import 'full_screen_showcase_view.dart';
import 'provider_detail_screen.dart';
import '../../widgets/showcase_post_card.dart';

/// Image-first landing feed. The provider directory remains a separate tab.
class ShowcaseFeedScreen extends StatefulWidget {
  const ShowcaseFeedScreen({
    super.key,
    this.savedOnly = false,
    this.onBookingCreated,
  });

  final bool savedOnly;
  final VoidCallback? onBookingCreated;

  @override
  State<ShowcaseFeedScreen> createState() => _ShowcaseFeedScreenState();
}

class _ShowcaseFeedScreenState extends State<ShowcaseFeedScreen> {
  static const _categories = [
    'All',
    'Braids',
    'Barber & Scalp',
    'Massage',
    'Nails',
    'Makeup',
    'Scalp & Bump Treatment',
    'Private Home Barber',
  ];

  final _service = ShowcaseService.instance;
  List<ShowcasePost> _posts = const [];
  String _category = 'All';
  String? _city;
  String _countryCode = CountryConfig.current.code;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final profile = await SupabaseService.instance.fetchCurrentProfile();
      if (profile != null) {
        CountryConfig.use(profile.countryCode);
        _countryCode = CountryConfig.current.code;
      }
      final posts = await _service.fetchFeed(
        countryCode: _countryCode,
        category: _category,
        city: _city,
        savedOnly: widget.savedOnly,
      );
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  void _replace(ShowcasePost updated) {
    setState(() {
      _posts = [
        for (final post in _posts) post.id == updated.id ? updated : post,
      ];
    });
  }

  Future<void> _toggleLike(ShowcasePost post) async {
    final optimistic = post.copyWith(
      likedByMe: !post.likedByMe,
      likesCount:
          (post.likesCount + (post.likedByMe ? -1 : 1)).clamp(0, 1 << 31),
    );
    _replace(optimistic);
    try {
      final count = await _service.toggleLike(post);
      if (!mounted) return;
      _replace(optimistic.copyWith(likesCount: count));
    } catch (error) {
      if (!mounted) return;
      _replace(post);
      _snack('Could not update like: $error');
    }
  }

  Future<void> _toggleSave(ShowcasePost post) async {
    final optimistic = post.copyWith(savedByMe: !post.savedByMe);
    _replace(optimistic);
    try {
      await _service.toggleSaved(post);
      if (!mounted) return;
      if (widget.savedOnly && !optimistic.savedByMe) {
        setState(() => _posts = _posts.where((p) => p.id != post.id).toList());
      }
    } catch (error) {
      if (!mounted) return;
      _replace(post);
      _snack('Could not update saved look: $error');
    }
  }

  Future<void> _openViewer(int index) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullScreenShowcaseView(
          posts: _posts,
          initialIndex: index,
          onBook: _book,
        ),
      ),
    );
    if (mounted) _load(showSpinner: false);
  }

  Future<void> _book(ShowcasePost post) async {
    Navigator.of(context).popUntil((route) => route.isFirst);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProviderDetailScreen(
          providerId: post.providerId,
          initialServiceId: post.serviceId,
          onBookingCreated: widget.onBookingCreated,
        ),
      ),
    );
  }

  Future<void> _openProvider(ShowcasePost post) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProviderDetailScreen(
          providerId: post.providerId,
          onBookingCreated: widget.onBookingCreated,
        ),
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = CountryConfig.forCode(_countryCode);
    final cities = config.cities;
    final activeCity = _city != null && cities.contains(_city) ? _city : null;
    final filtered = _category != 'All' || activeCity != null;
    final emptyTitle = widget.savedOnly
        ? (filtered ? 'No saved looks match' : 'Your shortlist is empty')
        : 'No looks in this category yet';
    final emptySubtitle = widget.savedOnly
        ? (filtered
              ? 'Try another category or city, or clear the filters.'
              : 'Tap the bookmark on a look to keep it here for later.')
        : 'Try another category or city. Providers publish one '
              'active spotlight at a time.';

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => _load(showSpinner: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 28),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.savedOnly ? 'Saved Looks' : 'Styles',
                              style: const TextStyle(
                                fontSize: 27,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.8,
                                color: Color(0xFF211D28),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.savedOnly
                                  ? 'Your weekend booking shortlist'
                                  : 'Real looks near you · Book the exact style',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x14F4665C),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          config.currencySymbol,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFF4665C),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final category = _categories[i];
                        final active = category == _category;
                        return ChoiceChip(
                          label: Text(category),
                          selected: active,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() => _category = category);
                            _load();
                          },
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color:
                                active ? Colors.white : const Color(0xFF5F5A68),
                          ),
                          selectedColor: const Color(0xFFF4665C),
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: active
                                ? const Color(0xFFF4665C)
                                : const Color(0x1A000000),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.place_outlined,
                        size: 17,
                        color: Color(0xFFF4665C),
                      ),
                      const SizedBox(width: 5),
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          value: activeCity,
                          hint: const Text(
                            'All cities',
                            style: TextStyle(fontSize: 12.5),
                          ),
                          icon: const Icon(Icons.expand_more, size: 18),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF4B4552),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('All cities'),
                            ),
                            for (final city in cities)
                              DropdownMenuItem<String?>(
                                value: city,
                                child: Text(city),
                              ),
                          ],
                          onChanged: (value) {
                            setState(() => _city = value);
                            _load();
                          },
                        ),
                      ),
                      const Spacer(),
                      if (_posts.isNotEmpty)
                        Text(
                          '${_posts.length} looks',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: _FeedSkeleton(),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ErrorRetry(
                  message: 'Could not load the showcase.\n$_error',
                  onRetry: _load,
                ),
              )
            else if (_posts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: EmptyState(
                  icon: widget.savedOnly
                      ? Icons.bookmark_border_rounded
                      : Icons.photo_library_outlined,
                  title: emptyTitle,
                  subtitle: emptySubtitle,
                ),
              )
            else
              // Full-bleed: the card owns its own padding so the photo can run
              // flush to both viewport edges.
              for (var i = 0; i < _posts.length; i++)
                ShowcasePostCard(
                  post: _posts[i],
                  onOpen: () => _openViewer(i),
                  onLike: () => _toggleLike(_posts[i]),
                  onSave: () => _toggleSave(_posts[i]),
                  onBook: () => _book(_posts[i]),
                  onViewProfile: () => _openProvider(_posts[i]),
                ),
          ],
        ),
      ),
    );
  }
}

class _FeedSkeleton extends StatelessWidget {
  const _FeedSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 2; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 20),
            height: 430,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(22),
            ),
          ),
      ],
    );
  }
}
