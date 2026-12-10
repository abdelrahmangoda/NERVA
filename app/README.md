# VitaSense — Flutter prototype

Offline-first health and aquatic-safety UI with automatic scripted AI demo, day/night themes, gyroscope, charts, SOS and history, settings, and lifeguard/admin previews. No login or registration. Optional **Connect Device** reads ESP32 test telemetry via local Wi-Fi. Not a certified medical device; no real remote notifications or safety guarantees.

## Apply this source update to the existing project
This ZIP is an overlay, not a complete Flutter scaffold. Back up the existing project. Merge its `lib/`, `android/`, `docs/`, `tools/`, `test/` and README files into the Flutter project root (replace the three Dart files and standard debug manifest; keep all other existing Android files). Keep Firebase setup private and unused for now. Install dependencies:

```powershell
flutter pub add shared_preferences http
flutter pub get
flutter run -d chrome --web-port=8080
```

If starting fresh instead, run `flutter create --platforms=android,web vitasense`, then merge the overlay. Delete the generated counter-app `test/widget_test.dart` (it no longer matches this app). Run `flutter test test/esp32_source_test.dart` to exercise the parser. `flutter analyze` and manual testing are also recommended.

## Android debug APK
The included debug manifest enables Internet and local HTTP for **debug builds only**. For sideload testing, open `android/app/build.gradle.kts` and set `targetSdk = 36` inside `defaultConfig` (Groovy equivalent: `targetSdkVersion 36`). Keep compile SDK unchanged. This uses Android's existing LAN permission behavior. The included optional PowerShell script performs the same edit if your execution policy permits it. Restore the current target and implement Android 17 LAN runtime permissions before any release. Do not distribute this cleartext debug build as a production app. Only use synthetic data on a trusted LAN.

```powershell
flutter doctor
flutter build apk --debug
```

APK: `build/app/outputs/flutter-apk/app-debug.apk`.

## GitHub handoff
Push the **complete existing Flutter project** after applying the overlay, not just `lib/`. Keep Gradle wrapper using its original HTTPS distribution URL in `android/gradle/wrapper/gradle-wrapper.properties` (not `file:///C:/gradle/...`, which only works on your own PC). Commit the wrapper files, `pubspec.yaml`, `pubspec.lock`, source, Android/web scaffolds, docs and mock tool. Exclude build output, SDK paths, signing keys, Firebase credentials, Wi-Fi credentials and real medical data. Append `docs/GIT_IGNORE_ADDITIONS.txt` to your existing `.gitignore`, check `git status` and staged files, and remove any already tracked secrets before pushing. Use a private repository and invite the teammate. Never commit a Telegram bot token or service account JSON.

The teammate can clone the repo and run `flutter pub get`, `flutter run -d chrome --web-port=8080`, or `flutter build apk --debug` with the Android SDK. See [ESP32 integration](docs/ESP32_INTEGRATION.md) for firmware contract and test steps.

## Validation status
Dart source and manifest were prepared from the previous VitaSense offline APK source. Flutter is unavailable in this authoring environment; Dart compilation, APK build and real ESP32 tests have not been performed. The Python mock endpoint has been smoke tested. Use the included Dart tests and acceptance checklist on your development machine.
