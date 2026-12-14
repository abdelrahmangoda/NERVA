import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../app_scope.dart';
import 'reduced_motion.dart';
import 'splash_screen.dart';

/// Plays the splash while the services load, then crossfades into the app.
///
/// This sits above the app, so changing theme or tab never replays it.
class Startup extends StatefulWidget {
  const Startup({super.key, required this.services});

  /// Already loading when the splash starts.
  final Future<AppServices> services;

  @override
  State<Startup> createState() => _StartupState();
}

class _StartupState extends State<Startup> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: kSplashIntro,
  );
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: kSplashCrossfade,
  );

  /// Set once the services are ready.
  Widget? _app;

  /// The app is built underneath and the splash is fading out.
  bool _leaving = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((status) {
      if (status == AnimationStatus.completed) _leave();
    });
    widget.services.then(_ready);
    // Start once the first frame is up, so a slow start does not skip ahead.
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  void _play() {
    if (!mounted) return;
    final reduced =
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
        browserPrefersReducedMotion();
    if (reduced) {
      // No drawing and no waiting: the finished mark until the app is ready.
      _intro.value = 1;
      _leave();
    } else {
      _intro.forward();
    }
  }

  void _ready(AppServices services) {
    if (!mounted) {
      services.dispose();
      return;
    }
    final settings = services.settings;
    _app = ListenableBuilder(
      listenable: settings,
      // The status bar icons follow the theme once the splash has gone.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: settings.night
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: child!,
      ),
      child: PrediVitApp(services: services),
    );
    _leave();
  }

  /// Waits for both the end of the intro and the services.
  void _leave() {
    if (_leaving || _app == null || !_intro.isCompleted) return;
    setState(() => _leaving = true);
    // Build the dashboard first, so its first frame does not eat the fade.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _exit.forward();
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (_leaving) KeyedSubtree(key: const ValueKey('app'), child: _app!),
        if (!_done)
          KeyedSubtree(
            key: const ValueKey('splash'),
            child: FadeTransition(
              opacity: ReverseAnimation(_exit),
              child: SplashScreen(intro: _intro),
            ),
          ),
      ],
    ),
  );
}
