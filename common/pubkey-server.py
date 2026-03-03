#!/usr/bin/env python3
import http.server, os

PUBKEY = open("/etc/wireguard/public.key").read().strip()

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(PUBKEY.encode())
        # Arrêt après la première requête
        os._exit(0)

    def log_message(self, *args):
        pass  # silencieux

http.server.HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
