#!/bin/sh
# PostToolUse (Edit|Write): validate infrastructure files right after Claude edits them.
#   docker-compose.yml -> docker compose config
#   */nginx.conf       -> nginx -t in the same image the service uses
#   */Dockerfile       -> hadolint (errors and warnings)
# Exit 2 sends the problem back to Claude. Skips quietly if Docker isn't running.
file=$(jq -r '.tool_input.file_path // empty')
[ -z "$file" ] && exit 0
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
docker info >/dev/null 2>&1 || exit 0

# Same digest as gateway/Dockerfile and client-angular/Dockerfile (nginx-unprivileged mainline-alpine).
NGINX_IMAGE=nginxinc/nginx-unprivileged@sha256:b5047b9b76845eac124358373c6852377c52e4b05834a47647e955dd91cb8f1e
# Haskell Dockerfile Linter 2.16.1 (latest-alpine), pinned by digest.
HADOLINT_IMAGE=hadolint/hadolint@sha256:852e4609764fec1b365d00938c39b88e985ed0cee41232a0a7650806f785965c

fail() { printf '%s\n' "$1" >&2; printf '%s\n' "$2" >&2; exit 2; }

case "$file" in
  */docker-compose.yml|*/docker-compose.yaml|*/compose.yml|*/compose.yaml)
    out=$(docker compose --project-directory "$root" -f "$file" config -q 2>&1) \
      || fail "docker compose config failed for $file:" "$out" ;;

  */nginx.conf)
    # The gateway resolves service names through Docker DNS, so test it on the
    # compose network if the stack is up; otherwise on a throwaway network with
    # stub hosts so 'resolve' upstreams still parse.
    net=""; docker network inspect emart_frontend >/dev/null 2>&1 && net="--network emart_frontend"
    out=$(docker run --rm -q $net \
          --add-host ui:127.0.0.1 --add-host emart-api:127.0.0.1 --add-host books-api:127.0.0.1 \
          -v "$file:/etc/nginx/conf.d/default.conf:ro" --entrypoint nginx "$NGINX_IMAGE" -t 2>&1) \
      || fail "nginx -t failed for $file:" "$out" ;;

  */Dockerfile|*/Dockerfile.*|*.Dockerfile)
    # DL3018 (pin apk versions) is ignored: images run 'apk upgrade' on purpose
    # and are pinned by base-image digest instead.
    out=$(docker run --rm -q -i "$HADOLINT_IMAGE" hadolint --no-color --failure-threshold warning --ignore DL3018 - < "$file" 2>&1) \
      || fail "hadolint found problems in $file:" "$out" ;;
esac
exit 0
