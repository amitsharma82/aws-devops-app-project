# Prerequisites
#
- JDK 17 or 21
- Maven 3.9
- MySQL 8

# Technologies 
- Spring MVC
- Spring Security
- Spring Data JPA
- Maven
- JSP
- Tomcat
- MySQL
- Memcached
- Rabbitmq
- ElasticSearch
# Database
Here,we used Mysql DB 
sql dump file:
- /src/main/resources/db_backup.sql
- db_backup.sql file is a mysql dump file.we have to import this dump to mysql db server
- > mysql -u <user_name> -p accounts < db_backup.sql

## Local credentials

The Vagrant provisioning scripts and application configuration read credentials
from environment variables. For the Intel Vagrant setup, create a private
environment file from the example before provisioning:

```sh
cp vagrant/Automated_provisioning_MacOSIntel/.env.example vagrant/Automated_provisioning_MacOSIntel/.env
chmod 600 vagrant/Automated_provisioning_MacOSIntel/.env
```

Replace the example values with unique passwords. The `.env` file is ignored by
Git. Vagrant transfers it only to the database, RabbitMQ, and application VMs
during provisioning. The setup scripts remove the temporary copy, while Tomcat
keeps only the runtime credentials it needs for the application's database,
RabbitMQ, and admin account. Do not commit the `.env` file.
On a fresh stack build, Tomcat also updates the seeded admin account's password
hash from `SPRING_SECURITY_USER_PASSWORD`, so the configured username and
password can be used to sign in.

Database, Memcached, RabbitMQ, and Tomcat service ports are restricted to the
Vagrant private subnet (`192.168.56.0/24`). Access the web app through Nginx at
`http://192.168.56.21/`...


