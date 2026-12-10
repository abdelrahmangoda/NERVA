# VitaSense — ESP32 integration handoff

## Agreed scope
The Flutter UI supports offline Demo and an optional local ESP32 test mode. No login/registration. Firebase, messaging, BLE, NFC, TinyML training, underwater communication and production authentication remain out of scope for this first bench test. The ESP32 should ultimately make safety decisions locally, including when the app is closed. The app displays firmware results; it does not train or run a model.

## Connection
For this iteration, use Wi-Fi with a local HTTP endpoint. ESP32 and test phone/PC must be on the same trusted LAN, or the phone can join the ESP32 test access point. The firmware exposes `GET /telemetry` and returns HTTP 200 with `Content-Type: application/json`. Enter its private IPv4 address or complete URL in Home → Connect Device. A valid sample is required before the app displays connected. Updates poll every 5 seconds with a 4-second timeout. Disconnect explicitly returns to Demo. A failed sample clears current readings instead of falling back to Demo. The UI only reads this endpoint; changing modes on real hardware is not implemented. Local HTTP is unencrypted: use synthetic data only; do not send identifiable health data or deploy this endpoint on the public internet.

## JSON contract (all example values synthetic)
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

- `mode` required: `LAND` or `AQUATIC` (alias `AQUA` accepted).
- `heartRate`: BPM; `spo2`, `battery`: percent (0–100 for percentages).
- `gyroX/Y/Z`: degrees/second (all three required to display the gyro card).
- `depth`: metres; `submersion`: seconds. Only shown in aquatic mode.
- Optional `accelX/Y/Z`: m/s², not displayed in UI.
- `activity`: short string; `riskLevel`: `LOW`, `WARNING`, `EMERGENCY`, or omit/use `UNKNOWN` before ML is ready. Omit any sensor not wired or not producing valid data, or send null. Do not use invented default readings. The UI shows — for missing values and unknown risk for absent predictions. At least one telemetry field or usable prediction must be present.
- A firmware result is an unverified test result, not a validated safety decision. The app records test warnings locally for the session only. No Telegram/WhatsApp message is sent. SOS is a local simulation, not a command to hardware.
- The browser may require access to the local network and CORS response headers. Include `Access-Control-Allow-Origin: *` only in this isolated synthetic test, `Cache-Control: no-store`, and handle OPTIONS if required. Use HTTPS/authentication and restrict origins for production. Chrome may block insecure private-network requests from an HTTPS site; use local Flutter development URL and approve local-network access if prompted. A debug APK is the alternative.

## Test without hardware
Run `python tools/mock_esp32.py` in a separate terminal, then use `http://127.0.0.1:8090/telemetry` on desktop Chrome. For a phone on the same trusted Wi-Fi, run `python tools/mock_esp32.py --host 0.0.0.0`, get the PC's private IP from `ipconfig`, and use `http://PC_IP:8090/telemetry`. Allow the test server on private networks only. Stop it after testing. The mock sends a scripted warning periodically; all values are fake. A successful mock test verifies the software interface, not the circuit.

## Acceptance checklist
1. Open app in Demo with no circuit; all existing tabs work.
2. Connect to mock or firmware with valid JSON; status indicates receiving data and sensor cards update.
3. Remove a field or send null; missing readings show —. Remove `riskLevel`; AI status becomes unknown.
4. Change a sensor value and observe updated card/chart. Test `mode: AQUATIC` and depth/submersion.
5. Send a synthetic `WARNING` and `EMERGENCY`; review banner, AI details and event history. No remote message should be sent.
6. Stop endpoint; after poll and timeout the UI should show lost/unavailable connection, clear current readings, retry and not mix in demo readings.
7. Disconnect; return explicitly to Demo. Charts and ESP32 session events reset.
8. Build debug APK and repeat on a real Android phone.

## Files and responsibilities
`lib/esp32_source.dart` is the replaceable network adapter and JSON parser. `lib/ai_demo.dart` defines the monitoring data contract and demo source. `lib/main.dart` controls the UI, connection and polling. Firmware developer provides the actual endpoint and maps sensor readings/predictions to the contract above. App developer handles UI and future backend. Agree on the payload before changing it. For real device authentication, TLS, streaming, offline alarms, data quality and safe aquatic testing, additional integration and validation are required.
