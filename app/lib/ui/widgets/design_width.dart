import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Width the approved PrediVit design was drawn at.
const double kDesignWidth = 390;
const double _maxWidth = 480;

/// Lays [child] out at the design width and scales it to the screen, so the
/// proportions of the reference hold on every phone. Large system text is
/// honoured up to a point the fixed two-column rows can still hold.
class DesignWidth extends StatelessWidget {
  const DesignWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = math.min(constraints.maxWidth, _maxWidth);
      return Center(
        heightFactor: 1,
        child: SizedBox(
          width: width,
          child: FittedBox(
            fit: BoxFit.fitWidth,
            child: SizedBox(
              width: kDesignWidth,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.15,
                child: child,
              ),
            ),
          ),
        ),
      );
    },
  );
}
