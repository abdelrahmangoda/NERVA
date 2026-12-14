import 'package:flutter/material.dart';

import 'app_icons.dart';

export 'app_icons.dart' show AppGlyph;

/// An icon of the PrediVit set, drawn from vector paths.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color,
    this.accent,
    this.semanticLabel,
  });

  final AppGlyph glyph;
  final double size;
  final Color? color;

  /// Colour of details cut out of a solid icon; defaults to the background.
  final Color? accent;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final main = color ?? IconTheme.of(context).color ?? Colors.black;
    final icon = CustomPaint(
      size: Size.square(size),
      painter: _GlyphPainter(
        glyph,
        main,
        accent ?? Theme.of(context).scaffoldBackgroundColor,
      ),
    );
    final label = semanticLabel;
    return label == null ? icon : Semantics(label: label, child: icon);
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, this.accent);

  /// Paths are built once and shared by every icon.
  static final Map<AppGlyph, List<Path>> _paths = {};

  final AppGlyph glyph;
  final Color color;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final (box, layers) = kGlyphs[glyph]!;
    final paths = _paths[glyph] ??= [for (final layer in layers) layer.path()];
    canvas.scale(size.width / box, size.height / box);
    for (var i = 0; i < layers.length; i++) {
      final layer = layers[i];
      final paint = Paint()
        ..isAntiAlias = true
        ..color = layer.accent ? accent : color;
      if (layer.stroke > 0) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = layer.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
      }
      canvas.drawPath(paths[i], paint);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.accent != accent;
}
