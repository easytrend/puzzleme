import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/puzzle_models.dart';
import '../services/gallery_service.dart';
import '../theme/app_theme.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({
    super.key,
    required this.images,
    required this.galleryService,
    required this.onImagesChanged,
    required this.onSelectImageForPlay,
  });

  final List<AuthorisedImage> images;
  final GalleryService galleryService;
  final ValueChanged<List<AuthorisedImage>> onImagesChanged;
  final ValueChanged<AuthorisedImage> onSelectImageForPlay;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late List<AuthorisedImage> _images;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _images = List.of(widget.images);
  }

  Future<void> _addPhotos() async {
    setState(() => _picking = true);
    try {
      final picked = await widget.galleryService.pickMultipleImages();
      if (picked.isNotEmpty) {
        setState(() => _images.addAll(picked));
        widget.onImagesChanged(_images);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not access photo picker: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _removeImage(String id) {
    setState(() => _images.removeWhere((img) => img.id == id));
    widget.onImagesChanged(_images);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Authorised Photos'),
        actions: [
          IconButton(
            onPressed: _picking ? null : _addPhotos,
            icon: const Icon(Icons.add_photo_alternate_rounded),
            tooltip: 'Add Photos',
          ),
        ],
      ),
      body: _images.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      size: 64,
                      color: AppTheme.electricBlue,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No Authorised Photos Yet',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Select photos from your device to turn them into puzzles. Photos are processed locally and never uploaded.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _picking ? null : _addPhotos,
                      icon: const Icon(Icons.add_photo_alternate_rounded),
                      label: const Text('Select Photos'),
                    ),
                  ],
                ),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: _images.length,
              itemBuilder: (context, i) {
                final item = _images[i];
                return GestureDetector(
                  onTap: () => widget.onSelectImageForPlay(item),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: item.bytesBase64 != null
                            ? Image.memory(
                                base64Decode(item.bytesBase64!),
                                fit: BoxFit.cover,
                              )
                            : kIsWeb
                                ? const ColoredBox(
                                    color: Colors.black26,
                                    child: Icon(Icons.image),
                                  )
                                : Image.file(
                                    File(item.path),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const ColoredBox(
                                      color: Colors.black26,
                                      child: Icon(Icons.broken_image),
                                    ),
                                  ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: Colors.black54,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            iconSize: 16,
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => _removeImage(item.id),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
