import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The official PrediVit logo: the "PV Pair" monogram. A P and a V that
/// overlap, separated by a gap in the colour behind them.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.height = 34, this.knockout});

  final double height;

  /// Colour behind the mark; defaults to the screen background.
  final Color? knockout;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      label: 'PrediVit logo',
      image: true,
      child: CustomPaint(
        size: Size(height * _BrandMarkPainter.aspect, height),
        painter: _BrandMarkPainter(
          palette.brand,
          palette.brandAlt,
          knockout ?? palette.background,
        ),
      ),
    );
  }
}

/// Geometry from the approved identity board, in a 100 by 100 box.
class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter(this.first, this.second, this.knockout);

  // The drawn part of the box: x 7.5 to 93.5, y 13.5 to 86.5.
  static const Rect _bounds = Rect.fromLTRB(7.5, 13.5, 93.5, 86.5);
  static const double aspect = 86 / 73;

  final Color first;
  final Color second;
  final Color knockout;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.height / _bounds.height)
      ..translate(-_bounds.left, -_bounds.top);
    final p = Path()
      ..moveTo(14, 80)
      ..lineTo(14, 20)
      ..lineTo(29, 20)
      ..cubicTo(40, 20, 46, 26, 46, 35)
      ..cubicTo(46, 44, 40, 50, 29, 50)
      ..lineTo(14, 50);
    final v = Path()
      ..moveTo(50, 40)
      ..lineTo(68, 80)
      ..lineTo(87, 20);
    Paint stroke(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    canvas
      ..drawPath(p, stroke(first, 13))
      ..drawPath(v, stroke(knockout, 21))
      ..drawPath(v, stroke(second, 13));
  }

  @override
  bool shouldRepaint(_BrandMarkPainter old) =>
      old.first != first || old.second != second || old.knockout != knockout;
}

/// "PrediVit" with the tagline underneath.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.size = 23});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final night = Theme.of(context).brightness == Brightness.dark;
    final predi = night ? palette.text : palette.brand;
    final vit = night ? palette.brand : palette.brandAlt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Predi',
                style: TextStyle(color: predi),
              ),
              TextSpan(
                text: 'Vit',
                style: TextStyle(color: vit),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w800,
            height: 1.05,
            letterSpacing: -0.3,
          ),
        ),
        Text(
          'Predict Early. Protect Life.',
          style: TextStyle(
            fontSize: size * 0.43,
            fontWeight: FontWeight.w600,
            height: 1.25,
            color: night ? palette.muted : palette.text,
          ),
        ),
      ],
    );
  }
}
