import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/country_config.dart';
import '../../models/showcase_post.dart';
import '../../services/deep_link_service.dart';
import '../../services/showcase_service.dart';

/// Full-screen vertical PageView for inspecting spotlight images up close.
class FullScreenShowcaseView extends StatefulWidget {
  const FullScreenShowcaseView({
    super.key,
    required this.posts,
    required this.initialIndex,
    required this.onBook,
  });

  final List<ShowcasePost> posts;
  final int initialIndex;
  final ValueChanged<ShowcasePost> onBook;

  @override
  State<FullScreenShowcaseView> createState() => _FullScreenShowcaseViewState();
}

class _FullScreenShowcaseViewState extends State<FullScreenShowcaseView> {
  late final PageController _controller =
      PageController(initialPage: widget.initialIndex);
  late final List<ShowcasePost> _posts = [...widget.posts];
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  ShowcasePost get _post => _posts[_index];

  Future<void> _toggleLike() async {
    final current = _post;
    final optimistic = current.copyWith(
      likedByMe: !current.likedByMe,
      likesCount:
          (current.likesCount + (current.likedByMe ? -1 : 1)).clamp(0, 1 << 31),
    );
    setState(() => _posts[_index] = optimistic);
    try {
      final count = await ShowcaseService.instance.toggleLike(current);
      if (!mounted) return;
      setState(() {
        _posts[_index] = _posts[_index].copyWith(
          likesCount: count,
          likedByMe: !current.likedByMe,
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _posts[_index] = current);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update like: $error')),
      );
    }
  }

  Future<void> _toggleSave() async {
    final current = _post;
    setState(() {
      _posts[_index] = current.copyWith(savedByMe: !current.savedByMe);
    });
    try {
      await ShowcaseService.instance.toggleSaved(current);
    } catch (error) {
      if (!mounted) return;
      setState(() => _posts[_index] = current);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update saved look: $error')),
      );
    }
  }

  Future<void> _share() async {
    final post = _post;
    await SharePlus.instance.share(
      ShareParams(
        text: DeepLinkService.instance.postShareText(
          postId: post.id,
          businessName: post.provider?.businessName ?? 'StyleLink provider',
          category: post.category,
          city: post.provider?.city,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            scrollDirection: Axis.vertical,
            itemCount: _posts.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => _ShowcasePage(
              post: _posts[i],
              onLike: _toggleLike,
              onShare: _share,
              onSave: _toggleSave,
              onBook: () => widget.onBook(_posts[i]),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black45,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${_index + 1} / ${_posts.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShowcasePage extends StatelessWidget {
  const _ShowcasePage({
    required this.post,
    required this.onLike,
    required this.onShare,
    required this.onSave,
    required this.onBook,
  });

  final ShowcasePost post;
  final VoidCallback onLike;
  final VoidCallback onShare;
  final VoidCallback onSave;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final provider = post.provider;
    final price = CountryConfig.forCode(post.countryCode).money(post.price);
    final location = [
      if (provider?.quarter != null && provider!.quarter!.isNotEmpty)
        provider.quarter!,
      if (provider?.city != null && provider!.city.isNotEmpty) provider.city,
    ].join(', ');

    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: post.imageUrl,
          fit: BoxFit.cover,
          placeholder: (_, __) => const ColoredBox(
            color: Color(0xFF17131E),
            child: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          ),
          errorWidget: (_, __, ___) => const ColoredBox(
            color: Color(0xFF17131E),
            child: Icon(
              Icons.broken_image_outlined,
              size: 54,
              color: Colors.white54,
            ),
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 360,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xF2000000)],
              ),
            ),
          ),
        ),
        Positioned(
          right: 14,
          bottom: 190,
          child: Column(
            children: [
              _ViewerAction(
                icon: post.likedByMe
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                label: '${post.likesCount}',
                color: post.likedByMe ? const Color(0xFFFF6B6B) : Colors.white,
                onTap: onLike,
              ),
              const SizedBox(height: 20),
              _ViewerAction(
                icon: Icons.share_rounded,
                label: 'Share',
                onTap: onShare,
              ),
              const SizedBox(height: 20),
              _ViewerAction(
                icon: post.savedByMe
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                label: post.savedByMe ? 'Saved' : 'Save',
                color: post.savedByMe ? const Color(0xFFC4B5FD) : Colors.white,
                onTap: onSave,
              ),
            ],
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 28,
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 21,
                      backgroundColor: const Color(0xFF9E86E6),
                      backgroundImage: provider?.avatarUrl?.isNotEmpty == true
                          ? CachedNetworkImageProvider(provider!.avatarUrl!)
                          : null,
                      child: provider?.avatarUrl?.isNotEmpty == true
                          ? null
                          : Text(
                              ((provider?.businessName ?? '?').isEmpty
                                      ? '?'
                                      : provider!.businessName)
                                  .substring(0, 1)
                                  .toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  provider?.businessName ??
                                      'StyleLink provider',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (provider?.isVerified == true) ...[
                                const SizedBox(width: 5),
                                const Icon(
                                  Icons.verified_rounded,
                                  color: Color(0xFF76E6A9),
                                  size: 17,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              if (location.isNotEmpty) ...[
                                Flexible(
                                  child: Text(
                                    location,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const Text(
                                  ' · ',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              const Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: Color(0xFFFFB93F),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                (provider?.rating ?? 0).toStringAsFixed(1),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (post.caption != null && post.caption!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    post.caption!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onBook,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF4665C),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    child: Text('Book Appointment • $price'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ViewerAction extends StatelessWidget {
  const _ViewerAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .45),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 23),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
