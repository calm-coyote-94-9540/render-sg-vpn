#!/bin/bash
set -e
: "${VLESS_UUID:?VLESS_UUID env var is required}"
PORT="${PORT:-10000}"
mkdir -p /usr/local/etc/xray /var/log/nginx /var/lib/nginx
cat > /usr/local/etc/xray/config.json <<EOF
{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "port": 10001,
      "protocol": "vless",
      "settings": {
        "clients": [ { "id": "$VLESS_UUID", "flow": "" } ],
        "decryption": "none"
      },
      "streamSettings": { "network": "ws", "wsSettings": { "path": "/ray" }, "security": "none" }
    }
  ],
  "outbounds": [ { "protocol": "freedom", "tag": "direct" } ]
}
EOF
/usr/local/bin/xray -test -config /usr/local/etc/xray/config.json
cat > /etc/nginx/nginx.conf <<EOF
user www-data;
worker_processes 1;
pid /tmp/nginx.pid;
error_log /var/log/nginx/error.log warn;
events { worker_connections 512; }
http {
  access_log /var/log/nginx/access.log;
  server {
    listen $PORT;
    location / { return 200 "ok\n"; }
    location /ray {
      proxy_pass http://127.0.0.1:10001;
      proxy_http_version 1.1;
      proxy_set_header Upgrade \$http_upgrade;
      proxy_set_header Connection "upgrade";
      proxy_set_header Host \$host;
      proxy_read_timeout 3600s;
    }
  }
}
EOF
/usr/local/bin/xray -config /usr/local/etc/xray/config.json &
exec nginx -g 'daemon off;'
