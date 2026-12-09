import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/config/country_config.dart';
import '../../models/provider.dart';
import '../../models/service.dart';
import '../../models/showcase_post.dart';
import '../../services/showcase_service.dart';
import '../../services/supabase_service.dart';
import '../widgets/state_views.dart';

/// Provider-facing editor for the single active spotlight post.
class ProviderSpotlightScreen extends StatefulWidget {
  const ProviderSpotlightScreen({super.key, required this.provider});

  final Provider provider;

  @override
  State<ProviderSpotlightScreen> createState() =>
      _ProviderSpotlightScreenState();
}

class _ProviderSpotlightScreenState extends State<ProviderSpotlightScreen> {
  static const _categories = [
    'Braids',
    'Barber & Scalp',
    'Massage',
    'Nails',
    'Makeup',
    'Scalp & Bump Treatment',
    'Private Home Barber',
  ];

  final _caption = TextEditingController();
  final _picker = ImagePicker();
  final _showcase = ShowcaseService.instance;

  List<Service> _services = const [];
  ShowcasePost? _current;
  String? _serviceId;
  String _category = _categories.first;
  Uint8List? _imageBytes;
  bool _loading = true;
  bool _publishing = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final services = await SupabaseService.instance
          .fetchServicesForProvider(widget.provider.id);
      final current = await _showcase.fetchMyPost(widget.provider.id);
      if (!mounted) return;
      setState(() {
        _services = services;
        _current = current;
        final currentService = current?.serviceId;
        _serviceId = currentService != null &&
                services.any((service) => service.id == currentService)
            ? currentService
            : (services.isNotEmpty ? services.first.id : null);
        _category = current?.category ?? _categories.first;
        _caption.text = current?.caption ?? '';
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        imageQuality: 92,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _imageBytes = bytes);
    } catch (error) {
      if (!mounted) return;
      _snack('Could not open the photo picker: $error');
    }
  }

  Future<void> _publish() async {
    if (_serviceId == null) {
      _snack('Add an active service before publishing a spotlight.');
      return;
    }
    if (_imageBytes == null) {
      _snack('Choose a photo for your spotlight.');
      return;
    }
    if (_current != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(
            Icons.swap_horiz_rounded,
            color: Color(0xFFF4665C),
            size: 38,
          ),
          title: const Text('Replace active showcase?'),
          content: const Text(
            'You already have an active showcase post. Publishing this will '
            'replace your previous post. Continue?',
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF4665C),
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _publishing = true);
    try {
      final post = await _showcase.publish(
        providerId: widget.provider.id,
        serviceId: _serviceId!,
        countryCode: widget.provider.countryCode,
        category: _category,
        imageBytes: _imageBytes!,
        caption: _caption.text,
        previous: _current,
      );
      if (!mounted) return;
      setState(() => _current = post);
      _snack('Spotlight published — it is now live in the Styles feed.');
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      _snack('Could not publish spotlight: $error');
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Spotlight Post'),
        centerTitle: false,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorRetry(
                  message: 'Could not load your spotlight.\n$_error',
                  onRetry: _load,
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0x14F4665C),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0x33F4665C)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.bolt_rounded,
                            color: Color(0xFFF4665C),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'One active spotlight per provider. Publishing '
                              'a new look replaces the old image, resets likes, '
                              'and removes the previous file from storage.',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.45,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_current != null) ...[
                      const Text(
                        'Current live look',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: AspectRatio(
                          aspectRatio: 4 / 5,
                          child: CachedNetworkImage(
                            imageUrl: _current!.imageUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: Colors.grey.shade200,
                            ),
                            errorWidget: (_, __, ___) => Container(
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    const Text(
                      'New image',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _publishing ? null : _pickImage,
                      child: Container(
                        height: 220,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F4EF),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0x22000000)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _imageBytes != null
                            ? Image.memory(
                                _imageBytes!,
                                fit: BoxFit.cover,
                                width: double.infinity,
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 40,
                                    color: Color(0xFFF4665C),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Choose a vertical photo',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Compressed to 1080px width · JPEG 75%',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Link to service',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_services.isEmpty)
                      const EmptyState(
                        icon: Icons.content_cut_outlined,
                        title: 'Add a service first',
                        subtitle:
                            'A spotlight must link to one active priced service.',
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue: _serviceId,
                        decoration: const InputDecoration(
                          labelText: 'Bookable service',
                          prefixIcon: Icon(Icons.content_cut_outlined),
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final service in _services)
                            DropdownMenuItem(
                              value: service.id,
                              child: Text(
                                '${service.name} · ${CountryConfig.forCode(widget.provider.countryCode).money(service.price)}',
                              ),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _serviceId = value),
                      ),
                    const SizedBox(height: 18),
                    const Text(
                      'Category',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (final category in _categories)
                          ChoiceChip(
                            label: Text(category),
                            selected: _category == category,
                            showCheckmark: false,
                            selectedColor: const Color(0xFFF4665C),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              color: _category == category
                                  ? Colors.white
                                  : const Color(0xFF5F5A68),
                            ),
                            onSelected: (_) =>
                                setState(() => _category = category),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _caption,
                      maxLength: ShowcaseService.maxCaptionLength,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Caption (optional)',
                        hintText: 'Describe the look, finish or occasion…',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _publishing ? null : _publish,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF4665C),
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _publishing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.publish_rounded),
                      label: Text(
                        _publishing
                            ? 'Publishing…'
                            : _current == null
                                ? 'Publish Spotlight'
                                : 'Replace Spotlight',
                      ),
                    ),
                  ],
                ),
    );
  }
}
