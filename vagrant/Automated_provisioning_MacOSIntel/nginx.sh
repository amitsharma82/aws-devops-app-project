#!/bin/bash
set -euo pipefail

# adding repository and installing nginx
apt update
apt install curl nginx -y
for attempt in {1..60}; do
  if curl --silent --fail --max-time 5 http://app01:8080/ >/dev/null; then
    break
  fi
  sleep 2
done
if ! curl --silent --fail --max-time 5 http://app01:8080/ >/dev/null; then
  echo "Application backend app01:8080 did not become ready" >&2
  exit 1
fi
cat <<EOT > vproapp
upstream vproapp {

 server app01:8080;

}

server {

  listen 80;

location / {

  proxy_pass http://vproapp;

}

}

EOT

mv vproapp /etc/nginx/sites-available/vproapp
rm -rf /etc/nginx/sites-enabled/default
ln -sfn /etc/nginx/sites-available/vproapp /etc/nginx/sites-enabled/vproapp

#starting nginx service and firewall
systemctl enable nginx
nginx -t
systemctl restart nginx
if ! curl --silent --fail --max-time 5 http://127.0.0.1/ >/dev/null; then
  echo "Nginx could not reach the application backend" >&2
  journalctl -u nginx -n 50 --no-pager >&2 || true
  exit 1
fi
