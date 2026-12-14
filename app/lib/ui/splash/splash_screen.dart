import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../../theme/splash_colors.dart';
import '../widgets/brand.dart';

/// The length of the drawing and fading, before the crossfade into the app.
const Duration kSplashIntro = Duration(milliseconds: 1650);
const Duration kSplashCrossfade = Duration(milliseconds: 350);

/// A step of the intro, given in milliseconds from its start.
Animation<double> _step(
  Animation<double> intro,
  int from,
  int to,
  Curve curve,
) {
  final total = kSplashIntro.inMilliseconds;
  return intro.drive(
    CurveTween(curve: Interval(from / total, to / total, curve: curve)),
  );
}

/// The animated splash: the P is drawn, then the V, then the wordmark and the
/// slogan fade in. [intro] runs from 0 to 1 over [kSplashIntro].
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, required this.intro});

  final Animation<double> intro;

  static const double _markHeight = 96;

  @override
  Widget build(BuildContext context) {
    const type = TextStyle(fontFamily: kFontFamily, color: kSplashIvory);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0x00000000),
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: kSplashBackground,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: ColoredBox(
        color: kSplashBackground,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Semantics(
                label: 'PrediVit. Predict Early. Protect Life.',
                excludeSemantics: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        key: const Key('splash-monogram'),
                        size: const Size(
                          _markHeight * Monogram.aspect,
                          _markHeight,
                        ),
                        painter: SplashMonogramPainter(
                          _step(intro, 0, 600, Curves.easeInOut),
                          _step(intro, 350, 950, Curves.easeInOut),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeTransition(
                      key: const Key('splash-wordmark'),
                      opacity: _step(intro, 850, 1250, Curves.easeOut),
                      child: Text.rich(
                        const TextSpan(
                          children: [
                            TextSpan(text: 'Predi'),
                            TextSpan(
                              text: 'Vit',
                              style: TextStyle(color: kSplashBeige),
                            ),
                          ],
                        ),
                        style: type.copyWith(
                          fontSize: 42,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FadeTransition(
                      key: const Key('splash-slogan'),
                      opacity: _step(intro, 1250, 1650, Curves.easeOut),
                      child: Text(
                        'Predict Early. Protect Life.',
                        style: type.copyWith(
                          fontSize: 16,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws the PV monogram stroke by stroke. Repaints without rebuilding.
class SplashMonogramPainter extends CustomPainter {
  SplashMonogramPainter(this.p, this.v)
    : super(repaint: Listenable.merge([p, v]));

  /// How much of each stroke is drawn, from 0 to 1.
  final Animation<double> p;
  final Animation<double> v;

  static Path _partial(Path path, double amount) {
    final part = Path();
    for (final metric in path.computeMetrics()) {
      part.addPath(metric.extractPath(0, metric.length * amount), Offset.zero);
    }
    return part;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.height / Monogram.bounds.height)
      ..translate(-Monogram.bounds.left, -Monogram.bounds.top);
    if (p.value > 0) {
      canvas.drawPath(
        _partial(Monogram.p(), p.value),
        Monogram.stroke(kSplashIvory, Monogram.strokeWidth),
      );
    }
    if (v.value > 0) {
      final stroke = _partial(Monogram.v(), v.value);
      canvas
        ..drawPath(
          stroke,
          Monogram.stroke(kSplashBackground, Monogram.gapWidth),
        )
        ..drawPath(
          stroke,
          Monogram.stroke(kSplashBeige, Monogram.strokeWidth),
        );
    }
  }

  @override
  bool shouldRepaint(SplashMonogramPainter old) => old.p != p || old.v != v;
}
