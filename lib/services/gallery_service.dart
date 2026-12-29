import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import '../models/puzzle_models.dart';

class GalleryService {
  final ImagePicker _picker = ImagePicker();

  /// Uses the secure system photo picker to select one or more images.
  /// Returns newly authorised images without modifying source files.
  Future<List<AuthorisedImage>> pickMultipleImages() async {
    final files = await _picker.pickMultiImage();
    final results = <AuthorisedImage>[];
    for (final f in files) {
      final bytes = kIsWeb ? await f.readAsBytes() : null;
      results.add(
        AuthorisedImage(
          id: '${DateTime.now().microsecondsSinceEpoch}_${f.name}',
          path: f.path,
          name: f.name,
          addedAtIso: DateTime.now().toIso8601String(),
          bytesBase64: bytes != null ? base64Encode(bytes) : null,
        ),
      );
    }
    return results;
  }

  /// Picks a single image using the system photo picker.
  Future<AuthorisedImage?> pickSingleImage() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
    );
    if (file == null) return null;
    final bytes = kIsWeb ? await file.readAsBytes() : null;
    return AuthorisedImage(
      id: '${DateTime.now().microsecondsSinceEpoch}_${file.name}',
      path: file.path,
      name: file.name,
      addedAtIso: DateTime.now().toIso8601String(),
      bytesBase64: bytes != null ? base64Encode(bytes) : null,
    );
  }

  /// Selects a random image from [images], avoiding [lastImageId] when possible.
  AuthorisedImage? pickRandomImage(
    List<AuthorisedImage> images, {
    String? lastImageId,
  }) {
    if (images.isEmpty) return null;
    if (images.length == 1) return images.first;
    final candidates = lastImageId == null
        ? images
        : images.where((i) => i.id != lastImageId).toList();
    final pool = candidates.isEmpty ? images : candidates;
    return pool[Random().nextInt(pool.length)];
  }

  /// Loads and EXIF-orients the original image without cropping or cutting it off.
  Future<ui.Image?> loadSquareUiImage(
    String path, {
    int targetSize = 900,
    String? bytesBase64,
  }) async {
    try {
      Uint8List bytes;
      if (bytesBase64 != null) {
        bytes = base64Decode(bytesBase64);
      } else if (kIsWeb) {
        return null;
      } else {
        final file = File(path);
        if (!await file.exists()) return null;
        bytes = await file.readAsBytes();
      }
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;

      final oriented = img.bakeOrientation(decoded);
      final pngBytes = Uint8List.fromList(img.encodePng(oriented));
      final codec = await ui.instantiateImageCodec(pngBytes);
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  /// Generates a vibrant procedural geometric artwork as a [ui.Image]
  /// for Daily Challenge or when no gallery photos are selected yet.
  Future<ui.Image> generateProceduralArtwork({
    required int seed,
    int size = 900,
  }) async {
    final rng = Random(seed);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    );

    final palettes = [
      [const Color(0xFF4A148C), const Color(0xFF00B0FF), const Color(0xFFFFD54F)],
      [const Color(0xFF1A237E), const Color(0xFF00E5FF), const Color(0xFF69F0AE)],
      [const Color(0xFF311B92), const Color(0xFFFF4081), const Color(0xFFFFAB40)],
    ];
    final palette = palettes[seed % palettes.length];

    final bgPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.toDouble(), size.toDouble()),
        [palette[0], palette[1]],
      );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      bgPaint,
    );

    // Draw distinct geometric shapes so every tile has clear visual landmarks
    for (var i = 0; i < 18; i++) {
      final paint = Paint()
        ..color = palette[i % palette.length].withValues(alpha: 0.45 + rng.nextDouble() * 0.4)
        ..style = PaintingStyle.fill;
      final cx = rng.nextDouble() * size;
      final cy = rng.nextDouble() * size;
      final r = 60.0 + rng.nextDouble() * 140.0;
      if (i.isEven) {
        canvas.drawCircle(Offset(cx, cy), r, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy), width: r * 1.6, height: r * 1.1),
            const Radius.circular(24),
          ),
          paint,
        );
      }
    }

    final picture = recorder.endRecording();
    return picture.toImage(size, size);
  }
}
