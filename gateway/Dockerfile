# E-Mart API gateway (Nginx reverse proxy)
# Tag nginxinc/nginx-unprivileged:mainline-alpine (nginx 1.31.7), pinned by
# digest; the same base as the Angular storefront. Runs as the nginx user
# and listens on 8080. Compose publishes it on the host's port 80.
FROM nginxinc/nginx-unprivileged@sha256:b5047b9b76845eac124358373c6852377c52e4b05834a47647e955dd91cb8f1e

# Apply Alpine security fixes released since the base image was published,
# and remove curl, which nothing here needs: the health check uses wget.
USER root
RUN apk upgrade --no-cache && apk del --no-cache curl
USER nginx

COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 8080

# Shell form on purpose: "|| exit 1" turns any wget error into the exit code 1
# Docker expects for unhealthy (2 is reserved).
# hadolint ignore=DL3025
HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/healthz || exit 1
