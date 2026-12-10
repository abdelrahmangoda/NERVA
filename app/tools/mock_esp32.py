"""Synthetic local telemetry for VitaSense. Run on a trusted test network only."""
import argparse
import json
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

START = time.monotonic()

class Handler(BaseHTTPRequestHandler):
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
        tick = int((time.monotonic() - START) / 5) % 6
        risk = 'WARNING' if tick == 4 else 'LOW'
        data = {'mode': 'LAND', 'heartRate': 76 + tick, 'spo2': 98,
                'gyroX': 120 if tick == 4 else 1.2 + tick, 'gyroY': -0.8,
                'gyroZ': 2.4, 'battery': 82, 'depth': 0, 'submersion': 0,
                'activity': 'Potential fall' if risk == 'WARNING' else 'Walking',
                'riskLevel': risk}
        body = json.dumps(data).encode('utf-8')
        self.send_response(200)
        self.cors()
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--host', default='127.0.0.1', help='Use 0.0.0.0 only for a trusted LAN phone test.')
    parser.add_argument('--port', default=8090, type=int)
    args = parser.parse_args()
    print(f'Synthetic test endpoint: http://{args.host}:{args.port}/telemetry', flush=True)
    ThreadingHTTPServer((args.host, args.port), Handler).serve_forever()
