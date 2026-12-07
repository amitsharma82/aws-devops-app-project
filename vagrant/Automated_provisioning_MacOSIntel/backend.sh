#!/bin/bash
trap 'rm -f /tmp/vprofile.env' EXIT
if [ -f /tmp/vprofile.env ]; then
    chmod 600 /tmp/vprofile.env
    set -a
    . /tmp/vprofile.env
    set +a
fi

: "${DB_ROOT_PASSWORD:?Set DB_ROOT_PASSWORD in .env}"
: "${DB_USERNAME:?Set DB_USERNAME in .env}"
: "${DB_PASSWORD:?Set DB_PASSWORD in .env}"
: "${RABBITMQ_USERNAME:?Set RABBITMQ_USERNAME in .env}"
: "${RABBITMQ_PASSWORD:?Set RABBITMQ_PASSWORD in .env}"

# MEmcache
yum install epel-release -y
yum install memcached -y
systemctl start memcached
systemctl enable memcached
systemctl status memcached
memcached -p 11211 -U 11111 -u memcached -d

# Rabbit
yum install socat -y
yum install erlang -y
yum install wget -y
wget https://www.rabbitmq.com/releases/rabbitmq-server/v3.6.10/rabbitmq-server-3.6.10-1.el7.noarch.rpm
rpm --import https://www.rabbitmq.com/rabbitmq-release-signing-key.asc
yum update
rpm -Uvh rabbitmq-server-3.6.10-1.el7.noarch.rpm
systemctl start rabbitmq-server
systemctl enable rabbitmq-server
systemctl status rabbitmq-server
echo "[{rabbit, [{loopback_users, []}]}]." > /etc/rabbitmq/rabbitmq.config
rabbitmqctl add_user "$RABBITMQ_USERNAME" "$RABBITMQ_PASSWORD"
rabbitmqctl set_user_tags "$RABBITMQ_USERNAME" administrator
systemctl restart rabbitmq-server

# Mysql
yum install mariadb-server -y

#mysql_secure_installation
sed -i 's/^127.0.0.1/0.0.0.0/' /etc/my.cnf

# starting & enabling mariadb-server
systemctl start mariadb
systemctl enable mariadb

#restore the dump file for the application
mysqladmin -u root password "$DB_ROOT_PASSWORD"
mysql -u root -p"$DB_ROOT_PASSWORD" -e "UPDATE mysql.user SET Password=PASSWORD('$DB_ROOT_PASSWORD') WHERE User='root'"
mysql -u root -p"$DB_ROOT_PASSWORD" -e "DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1')"
mysql -u root -p"$DB_ROOT_PASSWORD" -e "DELETE FROM mysql.user WHERE User=''"
mysql -u root -p"$DB_ROOT_PASSWORD" -e "DELETE FROM mysql.db WHERE Db='test' OR Db='test\_%'"
mysql -u root -p"$DB_ROOT_PASSWORD" -e "FLUSH PRIVILEGES"
mysql -u root -p"$DB_ROOT_PASSWORD" -e "create database accounts"
mysql -u root -p"$DB_ROOT_PASSWORD" -e "grant all privileges on accounts.* TO '$DB_USERNAME'@'localhost' identified by '$DB_PASSWORD'"
mysql -u root -p"$DB_ROOT_PASSWORD" -e "grant all privileges on accounts.* TO '$DB_USERNAME'@'app01' identified by '$DB_PASSWORD'"
mysql -u root -p"$DB_ROOT_PASSWORD" accounts < /vagrant/vprofile-repo/src/main/resources/db_backup.sql
mysql -u root -p"$DB_ROOT_PASSWORD" -e "FLUSH PRIVILEGES"

# Restart mariadb-server
systemctl restart mariadb