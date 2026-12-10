---
name: bump-image
description: Update a pinned base image digest in one or all Dockerfiles (or docker-compose.yml), rebuild, and compare Docker Scout findings before and after. Use when Alpine/Node/nginx/Temurin/MongoDB/MySQL publish security fixes.
disable-model-invocation: true
argument-hint: "[service|all]"
---

Update base images for: $ARGUMENTS (default: all).

Images in this repo are pinned by digest, with a comment above each `FROM` (or
`image:`) naming the tag it came from. Keep the two in sync.

| Where | Tag in the comment |
| --- | --- |
| `emartapi-nodejs/Dockerfile`, `client-angular/Dockerfile` (build stage) | `node:24-alpine` |
| `client-angular/Dockerfile` (runtime), `gateway/Dockerfile` | `nginxinc/nginx-unprivileged:mainline-alpine` |
| `bookapi-java/Dockerfile` | `maven:3.9-eclipse-temurin-25` / `eclipse-temurin:25-jre-alpine` |
| `docker-compose.yml` | `mongo:8.0`, `mysql:8.4` |
| `.claude/hooks/validate-infra.sh` | `NGINX_IMAGE` must match the gateway's nginx digest |

Steps, per image:

1. Record the current findings: `docker scout quickview emart/<service>:dev`.
2. Resolve the tag's current digest (tag pulls by name can fail on this machine, so
   always resolve and pin):
   `docker buildx imagetools inspect <tag> --format '{{json .Manifest}}' | jq -r .digest`
   If the digest is unchanged, say so and skip this image.
3. Update the digest, and the version in the comment above it if it changed
   (read the version from the image, e.g. `docker run --rm <image> node --version`).
4. Rebuild: `docker compose build <service>` (Java runs its tests during the build).
5. Rescan: `docker scout quickview emart/<service>:dev`, and for anything still
   critical/high: `docker scout cves emart/<service>:dev --only-severity critical,high`.
6. `docker compose up -d <service>` and wait for healthy.

Then:
- Run `/verify-stack` (or `.claude/skills/verify-stack/verify.sh`) to confirm the stack.
- Update the image table in `README.md` ("The Docker setup now uses these") if a
  version changed.
- Report a before/after table of critical/high counts per image, and list any
  remaining findings with their fixed version (or "no fix yet").
- Do not commit; the user commits explicitly.
