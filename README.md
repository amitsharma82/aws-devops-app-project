# E-Mart application handoff

## Handoff status

This repository contains the Angular storefront, E-Mart Node.js API, and Java
Books API source, plus Dockerfiles for each service, an Nginx gateway and a
Docker Compose stack that runs everything locally (see
[Run with Docker Compose](#run-with-docker-compose)). CI, registry and
production orchestration files are not included yet.

The source now has external runtime configuration, a Flyway migration for the
Books API, and API health endpoints. It is **not approved for production yet**.
The Angular and Spring Boot stacks are old, and the Angular dependency audit
still reports critical findings. Review the release blockers below.

No database dump, backup, or seed data was supplied. The application starts
with empty databases.

## Architecture and request flow

| Component | Source directory | Default port | Responsibility |
| --- | --- | ---: | --- |
| Angular storefront | `client-angular/` | 4200 in development | Browser UI |
| E-Mart API | `emartapi-nodejs/` | 5000 | Users, products, cart, orders; MongoDB |
| Books API | `bookapi-java/` | 9000 | Books REST API; MySQL |
| MongoDB | Provision separately | 27017 | E-Mart data |
| MySQL | Provision separately | 3306 | Books data |

### Network diagram

```text
PRODUCTION TARGET (docker-compose.yml implements this locally, HTTP only)

  PUBLIC NETWORK
  Browser
    | HTTP :80 / HTTPS :443
    v
  Nginx gateway :80 / :443  [the only public service; TLS terminates here]
    |
    +-- GET / ---------> Angular static server :8080
    |
    +-- /api/*, /images/* --> E-Mart Node API :5000
    |                      |-- /health/live and /health/ready
    |                      |-- MongoDB TCP :27017 --> database epoc --> data volume
    |                      |-- SMTP -------------> SMTP_HOST:SMTP_PORT (example :587)
    |                      +-- uploaded images --> persistent storage mounted at
    |                                              emartapi-nodejs/images
    |
    +-- /webapi/* -----> Books Java API :9000
                           |-- /health/live and /health/ready
                           +-- MySQL TCP :3306 --> database books --> data volume

  PRIVATE APPLICATION AND DATA NETWORKS
  The Angular static server, APIs, databases, and storage are internal;
  database ports :27017 and :3306 are not exposed publicly.


LOCAL DEVELOPMENT (no gateway container)

  Browser -> Angular CLI :4200
                 | /api/*     -> Node API localhost:5000
                 + /webapi/*  -> Books API localhost:9000
```

The diagram is plain text so it remains visible in Markdown viewers that do
not render Mermaid. It describes the intended deployment layout, not deployed
infrastructure in this repository. Only the gateway's ports `80` and `443`
should be public. API, database, and upload-storage connections stay private.
The database hosts are deployment-specific and configured through `MONGO_URI`
and `SPRING_DATASOURCE_URL`. SMTP connects to `SMTP_HOST` on `SMTP_PORT`
(commonly 587 or 465, depending on the provider).

| Port | Service | Network use |
| ---: | --- | --- |
| 80 / 443 | Nginx gateway | Public HTTP / HTTPS entry point |
| 8080 | Angular static server | Internal UI service (non-root Nginx, so not 80) |
| 4200 | Angular CLI | Local development only; proxy in `proxy.conf.json` |
| 5000 | Node.js API | Internal `/api/*` and `/images/*`; health endpoints on same port |
| 9000 | Java Books API | Internal `/webapi/*`; health endpoints on same port |
| 27017 | MongoDB | Private Node API connection |
| 3306 | MySQL | Private Java API connection |
| `SMTP_PORT` | SMTP provider | Outbound Node API email; example uses 587 |

The gateway must also route `/images/*` to the Node API and pass the original
`Host` header: the Node API builds uploaded image URLs from it.

Examples: `GET /api/shop/info`, `GET /webapi/books`. The browser uses
same-origin API paths in production. Container-only service names are for
service-to-service traffic and must not be used in browser URLs.

## Configuration contract

Copy `.env.example` to `.env`, replace every placeholder, and never commit
`.env`. The applications read environment variables; they do not load `.env`
themselves. For local Bash development, export it in each service terminal:

```sh
set -a
. ./.env
set +a
```

In deployment, inject values through the platform's environment and secret
mechanisms instead of copying `.env` into an image.

### Node.js API

Required:

| Variable | Purpose |
| --- | --- |
| `MONGO_URI` | MongoDB connection string; database name is `epoc` |
| `JWT_SECRET` | Random signing key; at least 32 characters |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_SECURE` | SMTP server settings |
| `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM` | SMTP authentication and sender |

Optional:

| Variable | Default | Purpose |
| --- | --- | --- |
| `PORT` | `5000` | HTTP listen port |
| `CORS_ORIGINS` | `http://localhost:4200` | Comma-separated allowed browser origins |

The API requires Node.js `>=20.19`. It fails at startup if required settings
are missing or invalid. SMTP delivery failures are logged and do not undo a
successful account/login request. Credentials previously embedded in source
were removed; rotate them if they were ever used.

Self-registration always creates a normal user. To create the first admin,
set the `ADMIN_*` values in `.env.example` and run `npm run create-admin` from
`emartapi-nodejs/`. The command hashes the password and refuses to overwrite
an existing account.

### Java Books API

| Variable | Default | Purpose |
| --- | --- | --- |
| `SERVER_PORT` | `9000` | HTTP listen port |
| `SPRING_DATASOURCE_URL` | required | JDBC URL for the `books` database |
| `SPRING_DATASOURCE_USERNAME` | required | Database application user |
| `SPRING_DATASOURCE_PASSWORD` | required | Database password |
| `CORS_ALLOWED_ORIGIN` | `http://localhost:4200` | Allowed browser origin |

Use a least-privilege database account, not `root`. Create the database before
the API starts.

### Angular storefront

The app calls `/api` and `/webapi` on the same origin. During development,
`npm start` uses `client-angular/proxy.conf.json` to proxy those paths to local
APIs on ports 5000 and 9000. In production, the gateway must provide equivalent
routes. The separate Books service has been corrected to use `/webapi/books`.

## Data, migrations, and health

- **MongoDB:** `MONGO_URI` must point to a reachable MongoDB instance and the
  `epoc` database. Mongoose creates collections as data is written. Persist
  MongoDB's data directory (normally `/data/db`).
- **MySQL:** create the `books` database and grant the Java application user
  schema/table permissions. Flyway applies
  `bookapi-java/src/main/resources/db/migration/V1__create_books_data.sql`.
  Hibernate validates the schema at startup; it does not automatically alter
  production tables.
- **Backups:** no database data, migrations beyond the initial schema, or
  backup/restore procedure was supplied. Define and test backup/restore before
  production.
- **Node health:** `/health/live` checks that the process responds;
  `/health/ready` returns ready only when MongoDB is connected.
- **Java health:** `/health/live` checks the process;
  `/health/ready` checks MySQL connectivity.
- **Uploads:** the Node API writes product images under
  `emartapi-nodejs/images`. Mount persistent storage there if uploads must
  survive container replacement.

## Run with Docker Compose

`docker-compose.yml` runs six containers that reach each other by service
name: `gateway`, `ui`, `emart-api`, `books-api`, `mongo` and `mysql`.

```sh
cp .env.example .env     # then set every value, including the
                         # "Docker Compose" section
docker compose up -d --build
docker compose ps        # wait until all six are healthy
open http://localhost
```

| Service | Built from | Listens on | Networks |
| --- | --- | ---: | --- |
| `gateway` | `gateway/` | 8080, published as `GATEWAY_PORT` (80) | frontend |
| `ui` | `client-angular/` | 8080 | frontend |
| `emart-api` | `emartapi-nodejs/` | 5000 | frontend, emart-data |
| `books-api` | `bookapi-java/` | 9000 | frontend, books-data |
| `mongo` | `mongo:8.0` | 27017 | emart-data |
| `mysql` | `mysql:8.4` | 3306 | books-data |

- Only the gateway publishes a port. `emart-data` and `books-data` are
  internal networks, so each database is reachable only by its own API and
  has no internet access.
- Compose sets `MONGO_URI`, `SPRING_DATASOURCE_URL` and the CORS origins
  itself, using service names. On first start, `mongo/init/` creates the
  `emart_app` user (readWrite on `epoc`) and MySQL creates the `books`
  database and its user; Flyway then creates the tables.
- Data lives in the `mongo-data`, `mysql-data` and `emart-images` volumes.
  `docker compose down` keeps them; `docker compose down -v` deletes all data.
  Database users and passwords are applied only when a volume is first created.
- Application containers run as non-root with a read-only filesystem, no Linux
  capabilities and memory limits.
- To create the first admin:
  `docker compose exec -e ADMIN_EMAIL=... -e ADMIN_PASSWORD=... -e ADMIN_CARD_ID=... -e ADMIN_FIRST_NAME=... -e ADMIN_LAST_NAME=... -e ADMIN_CITY=... -e ADMIN_STREET=... emart-api node scripts/create-admin.js`
  (the image has no npm).

## Build and test

Run each service in its own terminal. Start MongoDB and MySQL first and export
the required settings.

Angular:

```sh
cd client-angular
npm ci
npm test -- --watch=false --browsers=ChromeHeadless
npm run build
npm start
```

Node.js API:

```sh
cd emartapi-nodejs
npm ci
npm test
npm start
```

Java Books API:

```sh
cd bookapi-java
./mvnw test
./mvnw package
```

The `.mvn/wrapper/` files are missing from the repository, so `./mvnw` does not
work until the wrapper is regenerated. The Docker build uses the official Maven
image instead, and runs the tests during `docker build`.

The Java test profile uses an in-memory H2 database. The production API uses
MySQL and the Flyway migration. Angular tests require a ChromeHeadless
installation.

## Container image references

These are historical references from the deployment setup that was removed,
not approved production versions:

| Workload | Previous reference |
| --- | --- |
| Angular build and Node API | `node:14` |
| Angular web server | `nginx:latest` |
| Java API | `openjdk:8` |
| MongoDB | `mongo:4` |
| MySQL | `mysql:8.0.33` |

The Docker setup now uses these, each pinned by digest:

| Workload | Image |
| --- | --- |
| Node API, Angular build stage | `node:24-alpine` (Node 24.24.0) |
| Angular web server, gateway | `nginxinc/nginx-unprivileged:mainline-alpine` (1.31.7) |
| Java build / runtime | `maven:3.9-eclipse-temurin-11` / `eclipse-temurin:11-jre-alpine` |
| MongoDB | `mongo:8.0` (8.0.40) |
| MySQL | `mysql:8.4` (8.4.13 LTS) |

Flyway 6.4.4 (from Spring Boot 2.3.1) logs that MySQL 8.4 is newer than it has
been tested with; the migration works. Choose maintained versions compatible
with the application, test them, and pin exact tags or image digests. Avoid floating tags such as `latest`. The
Node API now requires Node.js `>=20.19`; the Angular 12/Webpack build is old
and needs modernization before using a current production build image.

## Release blockers and DevOps actions

1. **Upgrade and audit dependencies.** The current Angular lockfile audit
   reports 112 findings; 12 affect production dependencies, including 1
   critical. Compatible fixes alone cannot resolve them without a major
   Angular/toolchain upgrade. The Node API's production dependency audit
   reports no findings, but its full audit has 2 moderate development-only
   findings. Re-run audits before release. Spring Boot 2.3.1 and the Java 8
   target also need a supported upgrade plan. The current Angular 12/Webpack
   build requires a legacy OpenSSL compatibility flag under Node 26; do not
   carry that workaround into production.
2. **Confirm application security.** The Books API CRUD routes currently have
   no authentication. Decide the intended access-control design before
   exposing write operations publicly. Rotate any credentials that were
   previously committed.
3. **Publish images.** Separate images for the UI, Node API, Java API and
   gateway now build from this repository. Publish them to an approved
   registry with immutable release tags.
4. **Provision MongoDB and MySQL** with secrets, network policy, durable
   storage, backups, and tested restore procedures.
5. **Enable TLS on the gateway.** `gateway/` routes the UI, `/api` and
   `/images` to Node port 5000, and `/webapi` to Java port 9000, over HTTP
   only. Add TLS and set `PUBLIC_ORIGIN` to the production origin.
6. **Define operations requirements:** resources, scaling, logs/metrics,
   alerts, release strategy, and rollback procedure; then smoke-test health
   and API endpoints through the intended network paths.

Jenkins or other CI, Helm/Kubernetes manifests, registry details, production
domain/TLS values, and resource/SLO requirements are not supplied yet; they
need to be created or agreed by the DevOps team.
