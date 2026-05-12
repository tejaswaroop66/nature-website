# ─────────────────────────────────────────────────────────────
# Stage 1: Build (optional — no framework build needed here,
#           but kept for future React/Vite migration)
# ─────────────────────────────────────────────────────────────
FROM node:20-alpine AS builder
WORKDIR /app
# Copy source files
COPY index.html .
# (Add package.json / npm install / npm run build here for frameworks)
# For pure HTML we just copy:
RUN mkdir -p dist && cp index.html dist/

# ─────────────────────────────────────────────────────────────
# Stage 2: Production — lightweight nginx image
# ─────────────────────────────────────────────────────────────
FROM nginx:1.27-alpine

# Remove default nginx content
RUN rm -rf /usr/share/nginx/html/*

# Copy built assets
COPY --from=builder /app/dist /usr/share/nginx/html

# Copy custom nginx config
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Create non-root user
RUN addgroup -g 1001 -S appgroup && \
    adduser  -u 1001 -S appuser -G appgroup && \
    chown -R appuser:appgroup /usr/share/nginx/html && \
    chown -R appuser:appgroup /var/cache/nginx && \
    chown -R appuser:appgroup /var/log/nginx && \
    chown -R appuser:appgroup /etc/nginx/conf.d && \
    touch /var/run/nginx.pid && \
    chown -R appuser:appgroup /var/run/nginx.pid

USER appuser

EXPOSE 80

# Healthcheck for Docker runtime (K8s uses probes instead)
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD wget -qO- http://localhost/healthz || exit 1

CMD ["nginx", "-g", "daemon off;"]
