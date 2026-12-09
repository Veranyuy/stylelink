import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/config/country_config.dart';
import '../models/showcase_post.dart';
import '../services/deep_link_service.dart';
import 'liquid_glass_price_badge.dart';

/// One image-first look in the showcase feed. Deliberately has no stories,
/// comments or video — just the look, its price, and a direct booking CTA.
class ShowcasePostCard extends StatelessWidget {
  const ShowcasePostCard({
    super.key,
    required this.post,
    required this.onOpen,
    required this.onLike,
    required this.onSave,
    required this.onBook,
    required this.onViewProfile,
  });

  final ShowcasePost post;
  final VoidCallback onOpen;
  final VoidCallback onLike;
  final VoidCallback onSave;
  final VoidCallback onBook;
  final VoidCallback onViewProfile;

  @override
  Widget build(BuildContext context) {
    final provider = post.provider;
    final price = CountryConfig.forCode(post.countryCode).money(post.price);
    final location = [
      if (provider?.quarter != null && provider!.quarter!.isNotEmpty)
        provider.quarter!,
      if (provider?.city != null && provider!.city.isNotEmpty) provider.city,
    ].join(', ');

    // Isolated so feed scrolling never repaints the whole list.
    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                _ProviderAvatar(provider: provider, radius: 21),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              provider?.businessName ?? 'StyleLink provider',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (provider?.isVerified == true) ...[
                            const SizedBox(width: 5),
                            const Icon(
                              Icons.verified_rounded,
                              size: 16,
                              color: Color(0xFF3FBF7F),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: Color(0xFFFFB93F),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            (provider?.rating ?? 0).toStringAsFixed(1),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (location.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '· $location',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onViewProfile,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFF4665C),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('View Profile'),
                ),
              ],
            ),
          ),
          Semantics(
            image: true,
            label:
                '${post.category} look by ${provider?.businessName ?? 'provider'}',
            button: true,
            child: GestureDetector(
              onTap: onOpen,
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl: post.imageUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        color: const Color(0xFFF3EFEA),
                        child: const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFF4665C),
                          ),
                        ),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        color: const Color(0xFFF3EFEA),
                        child: const Icon(
                          Icons.broken_image_outlined,
                          size: 40,
                          color: Color(0xFF9A95A3),
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 90,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0x99000000)],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      bottom: 14,
                      child: LiquidGlassPriceBadge(label: price),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 14,
                      child: _FrostedCategoryChip(label: post.category),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: FilledButton(
              onPressed: onBook,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF4665C),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.calendar_month_rounded, size: 18),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      'Book Appointment • $price',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Icon(Icons.chevron_right_rounded, size: 20),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                _Action(
                  icon: post.likedByMe
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: post.likedByMe
                      ? const Color(0xFFF4665C)
                      : const Color(0xFF5F5A68),
                  label: '${post.likesCount}',
                  onTap: onLike,
                ),
                _Action(
                  icon: Icons.share_outlined,
                  color: const Color(0xFF5F5A68),
                  label: 'Share',
                  onTap: () => _share(context),
                ),
                const Spacer(),
                _Action(
                  icon: post.savedByMe
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: post.savedByMe
                      ? const Color(0xFF9E86E6)
                      : const Color(0xFF5F5A68),
                  label: post.savedByMe ? 'Saved' : 'Save',
                  onTap: onSave,
                ),
              ],
            ),
          ),
          // Hairline separation instead of a boxed card border.
          Container(
            height: 1,
            color: Colors.black.withValues(alpha: .08),
          ),
        ],
      ),
    );
  }

  Future<void> _share(BuildContext context) async {
    final text = DeepLinkService.instance.postShareText(
      postId: post.id,
      businessName: post.provider?.businessName ?? 'StyleLink provider',
      category: post.category,
      city: post.provider?.city,
    );
    await SharePlus.instance.share(ShareParams(text: text));
  }
}

/// Dark frosted pill matching the price badge on the opposite corner.
class _FrostedCategoryChip extends StatelessWidget {
  const _FrostedCategoryChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(999);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: .42),
            borderRadius: radius,
            border: Border.all(
              color: Colors.white.withValues(alpha: .25),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProviderAvatar extends StatelessWidget {
  const _ProviderAvatar({required this.provider, required this.radius});

  final dynamic provider;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = provider?.avatarUrl as String?;
    if (url != null && url.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: CachedNetworkImageProvider(url),
        backgroundColor: const Color(0xFF9E86E6),
      );
    }
    final name = (provider?.businessName as String?) ?? '?';
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF9E86E6),
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
