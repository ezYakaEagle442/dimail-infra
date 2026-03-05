#!/usr/bin/env python3
import http.server, os

PUBKEY = open("/etc/wireguard/public.key").read().strip()
PASSWORD = open("/opt/pubkey-password").read().strip()

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        auth = self.headers.get("Authorization", "")
        if auth != PASSWORD:
            self.send_response(401)
            self.end_headers()
            return
        self.send_response(200)
        self.end_headers()
        self.wfile.write(PUBKEY.encode())

http.server.HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
