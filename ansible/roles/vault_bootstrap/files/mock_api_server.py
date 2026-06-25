#!/usr/bin/env python3
"""Minimal in-VPC mock JSON API for lab API collector testing."""

from http.server import BaseHTTPRequestHandler, HTTPServer
import json

MOCK_PAYLOAD = {
    "slideshow": {
        "title": "Splunk Lab Mock API",
        "date": "2026-06-26",
        "author": "hcv-hf-lab",
        "slides": [
            {"title": "Welcome", "type": "all"},
            {"title": "Vault Secret Pull", "type": "collection"},
        ],
    }
}


class MockHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/mock/json":
            self.send_response(404)
            self.end_headers()
            self.wfile.write(b"Not Found")
            return
        body = json.dumps(MOCK_PAYLOAD).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format, *args):
        return


if __name__ == "__main__":
    server = HTTPServer(("0.0.0.0", 8080), MockHandler)
    server.serve_forever()
