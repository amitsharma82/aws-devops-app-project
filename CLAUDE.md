# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A handoff of the "E-Mart" app for a DevOps exercise: three independent services with no shared build. Dockerfiles, Compose, CI, gateway, and Kubernetes/Helm files are **intentionally absent**; creating them is the exercise. `README.md` is the source of truth for the configuration contract, port map, network diagram, and release blockers. Keep it in sync when you change ports, env vars, routes, or health endpoints.

| Directory | Stack | Port | Data store |
| --- | --- | ---: | --- |
| `client-angular/` | Angular 12, Karma/Jasmine | 4200 (dev) | none |
| `emartapi-nodejs/` | Express + Mongoose, Node `>=20.19` | 5000 | MongoDB, database `epoc` |
| `bookapi-java/` | Spring Boot 2.3.1, Java 8 target, Maven wrapper | 9000 | MySQL, database `books` (Flyway) |

## Commands

Run each from its own service directory. None of the apps loads `.env`; export it into the shell first (`set -a; . ../.env; set +a`). Copy `.env.example` to `.env` at the repo root before doing this.

```sh
# Node API (emartapi-nodejs/)
npm ci
npm test               # node test/run.js: plain assert script over validation/*, no DB needed
npm start              # or: npm run server  (nodemon)
npm run create-admin   # one-time admin bootstrap from ADMIN_* env vars; refuses to overwrite

# Java Books API (bookapi-java/)
./mvnw test            # uses in-memory H2 in MySQL mode (properties set in the test class)
./mvnw test -Dtest=BookWorkApplicationTests#healthEndpointsReportApplicationAndDatabaseState
./mvnw package

# Angular (client-angular/)
npm ci
npm test -- --watch=false --browsers=ChromeHeadless   # needs a local Chrome
npm test -- --watch=false --browsers=ChromeHeadless --include src/app/services/book.service.spec.ts
npm run build
npm start              # ng serve with proxy.conf.json
```

On current Node versions, the Angular 12/Webpack build needs `NODE_OPTIONS=--openssl-legacy-provider`. Use it only for local work and never put it in production images.

## Architecture: the parts that span services

- **Routing by path prefix.** The browser always calls same-origin `/api/*` (Node) and `/webapi/*` (Java). The base paths are hardcoded in `client-angular/src/app/backend_config/backend-config.service.ts`. In dev, `client-angular/proxy.conf.json` forwards them to `localhost:5000` and `localhost:9000`. In production, a gateway must provide the same routes. The Java controller mounts at `/webapi` itself, so the gateway must not strip the prefix. Node mounts `/api/user` and `/api/shop`.
- **Health endpoints** live at `/health/live` and `/health/ready` on both APIs. They sit outside the `/api` and `/webapi` prefixes, so they are not reachable through the dev proxy. Readiness checks MongoDB (`mongoose.connection.readyState`) for Node and MySQL for Java.
- **Config fails fast.** `emartapi-nodejs/config/keys.js` throws at require time if `MONGO_URI` or `JWT_SECRET` is missing, or if `JWT_SECRET` is shorter than 32 characters. SMTP settings are read in `config/mailer.js`. Java reads `SPRING_DATASOURCE_*` with no defaults in `application.properties`. Both APIs read CORS origins from env (`CORS_ORIGINS` is comma-separated for Node; `CORS_ALLOWED_ORIGIN` is a single value for Java).
- **Auth exists only in Node.** `/api/user/login` issues HS256 JWTs (1h). `verifyToken` in `routes/shop.js` guards almost every shop route; `/api/shop/info` is public. The Angular `token-interceptor.service.ts` attaches the token. The Java Books CRUD routes have **no authentication**, which is a known release blocker.
- **Schema ownership.** The Java service runs `ddl-auto=validate`. Any change to `model/Book.java` needs a new Flyway migration in `src/main/resources/db/migration/` (`V2__...sql`, and so on). Hibernate will not alter tables. MongoDB collections are created by Mongoose on write.
- **Uploads.** Product images go through multer to `emartapi-nodejs/images/` on local disk and are served statically at `/images`. Any deployment needs persistent storage mounted there.
- **Email failures are non-fatal.** SMTP errors on register and login are logged and do not fail the request.

## Repo notes

- The git repo root is this directory, not the parent `coding-agents/` folder. The parent's `.github/modernize/` holds output from a Java-upgrade and assessment tool and is not part of this app.
- Known debt from the README: Angular 12 has critical audit findings and needs a major upgrade, and Spring Boot 2.3.1 with Java 8 is out of support. Do not treat a passing build as production-ready.
