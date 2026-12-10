---
name: verify-stack
description: Run the end-to-end check of the E-Mart Docker Compose stack through the gateway - health, Node + MongoDB, Java + MySQL, network isolation, container hardening, and optionally persistence across a restart. Use after changing Dockerfiles, docker-compose.yml, gateway config, or either API.
disable-model-invocation: true
argument-hint: "[--up] [--persistence]"
allowed-tools: Bash(.claude/skills/verify-stack/verify.sh:*)
---

Run the stack check from the repo root and report the result.

```sh
.claude/skills/verify-stack/verify.sh $ARGUMENTS
```

- `--up` builds and starts the stack first (`docker compose up -d --build`).
- `--persistence` also runs `docker compose down` + `up` mid-test and checks the user,
  product, uploaded image and book survived. It restarts every container, so only
  pass it when the user asked for it.

The script prints PASS/FAIL per check and exits with the number of failures.

What it covers:
1. All 6 containers healthy, no restarts.
2. Gateway: `/`, SPA fallback, `/healthz`, and that API health endpoints are not exposed.
3. Node + MongoDB: register, login (JWT), products 401 without / 200 with token,
   a test admin (promoted in MongoDB) uploads a product image; the image URL is a
   `/images/` path even with a forged `Host`, and is served.
4. Access control: normal users get 403 for product and category writes and for
   other users' carts and orders. HTML product names are rejected. No password hash
   appears in responses, and cards are stored masked. Non-admins see only ship dates
   in `GET /orders`. Login errors are identical for unknown email and wrong password.
   The CSP header is present and `index.html` has no inline handlers. Code review
   fixes: bad cart quantities and product prices get 400; failed edits keep the old
   image and leave no orphan upload; deleting a product whose image file is missing
   does not crash the API; an empty cart cannot start an order (400, no hang);
   same-origin requests at another address work, and foreign origins get 403.
   A mixed-case `/api/User/login` gets 404, so it cannot skip the rate limit.
   Logins and registers wait out the gateway's rate limit (429), so runs can be
   back to back.
5. Java + MySQL: public reads (also with `Bearer null`); create needs a token (401
   without), update and delete need an admin (403 as a user). Also covers the UI's
   exact create payload, search, published list, invalid JSON 400 and foreign-origin
   CORS 403. Cleanup then deletes the product, image, book, order and both test
   users (users and orders through `mongosh` in the mongo container).
6. Isolation: only the gateway port is open on the host; each API resolves only its
   own database; `ui`/`gateway` resolve neither; databases have no internet.
7. Hardening: app containers are read-only, drop all capabilities, run non-root.

When reporting:
- Lead with the `Result:` line.
- For each FAIL, say what it means and the likely cause, then check
  `docker compose logs <service> --since 5m` before guessing. Do not fix anything
  unless the user asks.
- Running it twice within a minute can hit the gateway's login rate limit (429).
- Only the script is pre-approved. Any other command (including `docker compose
  logs`) goes through the normal permission prompt; never run `down -v`.
