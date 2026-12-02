# The same image serves the web app and the scheduled worker.
FROM node:22-bookworm-slim AS base
WORKDIR /app
RUN apt-get update && apt-get install -y --no-install-recommends openssl && rm -rf /var/lib/apt/lists/*

FROM base AS dependencies
COPY package.json package-lock.json ./
RUN npm ci

FROM base AS builder
COPY --from=dependencies /app/node_modules ./node_modules
COPY . .
RUN DATABASE_URL="postgresql://build:build@127.0.0.1:5432/build?schema=public" \
    ROOT_DOMAIN="example.invalid" \
    AUTH_SECRET="build-only-secret-build-only-secret" \
    TICKET_HMAC_SECRET="build-only-ticket-secret-build-only-secret" \
    sh -c 'npx prisma generate && npm run worker:build && npm run build && npm prune --omit=dev'

# One-off image for schema migration and seed; it is not deployed as an app replica.
FROM base AS tools
WORKDIR /app
RUN npm install --no-save --omit=dev @prisma/client@6.19.3 prisma@6.19.3 zod@4.6.7 \
    && npm cache clean --force
COPY --from=builder /app/prisma/schema.prisma ./prisma/schema.prisma
COPY --from=builder /app/prisma/migrations ./prisma/migrations
COPY --from=builder /app/worker-dist/prisma/seed.js ./worker-dist/prisma/seed.js
COPY --from=builder /app/worker-dist/src/lib/db.js ./worker-dist/src/lib/db.js
ENV DATABASE_URL="postgresql://build:build@127.0.0.1:5432/build?schema=public"
RUN npx prisma generate
CMD ["./node_modules/.bin/prisma", "--help"]

FROM base AS runner
ENV NODE_ENV=production HOSTNAME=0.0.0.0 PORT=3000
COPY --from=builder /app/.next/standalone ./
COPY --from=builder /app/.next/static ./.next/static
COPY --from=builder /app/public ./public
COPY --from=builder /app/worker-dist ./worker-dist
COPY --from=dependencies /app/node_modules/node-cron ./node_modules/node-cron
COPY --from=dependencies /app/node_modules/zod ./node_modules/zod
USER node
EXPOSE 3000
CMD ["node", "server.js"]
