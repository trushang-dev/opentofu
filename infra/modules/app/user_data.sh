#!/bin/bash

# Update system and install dependencies
yum update -y
yum install -y python3 python3-pip httpd

# Create app directory
mkdir -p /opt/app

# Write database connection info to .env file
cat > /opt/app/.env << EOF
DB_HOST=${db_endpoint}
DB_SECRET_ARN=${db_secret_arn}
EOF

# Create a simple health check endpoint (Python HTTP server)
cat > /opt/app/health_server.py << 'EOF'
#!/usr/bin/env python3
import http.server
import socketserver
import os

class HealthCheckHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/health':
            self.send_response(200)
            self.send_header('Content-type', 'text/plain')
            self.end_headers()
            self.wfile.write(b'OK\n')
        else:
            self.send_response(404)
            self.send_header('Content-type', 'text/plain')
            self.end_headers()
            self.wfile.write(b'Not Found\n')

PORT = 8080
with socketserver.TCPServer(("", PORT), HealthCheckHandler) as httpd:
    print(f"Health check server running on port {PORT}")
    httpd.serve_forever()
EOF

# Create systemd service for health check server
cat > /etc/systemd/system/health-server.service << EOF
[Unit]
Description=Health Check HTTP Server
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/app
ExecStart=/usr/bin/python3 /opt/app/health_server.py
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

# Start the health check server
systemctl daemon-reload
systemctl enable health-server
systemctl start health-server

# Create a simple HTML page for testing
cat > /var/www/html/index.html << EOF
<!DOCTYPE html>
<html>
<head>
    <title>3-Tier App</title>
</head>
<body>
    <h1>3-Tier Application is Running</h1>
    <p>This is a placeholder application running on Amazon Linux 2023.</p>
    <p>Database endpoint: ${db_endpoint}</p>
    <p>Health check endpoint: <a href="/health">/health</a></p>
</body>
</html>
EOF