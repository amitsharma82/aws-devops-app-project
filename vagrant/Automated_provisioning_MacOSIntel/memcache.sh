#!/bin/bash
set -euo pipefail

sudo dnf install epel-release -y
sudo dnf install memcached -y
sudo sed -i 's|^OPTIONS=.*|OPTIONS="-l 192.168.56.24"|' /etc/sysconfig/memcached
sudo systemctl enable NetworkManager-wait-online.service
sudo mkdir -p /etc/systemd/system/memcached.service.d
sudo tee /etc/systemd/system/memcached.service.d/network-online.conf >/dev/null <<'EOF'
[Unit]
Wants=network-online.target
After=network-online.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now memcached
sudo firewall-cmd --permanent --zone=public --add-rich-rule='rule family="ipv4" source address="192.168.56.0/24" port protocol="tcp" port="11211" accept'
sudo firewall-cmd --reload
