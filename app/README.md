# VitaSense app

Flutter app for the VitaSense wearable: health, activity and safety monitoring on land and in water. Android and Chrome. No login or registration.

It is not a certified medical device or a drowning detector, and it does not yet send emergency messages.

## Run

```powershell
flutter pub get
flutter run -d chrome --web-port=8080
flutter analyze
flutter test
flutter build apk --debug
```

APK: `build/app/outputs/flutter-apk/app-debug.apk`. Requires Flutter 3.47 or later (see `pubspec.lock`).

## Using the app

- The app starts disconnected. Readings show **Unavailable** until a device sends them.
- Connect in **Settings → Device Connection**. The address is saved and monitoring resumes on the next start unless you disconnected.
- Tap a dashboard card for its details: heart rate, SpO₂, gyroscope, activity, battery.
- **Settings → Testing → Simulation mode** generates labelled test data. It is off at every start and is never stored or sent.
- To test without hardware, see [ESP32 integration](docs/ESP32_INTEGRATION.md).

## Structure

| Folder | Responsibility |
| --- | --- |
| `lib/models/` | Telemetry, prediction and event data |
| `lib/telemetry/` | ESP32 HTTP adapter, simulation, reading history |
| `lib/connection/` | Connection state, polling, reconnection |
| `lib/ai/` | Prediction interface (`InferenceEngine`) |
| `lib/emergency/` | Events, SOS, messaging interface (`EmergencyNotifier`) |
| `lib/storage/`, `lib/settings/` | Local persistence and preferences |
| `lib/theme/`, `lib/ui/` | Day/Night design system, screens and widgets |
| `lib/app_scope.dart` | Wires the layers together |

## Data kept on the phone

Up to 1,800 recent device readings, the latest 100 events, the device address and preferences, all in `shared_preferences`. Readings are **not encrypted**. Remove them with **Settings → Clear stored readings** and **History → Clear history**.

## Adding integrations

- **Model:** implement `InferenceEngine` and pass it to `MonitorController`.
- **Telegram / WhatsApp / backend:** implement `EmergencyNotifier` and pass it to `AppServices.create`. Return `true` only when the service confirms delivery. Keep bot tokens on a server, never in the app.
- **BLE or cloud telemetry:** implement `TelemetrySource`.

Firebase packages are listed in `pubspec.yaml` but never initialised.

## Before a release

- Choose a real application ID (now `com.example.vitasense`) and a release signing key (release currently uses the debug key).
- `targetSdk` is pinned to 36. Targeting 37 requires requesting `ACCESS_LOCAL_NETWORK` at runtime first.
- Test a release build on a real phone with the wearable. Local HTTP has not been verified in release mode.
- Monitoring runs only while the app is running; there is no background service.

## Do not commit

Build output, SDK paths, signing keys, Firebase credentials, bot tokens, Wi-Fi passwords or real medical data. See `docs/GIT_IGNORE_ADDITIONS.txt`.
