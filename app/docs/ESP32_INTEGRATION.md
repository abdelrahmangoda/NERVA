# VitaSense — ESP32 integration

## Current state of the firmware

No sketch in this repository serves the contract below yet:

| Sketch | What it does | Needed |
| --- | --- | --- |
| `ai/iot/vitasense_esp32.ino` | TinyML activity model; prints JSON on **Serial** | A Wi-Fi HTTP server for `GET /telemetry`; `gyroX/Y/Z` |
| `simulation/sketch.ino` (Wokwi) | Prints JSON on **Serial** with other names (`hr`, `gx`, `ax`, `risk`) | The same, plus renamed fields |

**Gyroscope units:** the Adafruit MPU6050 library returns **radians per second**. The contract uses **degrees per second**, so multiply by 57.2958 before sending. Without this the chart reads about 57 times too small.

## Connection

Phone (or PC) and ESP32 must be on the same trusted LAN, or the phone joins the ESP32 access point. The firmware serves `GET /telemetry` and returns HTTP 200 with `Content-Type: application/json`.

Enter a private IPv4 address or full URL in **Settings → Device Connection**.

- The app polls every 1 second by default (selectable: 1, 2 or 5 s). The next poll is scheduled only after the previous one finishes. Timeout: 4 s.
- A failed or invalid sample clears the current readings. Retries back off up to 10 s. Simulated data is never substituted.
- The app only reads; it cannot change the device's mode.

Local HTTP is unencrypted: use synthetic data while testing and never expose the endpoint to the internet.

## JSON contract (example values are synthetic)

```json
{
  "mode": "LAND",
  "heartRate": 78,
  "spo2": 98,
  "gyroX": 1.2,
  "gyroY": -0.8,
  "gyroZ": 2.4,
  "battery": 82,
  "depth": 0.0,
  "submersion": 0,
  "activity": "Walking",
  "riskLevel": "LOW"
}
```

| Field | Meaning |
| --- | --- |
| `mode` | Required. `LAND` or `AQUATIC` (`AQUA` accepted) |
| `heartRate` | BPM, 0–300 |
| `spo2`, `battery` | Percent, 0–100 |
| `gyroX`, `gyroY`, `gyroZ` | Degrees/second, ±4000. All three are needed to plot |
| `depth` | Metres. Shown in aquatic mode |
| `submersion` | Seconds. Shown in aquatic mode |
| `accelX`, `accelY`, `accelZ` | Optional, m/s². Stored for ML, not displayed |
| `activity` | Short text. All-capitals model classes are shown capitalised |
| `riskLevel` | `LOW`, `WARNING`, `EMERGENCY`; omit or `UNKNOWN` if not ready |
| `modelConfidence` | **New, optional.** 0–1. Shown on the AI tab; invalid values are ignored |
| `deviceId` | **New, optional.** Up to 40 characters |

No existing field was renamed or removed.

- Omit a sensor that is not wired or not valid, or send `null`. Do not send default readings.
- `-1` in `heartRate`, `spo2`, `battery` or `depth` is also read as unavailable, because the TinyML sketch uses it as a placeholder.
- Any other out-of-range or non-numeric reading rejects the whole sample.
- At least one reading, activity or risk level must be present.
- There is no fall-status or charging field. The AI tab reports a fall only when `activity` names one, and no charging state or runtime estimate is shown.

## Behaviour on risk

A change to `WARNING` or `EMERGENCY` records an event and shows a banner. A dropout shorter than 30 s does not repeat it. A firmware result is an unverified test result, not a validated safety decision. **No message is sent to anyone** until an `EmergencyNotifier` is integrated. The wearable must make its safety decisions itself: the app monitors only while it is running.

## Browser notes

Chrome may ask for local-network access; allow it. The server needs CORS headers (`Access-Control-Allow-Origin`) and should answer `OPTIONS`. A page served over HTTPS cannot call an HTTP device.

## Test without hardware

```powershell
python tools/mock_esp32.py                  # http://127.0.0.1:8090/telemetry
python tools/mock_esp32.py --host 0.0.0.0   # for a phone: use the PC's private IP
python tools/mock_esp32.py --placeholders   # mimics the TinyML sketch's -1 values
```

A successful mock test verifies the software interface, not the circuit.

## Acceptance checklist

1. First start: no device, readings show —, no banner, simulation off.
2. Connect to the mock: values and the three-line gyro chart update; open each card.
3. Send `null` for a field or remove it: it shows as — and Device Connection lists it as unavailable. Remove `riskLevel`: the overview says no risk level is reported.
4. `mode: AQUATIC`: depth and submersion appear on the Aquatic tab.
5. `WARNING` / `EMERGENCY`: banner, event details and history. Delivery reads "No message sent".
6. Stop the mock: the dashboard shows — with no error text; Device Connection shows reconnecting, then recovers when restarted.
7. Restart the app: address, history and theme are kept (on web, use the same port).
8. Open each metric: switch Live, Day, Week, Month and Year, step back a period and tap a chart point.
9. Repeat on a real Android phone.
