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

On web, stored data belongs to the page address **including the port**. Always use the same `--web-port`, or history will look empty after a restart. If data still disappears between runs, use `flutter run -d web-server --web-port=8080` and open `http://localhost:8080` in your normal browser.

## Using the app

- The dashboard is a health overview only. Readings show **—** until a device sends them.
- Connection status, errors and controls are only in **Settings → Device Connection**. The address is saved and monitoring resumes on the next start unless you disconnected.
- Tap a dashboard card for heart rate, SpO₂, gyroscope, activity or battery analytics, with **Live, Day, Week, Month and Year** views. Tap or drag on a chart to read a point. Weeks start on Saturday (`kWeekStartDay`).
- Warnings, emergencies and SOS appear as a floating alert that stays until **View** or **Dismiss**. There is no timeout. Emergencies are shown first, and others wait in a queue.
- Colours are tokens in `lib/theme/app_theme.dart`. Severity levels (colour, icon and word) are in `lib/ui/widgets/severity.dart`.
- Heart-rate and SpO₂ limits are set by the user and start empty. The app defines no medical thresholds.
- **Settings → Testing → Simulation mode** generates labelled test data. It is off at every start, is kept in memory only and is never sent.
- To test without hardware, see [ESP32 integration](docs/ESP32_INTEGRATION.md). Longer ranges fill up only as readings are really recorded.

## Structure

| Folder | Responsibility |
| --- | --- |
| `lib/models/` | Telemetry, prediction and event data |
| `lib/telemetry/` | ESP32 HTTP adapter and simulation |
| `lib/history/` | Reading database, aggregation, calendar periods |
| `lib/connection/` | Connection state, polling, reconnection |
| `lib/ai/` | Prediction interface (`InferenceEngine`) |
| `lib/emergency/` | Events, SOS, messaging interface (`EmergencyNotifier`) |
| `lib/storage/`, `lib/settings/` | Local persistence and preferences |
| `lib/theme/`, `lib/ui/` | Day/Night design system, screens and widgets |
| `lib/app_scope.dart` | Wires the layers together |

## Data kept on the phone

Readings are stored with `sembast` (a file on Android, IndexedDB on web). Each level has its own limit:

| Level | Kept for | Used by |
| --- | --- | --- |
| Every reading | 6 hours (at most 21,600) | Live view |
| Per minute | 7 days | Day view |
| Per hour | 90 days | Week view and older days |
| Per day, and activity periods | 30, 90, 365 (default) or 730 days | Month and Year views |

Shorter retention settings also limit the levels above them. Changes are written every 10 seconds and when the app is hidden, so a forced close can lose the last few seconds. Settings, the device address and the latest 100 events are in `shared_preferences`.

Nothing is **encrypted**. Remove data with **Settings → Clear stored readings** and **History → Clear history**.

The records are plain JSON maps with stable time-based keys (`HistoryStore`), so a later Firebase sync can upload them unchanged.

## Adding integrations

- **Model:** implement `InferenceEngine` and pass it to `MonitorController`.
- **Telegram / WhatsApp / backend:** implement `EmergencyNotifier` and pass it to `AppServices.create`. Return `true` only when the service confirms delivery. Keep bot tokens on a server, never in the app.
- **BLE or cloud telemetry:** implement `TelemetrySource`.

Firebase packages are listed in `pubspec.yaml` but never initialised.

## Before a release

- Choose a real application ID (now `com.example.vitasense`) and a release signing key (release currently uses the debug key).
- `targetSdk` is pinned to 36. Targeting 37 requires requesting `ACCESS_LOCAL_NETWORK` at runtime first.
- Decide whether Android's automatic backup may include health data (`android:allowBackup` is at its default, on).
- Test a release build on a real phone with the wearable. Local HTTP has not been verified in release mode.
- Monitoring runs only while the app is running; there is no background service.

## Do not commit

Build output, SDK paths, signing keys, Firebase credentials, bot tokens, Wi-Fi passwords or real medical data. See `docs/GIT_IGNORE_ADDITIONS.txt`.
