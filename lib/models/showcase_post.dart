import '../models/provider.dart';
import '../models/service.dart';

/// A provider's single active visual spotlight, joined with its provider and
/// priced service for the showcase feed.
class ShowcasePost {
  const ShowcasePost({
    required this.id,
    required this.providerId,
    required this.serviceId,
    required this.countryCode,
    required this.category,
    required this.imageUrl,
    required this.storagePath,
    this.caption,
    this.likesCount = 0,
    this.createdAt,
    this.provider,
    this.service,
    this.likedByMe = false,
    this.savedByMe = false,
  });

  final String id;
  final String providerId;
  final String serviceId;
  final String countryCode;
  final String category;
  final String imageUrl;
  final String storagePath;
  final String? caption;
  final int likesCount;
  final DateTime? createdAt;
  final Provider? provider;
  final Service? service;
  final bool likedByMe;
  final bool savedByMe;

  int get price => service?.price ?? provider?.priceFrom ?? 0;

  factory ShowcasePost.fromJson(Map<String, dynamic> json) {
    final providerJson = json['providers'];
    final serviceJson = json['services'];
    return ShowcasePost(
      id: json['id'] as String,
      providerId: json['provider_id'] as String,
      serviceId: json['service_id'] as String,
      countryCode: json['country_code'] as String? ?? 'CM',
      category: json['category'] as String? ?? '',
      imageUrl: json['image_url'] as String? ?? '',
      storagePath: json['storage_path'] as String? ?? '',
      caption: json['caption'] as String?,
      likesCount: _asInt(json['likes_count']),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      provider: providerJson is Map
          ? Provider.fromJson(Map<String, dynamic>.from(providerJson))
          : null,
      service: serviceJson is Map
          ? Service.fromJson(Map<String, dynamic>.from(serviceJson))
          : null,
    );
  }

  ShowcasePost copyWith({
    int? likesCount,
    bool? likedByMe,
    bool? savedByMe,
    Provider? provider,
    Service? service,
  }) {
    return ShowcasePost(
      id: id,
      providerId: providerId,
      serviceId: serviceId,
      countryCode: countryCode,
      category: category,
      imageUrl: imageUrl,
      storagePath: storagePath,
      caption: caption,
      likesCount: likesCount ?? this.likesCount,
      createdAt: createdAt,
      provider: provider ?? this.provider,
      service: service ?? this.service,
      likedByMe: likedByMe ?? this.likedByMe,
      savedByMe: savedByMe ?? this.savedByMe,
    );
  }

  static int _asInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
