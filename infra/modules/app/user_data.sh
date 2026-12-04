#!/bin/bash
# =============================================================================
# PLACEHOLDER APPLICATION — replace this entire script before production use.
#
# What this script does:
#   - Writes DB_HOST and DB_SECRET_ARN to /opt/app/.env for reference.
#   - Starts a minimal Python HTTP server on port 8080 that returns 200 OK
#     on GET /health (required for ALB health checks to pass).
#
# What this script does NOT do:
#   - It does NOT connect to MySQL. The placeholder app has no database logic.
#   - It does NOT read the secret from Secrets Manager at runtime.
#   - It does NOT run any real application workload.
#
# To deploy a real application:
#   1. Replace this script with your app's install and start commands.
#   2. Ensure your app listens on port 8080 (or update app_port in tfvars).
#   3. Ensure GET /health returns HTTP 200 so the ALB health check passes.
#   4. Read DB credentials from Secrets Manager using the ARN in DB_SECRET_ARN.
# =============================================================================

mkdir -p /opt/app

# Write connection hints to .env — the placeholder app does not read these.
# Your real application should read DB_SECRET_ARN and fetch credentials from
# Secrets Manager at startup rather than storing the password in plaintext.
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
