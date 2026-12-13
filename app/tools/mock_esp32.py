"""Synthetic local telemetry for VitaSense. Run on a trusted test network only."""
import argparse
import json
import math
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

START = time.monotonic()


def payload(elapsed, placeholders=False):
    """One sample. Seconds 20-25 of every 30 report a scripted warning."""
    event = 20 <= elapsed % 30 < 25
    risk = 'WARNING' if event else 'LOW'
    activity = 'Potential fall' if event else 'Walking'
    if placeholders:
        # Mirrors ai/iot/vitasense_esp32.ino before its sensors are wired.
        return {'deviceId': 'WG014', 'mode': 'LAND',
                'activity': activity.upper(), 'heartRate': -1, 'spo2': -1,
                'depth': -1.0, 'riskLevel': risk, 'modelConfidence': 0.93,
                'battery': -1}
    swing = 120.0 if event else 8.0
    return {'mode': 'LAND', 'heartRate': 76 + int(elapsed) % 6, 'spo2': 98,
            'gyroX': round(swing * math.sin(elapsed / 3), 2),
            'gyroY': round(-swing * 0.6 * math.cos(elapsed / 4), 2),
            'gyroZ': round(swing * 0.4 * math.sin(elapsed / 2 + 1), 2),
            'accelX': 0.3, 'accelY': -0.2, 'accelZ': 9.8,
            'battery': 82, 'depth': 0, 'submersion': 0,
            'activity': activity, 'riskLevel': risk}


class Handler(BaseHTTPRequestHandler):
    placeholders = False

    def cors(self):
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type')
        self.send_header('Access-Control-Allow-Private-Network', 'true')
        self.send_header('Cache-Control', 'no-store')

    def do_OPTIONS(self):
        self.send_response(204)
        self.cors()
        self.end_headers()

    def do_GET(self):
        if urlparse(self.path).path != '/telemetry':
            self.send_error(404)
            return
        data = payload(time.monotonic() - START, self.placeholders)
        body = json.dumps(data).encode('utf-8')
        self.send_response(200)
        self.cors()
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass  # The app polls every second.


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--host', default='127.0.0.1',
                        help='Use 0.0.0.0 only for a trusted LAN phone test.')
    parser.add_argument('--port', default=8090, type=int)
    parser.add_argument('--placeholders', action='store_true',
                        help='Send -1 for unwired sensors, like the TinyML sketch.')
    args = parser.parse_args()
    Handler.placeholders = args.placeholders
    print(f'Synthetic test endpoint: http://{args.host}:{args.port}/telemetry',
          flush=True)
    ThreadingHTTPServer((args.host, args.port), Handler).serve_forever()
