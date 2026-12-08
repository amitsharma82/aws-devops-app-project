# vProfile

A multi-tier Java web app used to practise DevOps: users sign up, log in and
manage a profile. Behind it are a database, a cache, a message queue and an
optional search engine. It runs locally with Docker Compose and is used for
development and testing only.

## Architecture

```
browser ──► vproweb (Nginx :80) ──► vproapp (Tomcat :8080)
                                        ├──► vprodb      (MySQL :3306)
                                        ├──► vprocache01 (Memcached :11211)
                                        ├──► vpromq01    (RabbitMQ :5672)
                                        └──► vproes01    (Elasticsearch :9200, optional)
```

| Container | Image | Volume | Port | Role |
| --- | --- | --- | --- | --- |
| `vproweb` | built from `Docker-files/web` (nginx:stable-alpine) | none | **80 → host** | Reverse proxy, the only way in |
| `vproapp` | built from `Docker-files/app` (tomcat:10.1-jre25) | `vproapp-uploads` → `/usr/local/tomcat/tmpFiles` | 8080 (internal) | The Java app (runs as non-root user `tomcat`) |
| `vprodb` | built from `Docker-files/db` (mysql:8.4) | `vprodb-data` → `/var/lib/mysql` | 3306 (internal) | `accounts` database, seeded on first start |
| `vprocache01` | memcached:1.6-alpine | none | 11211 (internal) | Caches user lookups |
| `vpromq01` | rabbitmq:4-alpine | none | 5672 (internal) | Message queue demo |
| `vproes01` | elasticsearch:7.17.25 | none | **9200 → 127.0.0.1 only** | Search demo, only with `--profile search` |

RabbitMQ and Elasticsearch have no volume on purpose: the app only uses
auto-delete queues, and the search index is a copy of MySQL that can be
rebuilt from `/user/elasticsearch`.

## Tech stack

- Java 25, Maven 3.9
- Spring MVC 6.2, Spring Security 6.5, Spring Data JPA 3.5, Hibernate, JSP
- Tomcat 10.1 (Jakarta EE 10)
- MySQL 8.4, Memcached 1.6, RabbitMQ 4, Elasticsearch 7.17 (Java API Client)
- JUnit 5 and Mockito for tests

## Quick start (Docker Compose)

Requirements: Docker with Compose v2, and port 80 free.

```bash
cp .env.example .env        # then edit .env and set real passwords
docker compose up -d --build
```

Open <http://localhost> and register a new user.

To include Elasticsearch:

```bash
docker compose --profile search up -d --build
```

Useful commands:

```bash
docker compose ps                 # status and health
docker compose logs -f vproapp    # app logs
docker compose down               # stop, keep data
docker compose down -v            # stop and delete the database and uploads
```

The first start takes a minute: the app waits until MySQL and RabbitMQ report
healthy, and MySQL loads `Docker-files/db/db_backup.sql` into `accounts`. That
seed only runs when the `vprodb-data` volume is empty.

## Configuration

All secrets come from `.env`, which is git-ignored. `.env.example` is the
template.

| Variable | Required | Used for |
| --- | --- | --- |
| `MYSQL_ROOT_PASSWORD` | yes | MySQL root password |
| `APP_DB_USERNAME` | no (default `root`) | Database user the app logs in as |
| `APP_DB_PASSWORD` | no (defaults to `MYSQL_ROOT_PASSWORD`) | That user's password |
| `RABBITMQ_DEFAULT_USER` | yes | RabbitMQ user |
| `RABBITMQ_DEFAULT_PASS` | yes | RabbitMQ password |

Service hostnames and ports are set in
[`src/main/resources/application.properties`](src/main/resources/application.properties).
They match the container names above. Elasticsearch can be pointed elsewhere
with `ELASTICSEARCH_HOST` and `ELASTICSEARCH_PORT`.

## Using the app

| Page | What it does |
| --- | --- |
| `/registration`, `/login` | Sign up and log in |
| `/welcome` | Home page after login |
| `/users`, `/users/{id}` | User list and details. The first view of a user reads MySQL and stores it in Memcached; later views come from the cache |
| `/user/{username}` | Edit your profile |
| `/upload` | Upload a profile image (max 128 KB) |
| `/user/rabbit` | Opens a RabbitMQ connection and shows the result |
| `/user/elasticsearch` | Copies users from MySQL into Elasticsearch |
| `/rest/users/view/{id}` | Reads a user back from Elasticsearch |

## Build and test without Docker

Requirements: JDK 25 and Maven 3.9.

```bash
mvn clean package     # compiles, runs the tests, builds target/vprofile-v2.war
mvn test              # tests only
```

To run the WAR outside Docker you need MySQL, Memcached and RabbitMQ reachable
under the hostnames in `application.properties` (or change them), and the
environment variables from the table above set. Load the schema with:

```bash
mysql -u root -p accounts < Docker-files/db/db_backup.sql
```

## Security notes

- No secrets are committed. The app reads credentials from environment
  variables, and the containers refuse to start if the required ones are missing.
- Passwords are stored with BCrypt. CSRF protection is on, and state-changing
  actions use POST.
- Users can only view and edit their own profile. Failed logins are written to
  the app log.
- The app container runs as a non-root user. Only Nginx publishes a port to
  your network; Elasticsearch (when enabled) is bound to `127.0.0.1` only.
- MySQL 8.4 data cannot be opened by MySQL 8.0 again. Back up the `vprodb-data`
  volume before you change the MySQL version.

## Repository layout

| Path | Contents |
| --- | --- |
| `src/` | Application code, JSP views, static assets and tests |
| `Docker-files/app` | Multi-stage Dockerfile: Maven build, then Tomcat runtime |
| `Docker-files/db` | MySQL image with the seed data |
| `Docker-files/web` | Nginx image and its proxy config |
| `docker-compose.yml` | The full stack |

