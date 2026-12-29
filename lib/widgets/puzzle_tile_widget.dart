import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../models/puzzle_models.dart';
import '../theme/app_theme.dart';

class PuzzleTileWidget extends StatelessWidget {
  const PuzzleTileWidget({
    super.key,
    required this.image,
    required this.tile,
    required this.gridSize,
    required this.isSelected,
    required this.isHinted,
    required this.onTap,
    this.onDoubleTap,
  });

  final ui.Image image;
  final PuzzleTile tile;
  final int gridSize;
  final bool isSelected;
  final bool isHinted;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected
                ? AppTheme.goldAccent
                : isHinted
                    ? AppTheme.successGreen
                    : Colors.white.withValues(alpha: 0.22),
            width: isSelected || isHinted ? 3 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.goldAccent.withValues(alpha: 0.5),
                    blurRadius: 8,
                  )
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Transform.rotate(
            angle: tile.rotationQuarters * (math.pi / 2),
            child: CustomPaint(
              painter: _TileImagePainter(
                image: image,
                correctIndex: tile.correctIndex,
                gridSize: gridSize,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

class _TileImagePainter extends CustomPainter {
  _TileImagePainter({
    required this.image,
    required this.correctIndex,
    required this.gridSize,
  });

  final ui.Image image;
  final int correctIndex;
  final int gridSize;

  @override
  void paint(Canvas canvas, Size size) {
    final row = correctIndex ~/ gridSize;
    final col = correctIndex % gridSize;
    final srcTileW = image.width / gridSize;
    final srcTileH = image.height / gridSize;

    final src = Rect.fromLTWH(
      col * srcTileW,
      row * srcTileH,
      srcTileW,
      srcTileH,
    );
    final dst = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawImageRect(image, src, dst, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(covariant _TileImagePainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.correctIndex != correctIndex ||
        oldDelegate.gridSize != gridSize;
  }
}
