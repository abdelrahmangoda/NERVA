import 'package:flutter/material.dart';

/// Short fade-and-slide transition used for every detail screen.
Route<void> vitaRoute(Widget screen) => PageRouteBuilder<void>(
  transitionDuration: const Duration(milliseconds: 260),
  reverseTransitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (context, animation, secondaryAnimation) => screen,
  transitionsBuilder: (context, animation, secondaryAnimation, child) {
    final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: curved.drive(
          Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero),
        ),
        child: child,
      ),
    );
  },
);

void openScreen(BuildContext context, Widget screen) {
  Navigator.of(context).push(vitaRoute(screen));
}
