# Image de l'API, qui sert aussi l'application web Blasa.
# Contexte de construction : la racine du dépôt.
#   1. flutter build web   (dans apps/blasa_app)
#   2. docker compose -f infra/docker-compose.prod.yml --env-file infra/.env up -d --build
FROM node:22-alpine AS build
WORKDIR /app/apps/api
COPY apps/api/package.json apps/api/package-lock.json ./
RUN npm ci
COPY apps/api/tsconfig.json ./
COPY apps/api/src ./src
RUN npx tsc -p tsconfig.json && npm prune --omit=dev

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app/apps/api
COPY --from=build /app/apps/api/node_modules ./node_modules
COPY --from=build /app/apps/api/dist ./dist
COPY apps/api/package.json ./
COPY apps/api/scripts ./scripts
COPY db /app/db
COPY apps/blasa_app/build/web /app/apps/blasa_app/build/web
USER node
EXPOSE 3100
HEALTHCHECK --interval=15s --timeout=3s --retries=5 CMD wget -qO- http://127.0.0.1:3100/health || exit 1
# Les migrations passent d'abord ; l'API ne démarre pas si l'une échoue.
CMD ["sh", "-c", "node scripts/migrate.mjs && node dist/main.js"]
