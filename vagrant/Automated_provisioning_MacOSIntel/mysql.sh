#!/bin/bash
set -euo pipefail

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

sudo yum update -y
sudo yum install epel-release -y
sudo yum install git zip unzip -y
sudo yum install mariadb-server -y


# starting & enabling mariadb-server
sudo systemctl start mariadb
sudo systemctl enable mariadb
cd /tmp/
git clone -b main https://github.com/hkhcoder/vprofile-project.git
#restore the dump file for the application
sudo mysqladmin -u root password "$DB_ROOT_PASSWORD"
sudo mysql -u root -p"$DB_ROOT_PASSWORD" -e "DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1')"
sudo mysql -u root -p"$DB_ROOT_PASSWORD" -e "DELETE FROM mysql.user WHERE User=''"
sudo mysql -u root -p"$DB_ROOT_PASSWORD" -e "DELETE FROM mysql.db WHERE Db='test' OR Db='test\_%'"
sudo mysql -u root -p"$DB_ROOT_PASSWORD" -e "FLUSH PRIVILEGES"
sudo mysql -u root -p"$DB_ROOT_PASSWORD" -e "create database accounts"
sudo mysql -u root -p"$DB_ROOT_PASSWORD" -e "grant all privileges on accounts.* TO '$DB_USERNAME'@'localhost' identified by '$DB_PASSWORD'"
sudo mysql -u root -p"$DB_ROOT_PASSWORD" -e "grant all privileges on accounts.* TO '$DB_USERNAME'@'%' identified by '$DB_PASSWORD'"
sudo mysql -u root -p"$DB_ROOT_PASSWORD" accounts < /tmp/vprofile-project/src/main/resources/db_backup.sql
sudo mysql -u root -p"$DB_ROOT_PASSWORD" -e "FLUSH PRIVILEGES"

# Restart mariadb-server
sudo systemctl restart mariadb


#starting the firewall and allowing the mariadb to access from port no. 3306
sudo systemctl start firewalld
sudo systemctl enable firewalld
sudo firewall-cmd --get-active-zones
sudo firewall-cmd --permanent --zone=public --add-rich-rule='rule family="ipv4" source address="192.168.56.0/24" port protocol="tcp" port="3306" accept'
sudo firewall-cmd --reload
sudo systemctl restart mariadb
