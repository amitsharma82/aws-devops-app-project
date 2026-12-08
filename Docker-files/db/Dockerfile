# MySQL 8.4 LTS (8.0 reached end of life in April 2026)
FROM mysql:8.4

ENV MYSQL_DATABASE=accounts

# Runs once, on first start with an empty data directory
COPY db_backup.sql /docker-entrypoint-initdb.d/01-db_backup.sql
