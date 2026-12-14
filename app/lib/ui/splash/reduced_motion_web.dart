import 'dart:js_interop';

@JS('window')
external _Window get _window;

extension type _Window._(JSObject _) implements JSObject {
  external _MediaQueryList matchMedia(String query);
}

extension type _MediaQueryList._(JSObject _) implements JSObject {
  external bool get matches;
}

/// The browser's "reduce motion" setting.
bool browserPrefersReducedMotion() =>
    _window.matchMedia('(prefers-reduced-motion: reduce)').matches;
