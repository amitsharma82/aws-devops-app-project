# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A handoff of the "E-Mart" app for a DevOps exercise: three independent services with no shared build, plus a Docker setup that runs them. Each service has its own `Dockerfile`, `gateway/` holds the Nginx gateway, and `docker-compose.yml` runs all six containers. CI and Kubernetes/Helm files don't exist yet. `README.md` is the source of truth for the configuration contract, port map, network diagram, and release blockers. Keep it in sync when you change ports, env vars, routes, or health endpoints.

| Directory | Stack | Port | Data store |
| --- | --- | ---: | --- |
| `client-angular/` | Angular 22 (NgModules), Vitest + jsdom | 4200 (dev) | none |
| `emartapi-nodejs/` | Express + Mongoose, Node `>=20.19` | 5000 | MongoDB, database `epoc` |
| `bookapi-java/` | Spring Boot 4.2, Java 25 | 9000 | MySQL, database `books` (Flyway) |
| `gateway/` | Nginx (non-root, 8080) | 80 on the host | none |

## Commands

Run each from its own service directory. None of the apps loads `.env`; export it into the shell first (`set -a; . ../.env; set +a`). Copy `.env.example` to `.env` at the repo root before doing this.

```sh
# Whole stack (repo root). Compose reads .env itself; no export needed.
docker compose up -d --build
docker compose ps                     # all six should be healthy
docker compose logs -f books-api
docker compose up -d --build emart-api   # rebuild and replace one service
docker compose down                   # keeps data; down -v deletes the volumes

# Node API (emartapi-nodejs/)
npm ci
npm test               # node test/run.js: plain assert script over validation/*, no DB needed
npm start              # or: npm run server  (nodemon)
npm run create-admin   # one-time admin bootstrap from ADMIN_* env vars; refuses to overwrite

# Java Books API (bookapi-java/)
# Needs a Java 25 JDK and unzip; ./mvnw downloads Maven 3.9.16 and verifies its checksum.
# Java isn't installed locally, so either rely on docker build ./bookapi-java (it runs
# the tests) or run them in the same Maven image the Dockerfile uses:
docker run --rm -v "$PWD":/w -w /w maven:3.9-eclipse-temurin-25 mvn -B test
./mvnw test            # uses in-memory H2 in MySQL mode (properties set in the test class)
./mvnw test -Dtest=BookWorkApplicationTests#healthEndpointsReportApplicationAndDatabaseState
./mvnw package

# Angular (client-angular/)
npm ci
npm test               # ng test --watch=false: Vitest in Node with jsdom, no browser needed
npm test -- --include src/app/services/book.service.spec.ts
npm run build
npm start              # ng serve with proxy.conf.json
```

The Angular CLI needs Node `^22.22.3 || ^24.15` (see `engines`). The UI image build runs the unit tests before `ng build`, like the Java image.

## Architecture: the parts that span services

- **Routing by path prefix.** The browser always calls same-origin `/api/*` (Node) and `/webapi/*` (Java). The base paths are hardcoded in `client-angular/src/app/backend_config/backend-config.service.ts`. In dev, `client-angular/proxy.conf.json` forwards them (and `/images`) to `localhost:5000` and `localhost:9000`. In production, a gateway must provide the same routes. The Java controller mounts at `/webapi` itself, so the gateway must not strip the prefix. Node mounts `/api/user` and `/api/shop`.
- **Health endpoints** live at `/health/live` and `/health/ready` on both APIs. They sit outside the `/api` and `/webapi` prefixes, so they are not reachable through the dev proxy. Readiness checks MongoDB (`mongoose.connection.readyState`) for Node and MySQL for Java.
- **Config fails fast.** `emartapi-nodejs/config/keys.js` throws at require time if `MONGO_URI` or `JWT_SECRET` is missing, or if `JWT_SECRET` is shorter than 32 characters. SMTP settings are read in `config/mailer.js`. Java reads `SPRING_DATASOURCE_*` with no defaults in `application.properties`. Both APIs read CORS origins from env (`CORS_ORIGINS` is comma-separated for Node; `CORS_ALLOWED_ORIGIN` is a single value for Java). Node (`config/cors.js`) always allows a request whose `Origin` host equals its `Host`, because browsers send `Origin` on same-origin writes and the site must work at any address. Other unlisted origins get 403.
- **Auth.** `/api/user/login` issues HS256 JWTs (1h, claims `id`, `fname`, `lname`, `role`). In `routes/shop.js`:
  - `verifyToken` guards almost every shop route; `/api/shop/info` is public.
  - `requireAdmin` reads the role from MongoDB and guards product and category writes.
  - `requireSelf` makes every `:userId` route match the caller.
  - `GET /orders` gives non-admins only `user.ship` dates, which the order form needs for its booking check.

  The Java API verifies the same token with the shared `JWT_SECRET` (`security/BookAuthInterceptor.java`):
  - reads are public;
  - creating a book needs any valid token;
  - updates and deletes need `role` 1.

  Logged out, the Angular `token-interceptor.service.ts` still sends `Bearer null`, so public routes must ignore a bad token. Don't make them reject it.
- **Data rules from the security review:**
  - The user model has `password` with `select: false`, plus a `toJSON` that strips it. Login uses `.select("+password")`.
  - Orders store only a masked card number.
  - Product and category names reject `<` and `>`.
  - `HighlightPipe` matches on the raw text and HTML-escapes every piece before trusting the result.
  - Cart quantities must be whole numbers from 1 to 100, and product prices must be greater than 0.
- **Schema ownership.** The Java service runs `ddl-auto=validate`. Any change to `model/Book.java` needs a new Flyway migration in `src/main/resources/db/migration/` (`V2__...sql`, and so on). Hibernate will not alter tables. MongoDB collections are created by Mongoose on write.
- **Uploads.** Product images go through multer to `emartapi-nodejs/images/` on local disk and are served statically at `/images`. Any deployment needs persistent storage mounted there. Multer writes the file before the route runs, so every failure path must delete `req.file` (`removeImage` in `routes/shop.js`). An old image is deleted only after the product is saved, and a missing file is not an error.
- **Docker networking.** Compose service names are the hostnames: `ui:8080`, `emart-api:5000`, `books-api:9000`, `mongo`, `mysql`. `gateway/nginx.conf` routes `/` to the UI, `/api/` and `/images/` to Node, and `/webapi/` to Java. Image URLs are stored as `/images/<file>` paths, never built from `Host`. The gateway sets a CSP with `script-src 'self'`: the Angular build has `inlineCritical: false` for that reason, so no inline scripts or event handlers. It also rate-limits `/api/user/`; nginx matches that case-sensitively, so Express sets `case sensitive routing` to match. It re-resolves names through Docker DNS (`127.0.0.11`). The networks `emart-data` and `books-data` are `internal`; only the gateway publishes a port. Compose sets `MONGO_URI` and `SPRING_DATASOURCE_URL` itself; `PUBLIC_ORIGIN` sets both CORS origins.
- **Container constraints.** App containers have read-only root filesystems (writable: `/tmp`, plus the `emart-images` volume at `/app/images`), no capabilities, and run as non-root. Images have no npm or curl, so run admin tasks with `node scripts/create-admin.js` via `docker compose exec`. Base images are pinned by digest; update the digest and the comment next to it together.
- **Angular 22 defaults, overridden on purpose.**
  - The app is NgModule-based, so every component and pipe sets `standalone: false`.
  - Angular 21+ is zoneless and v22 components default to OnPush, but this code sets plain fields in `subscribe()` callbacks. So `main.ts` passes `provideZoneChangeDetection()`, and every component sets `changeDetection: ChangeDetectionStrategy.Eager`.
  - New components need the same settings, or their views silently stop updating.
  - `HttpClient` uses `withXhr()`, as the old `HttpClientModule` did.
  - `tsconfig.spec.json` includes `app.module.ts` so the test compiler can see the module that declares each component.
  - TypeScript 6 defaults to `strict`; `tsconfig.json` sets `strict: false` for this older code.
- **Spring Boot 4 is modular.** Features need their own starter (`spring-boot-starter-flyway`, `spring-boot-starter-webmvc`, `spring-boot-starter-webmvc-test`), and Flyway needs `flyway-mysql` for MySQL. Use `jakarta.*` imports, not `javax.*` (except `javax.sql`).
- **Email failures are non-fatal.** SMTP errors on register and login are logged and do not fail the request.

## Repo notes

- The git repo root is this directory, not the parent `coding-agents/` folder. The parent's `.github/modernize/` holds output from a Java-upgrade and assessment tool and is not part of this app.
- Bootstrap stays on 4.6 (with jQuery 3 and popper.js 1). Moving to Bootstrap 5 means rewriting template classes and `data-*` attributes.

## Claude Code tooling (`.claude/`)

- Hooks: `.env`/`.env.*` (not `.env.example`) cannot be read or edited, and Bash commands that name a `.env` file are blocked, since it holds live secrets. After any edit, `docker-compose.yml` is checked with `docker compose config`, `*/nginx.conf` with `nginx -t`, and Dockerfiles with hadolint. Fix what they report; to waive a hadolint rule, put `# hadolint ignore=DLxxxx` alone on the line above the instruction.
- `/verify-stack [--up] [--persistence]` runs the end-to-end, isolation and hardening checks (`.claude/skills/verify-stack/verify.sh`). Run it after changing containers or either API.
- `/bump-image [service|all]` updates pinned base-image digests and compares Docker Scout results.
- The `container-security-reviewer` agent reviews Dockerfile/compose/nginx changes against the hardening rules above.
