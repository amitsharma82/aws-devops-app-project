#!/bin/bash
set -euo pipefail

trap 'rm -f /tmp/vprofile.env' EXIT
if [ -f /tmp/vprofile.env ]; then
    chmod 600 /tmp/vprofile.env
    set -a
    . /tmp/vprofile.env
    set +a
fi

: "${RABBITMQ_USERNAME:?Set RABBITMQ_USERNAME in .env}"
: "${RABBITMQ_PASSWORD:?Set RABBITMQ_PASSWORD in .env}"

sudo yum install epel-release -y
sudo yum update -y
sudo yum install wget -y
cd /tmp/
dnf -y install centos-release-rabbitmq-38
 dnf --enablerepo=centos-rabbitmq-38 -y install rabbitmq-server
 systemctl enable --now rabbitmq-server
sudo firewall-cmd --permanent --zone=public --add-rich-rule='rule family="ipv4" source address="192.168.56.0/24" port protocol="tcp" port="5672" accept'
sudo firewall-cmd --reload
sudo systemctl start rabbitmq-server
sudo systemctl enable rabbitmq-server
sudo systemctl status rabbitmq-server
sudo sh -c 'echo "[{rabbit, [{loopback_users, []}]}]." > /etc/rabbitmq/rabbitmq.config'
if sudo rabbitmqctl list_users | awk -v username="$RABBITMQ_USERNAME" '$1 == username { found = 1 } END { exit !found }'; then
    sudo rabbitmqctl change_password "$RABBITMQ_USERNAME" "$RABBITMQ_PASSWORD"
else
    sudo rabbitmqctl add_user "$RABBITMQ_USERNAME" "$RABBITMQ_PASSWORD"
fi
sudo rabbitmqctl set_user_tags "$RABBITMQ_USERNAME" administrator
sudo rabbitmqctl set_permissions -p / "$RABBITMQ_USERNAME" ".*" ".*" ".*"
sudo systemctl restart rabbitmq-server
