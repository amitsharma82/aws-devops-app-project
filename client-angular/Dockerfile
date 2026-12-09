# E-Mart Angular storefront (Angular 12)

# ---------- Stage 1: build the static files ----------
# Tag node:24-alpine (Node v24.24.0), pinned by digest. Same base as the
# Node API.
FROM node@sha256:7d55d6023106f9c90ddf946e98fcbc979b53c2f5141e7b5b9fd3d115330e832a AS build

WORKDIR /app

# Install dependencies first so this layer is cached until
# package.json or package-lock.json changes.
COPY package.json package-lock.json ./
RUN npm ci

COPY . .

# Angular 12's Webpack uses a hash algorithm that newer OpenSSL disables.
# The legacy-provider flag is set only for this build step. It never
# reaches the final image, which serves plain static files with Nginx.
# NG_CLI_ANALYTICS=false stops the CLI asking about analytics.
RUN NODE_OPTIONS=--openssl-legacy-provider NG_CLI_ANALYTICS=false \
    npx ng build --configuration production

# ---------- Stage 2: serve with Nginx as a non-root user ----------
# Tag nginxinc/nginx-unprivileged:mainline-alpine (nginx 1.31.7), pinned by
# digest. Mainline is the branch nginx recommends and it gets fixes first;
# stable 1.30.6 still had 5 critical CVEs in the nginx package. Runs as the
# nginx user and listens on 8080, because a non-root process cannot bind
# port 80.
FROM nginxinc/nginx-unprivileged@sha256:b5047b9b76845eac124358373c6852377c52e4b05834a47647e955dd91cb8f1e

# Apply Alpine security fixes released since the base image was published,
# and remove curl, which nothing here needs: the health check uses wget.
# This needs root, then the image switches back to the unprivileged user.
USER root
RUN apk upgrade --no-cache && apk del --no-cache curl
USER nginx

COPY nginx.conf /etc/nginx/conf.d/default.conf

# Only the built files are copied over: no Node, node_modules or source.
COPY --from=build /app/dist/client /usr/share/nginx/html

EXPOSE 8080

HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/healthz || exit 1
