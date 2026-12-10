# E-Mart Node.js API
# Node 24 LTS on Alpine, pinned by digest (tag node:24-alpine, Node v24.24.0).
FROM node:24-alpine@sha256:0b019592717d952c939500c73f855a8441f7b6d0b9ad4b4cdcaf086c7de477c4

ENV NODE_ENV=production \
    PORT=5000

WORKDIR /app

# Install production dependencies first so this layer is cached
# until package.json or package-lock.json changes.
# Then remove the package managers: the app runs with plain node, and npm's
# bundled tar package carries known high-severity CVEs. To bootstrap an admin
# in the container, run: node scripts/create-admin.js
COPY package.json package-lock.json ./
RUN npm ci --omit=dev \
 && npm cache clean --force \
 && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
           /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
           /opt/yarn-* /usr/local/bin/yarn /usr/local/bin/yarnpkg

# App code stays owned by root, so the running process cannot modify it.
COPY . .

# The API writes uploaded product images here, so only this folder is
# owned by the node user. Compose mounts a volume here so uploads survive
# container replacement.
RUN mkdir -p images && chown -R node:node images

USER node

EXPOSE 5000

# Uses Node's built-in fetch, so the image needs no curl or wget.
HEALTHCHECK --interval=15s --timeout=3s --start-period=20s --retries=3 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:'+(process.env.PORT||5000)+'/health/ready').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"]

# Run node directly rather than through npm start, so SIGTERM reaches
# the app's graceful shutdown handler in server.js.
CMD ["node", "server.js"]
