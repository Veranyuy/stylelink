import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/country_config.dart';
import '../models/showcase_post.dart';
import 'mock_data.dart';

/// Reads and writes the one-active-spotlight-per-provider showcase.
class ShowcaseService {
  ShowcaseService._();
  static final ShowcaseService instance = ShowcaseService._();

  SupabaseClient get _db => Supabase.instance.client;
  static const _bucket = 'showcase_posts';
  static const maxCaptionLength = 140;
  static const _maxWidth = 1080;
  static const _jpegQuality = 75;

  String _countryCode(String? code) => CountryConfig.forCode(code).code;

  Future<List<ShowcasePost>> fetchFeed({
    String? countryCode,
    String? category,
    String? city,
    bool savedOnly = false,
  }) async {
    if (MockData.enabled) {
      return MockData.feed(
        category: category,
        city: city,
        savedOnly: savedOnly,
      );
    }
    final user = _db.auth.currentUser;
    final country = _countryCode(countryCode);

    List<String>? savedIds;
    if (savedOnly) {
      if (user == null) return const [];
      final saved = await _db
          .from('saved_posts')
          .select('post_id')
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      savedIds = saved.map((row) => row['post_id'].toString()).toList();
      if (savedIds.isEmpty) return const [];
    }

    var query = _db
        .from('showcase_posts')
        .select('*, providers(*), services(*)')
        .eq('country_code', country);

    if (category != null && category.isNotEmpty && category != 'All') {
      query = query.eq('category', category);
    }
    if (savedIds != null) {
      query = query.inFilter('id', savedIds);
    }

    final rows = await query.order('created_at', ascending: false).limit(60);
    var posts = rows.map(ShowcasePost.fromJson).toList();

    if (city != null && city.isNotEmpty) {
      posts =
          posts.where((p) => p.provider?.city == city).toList(growable: false);
    }
    if (posts.isEmpty || user == null) return posts;

    final ids = posts.map((p) => p.id).toList();
    final likes = await _db
        .from('post_likes')
        .select('post_id')
        .eq('user_id', user.id)
        .inFilter('post_id', ids);
    final saves = await _db
        .from('saved_posts')
        .select('post_id')
        .eq('user_id', user.id)
        .inFilter('post_id', ids);
    final likedIds = likes.map((r) => r['post_id'].toString()).toSet();
    final savedSet = saves.map((r) => r['post_id'].toString()).toSet();

    return posts
        .map((p) => p.copyWith(
              likedByMe: likedIds.contains(p.id),
              savedByMe: savedSet.contains(p.id),
            ))
        .toList(growable: false);
  }

  Future<ShowcasePost?> fetchMyPost(String providerId) async {
    if (MockData.enabled) {
      for (final post in MockData.feed()) {
        if (post.providerId == providerId) return post;
      }
      return null;
    }
    final rows = await _db
        .from('showcase_posts')
        .select('*, providers(*), services(*)')
        .eq('provider_id', providerId)
        .limit(1);
    if (rows.isEmpty) return null;
    return ShowcasePost.fromJson(rows.first);
  }

  /// Toggles a like and returns the authoritative count when possible.
  Future<int> toggleLike(ShowcasePost post) async {
    if (MockData.enabled) {
      if (!MockData.likedPostIds.remove(post.id)) {
        MockData.likedPostIds.add(post.id);
        return post.likesCount + 1;
      }
      return (post.likesCount - 1).clamp(0, 1 << 31).toInt();
    }
    final user = _db.auth.currentUser;
    if (user == null) throw const AuthException('Sign in to like looks.');
    final table = _db.from('post_likes');
    if (post.likedByMe) {
      await table.delete().eq('user_id', user.id).eq('post_id', post.id);
      return (post.likesCount - 1).clamp(0, 1 << 31).toInt();
    }
    await table.insert({
      'user_id': user.id,
      'post_id': post.id,
    });
    return post.likesCount + 1;
  }

  Future<void> toggleSaved(ShowcasePost post) async {
    if (MockData.enabled) {
      if (!MockData.savedPostIds.remove(post.id)) {
        MockData.savedPostIds.add(post.id);
      }
      return;
    }
    final user = _db.auth.currentUser;
    if (user == null) throw const AuthException('Sign in to save looks.');
    final table = _db.from('saved_posts');
    if (post.savedByMe) {
      await table.delete().eq('user_id', user.id).eq('post_id', post.id);
    } else {
      await table.insert({
        'user_id': user.id,
        'post_id': post.id,
      });
    }
  }

  /// Compresses to a max 1080px width JPEG at roughly 75% quality.
  Future<Uint8List> compressImage(Uint8List original) async {
    final decoded = img.decodeImage(original);
    if (decoded == null) throw const FormatException('Unsupported image');
    final resized = decoded.width > _maxWidth
        ? img.copyResize(
            decoded,
            width: _maxWidth,
            interpolation: img.Interpolation.linear,
          )
        : decoded;
    return Uint8List.fromList(img.encodeJpg(resized, quality: _jpegQuality));
  }

  /// Uploads a new compressed image, replaces the provider's single row, then
  /// removes the previous storage object. New uploads are cleaned up if the
  /// database replacement fails.
  Future<ShowcasePost> publish({
    required String providerId,
    required String serviceId,
    required String countryCode,
    required String category,
    required Uint8List imageBytes,
    String? caption,
    ShowcasePost? previous,
  }) async {
    final user = _db.auth.currentUser;
    if (user == null) throw const AuthException('Sign in to publish a look.');
    if (caption != null && caption.trim().length > maxCaptionLength) {
      throw ArgumentError(
          'Caption must be $maxCaptionLength characters or fewer.');
    }

    final compressed = await compressImage(imageBytes);
    final path =
        '${user.id}/spotlight_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final storage = _db.storage.from(_bucket);

    try {
      await storage.uploadBinary(
        path,
        compressed,
        fileOptions: const FileOptions(
          upsert: false,
          contentType: 'image/jpeg',
        ),
      );
      final imageUrl = storage.getPublicUrl(path);

      final row = await _db.rpc('publish_showcase_post', params: {
        'p_service_id': serviceId,
        'p_country_code': _countryCode(countryCode),
        'p_category': category,
        'p_image_url': imageUrl,
        'p_storage_path': path,
        'p_caption': caption?.trim().isEmpty == true ? null : caption?.trim(),
      });

      final post = ShowcasePost.fromJson(Map<String, dynamic>.from(row as Map));

      if (previous != null &&
          previous.storagePath.isNotEmpty &&
          previous.storagePath != path) {
        try {
          await storage.remove([previous.storagePath]);
        } catch (error) {
          debugPrint('Old showcase image could not be removed: $error');
        }
      }
      return post;
    } catch (_) {
      try {
        await storage.remove([path]);
      } catch (error) {
        debugPrint('Orphan showcase upload cleanup failed: $error');
      }
      rethrow;
    }
  }

  Future<void> deletePost(String postId) async {
    final path = await _db.rpc('delete_showcase_post', params: {
      'p_post_id': postId,
    });
    if (path is String && path.isNotEmpty) {
      await _db.storage.from(_bucket).remove([path]);
    }
  }
}
