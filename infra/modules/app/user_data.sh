#!/bin/bash
# Placeholder app — replace with your real application deployment.
# Serves GET /health -> 200 OK on port 8080.

mkdir -p /opt/app

cat > /opt/app/.env <<EOF
DB_HOST=${db_endpoint}
DB_SECRET_ARN=${db_secret_arn}
EOF

cat > /opt/app/server.py <<'PYEOF'
#!/usr/bin/env python3
import http.server
import socketserver

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.end_headers()
            self.wfile.write(b"OK\n")
        else:
            self.send_response(404)
            self.end_headers()

    def log_message(self, fmt, *args):
        pass  # silence access log noise in journal

with socketserver.TCPServer(("", 8080), Handler) as httpd:
    httpd.serve_forever()
PYEOF

cat > /etc/systemd/system/app.service <<EOF
[Unit]
Description=Placeholder app
After=network.target

[Service]
Type=simple
User=nobody
ExecStart=/usr/bin/python3 /opt/app/server.py
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now app
