# PATCH (kerem fork): multi-stage build — frontend (Vite) + backend (Go) + distroless runtime.
# Original Dockerfile expected a pre-built binary from goreleaser; this self-contained
# Dockerfile lets Railway / `docker build` produce the image from source.

# Stage 1 — frontend (React + Vite → web/dashboard/dist)
# Vite resolves "@repo-assets" → ../../assets relative to web/dashboard,
# so we mirror the repo layout in the container.
FROM node:20-alpine AS frontend
WORKDIR /app
COPY web/dashboard/package.json web/dashboard/package-lock.json* ./web/dashboard/
WORKDIR /app/web/dashboard
RUN npm install --no-audit --no-fund
WORKDIR /app
COPY web/dashboard/ ./web/dashboard/
COPY assets/ ./assets/
WORKDIR /app/web/dashboard
RUN npm run build

# Stage 2 — backend (Go → mcpjungle binary; embeds frontend dist)
FROM golang:1.24-alpine AS backend
RUN apk add --no-cache git ca-certificates
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
# Drop the frontend build from stage 1 into the embed path
COPY --from=frontend /app/web/dashboard/dist ./internal/dashboardui/dist
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
    go build -ldflags="-s -w" -o /out/mcpjungle .

# Stage 3 — runtime (distroless, original upstream base)
FROM gcr.io/distroless/base
LABEL org.opencontainers.image.source="https://github.com/keremcankaya/MCPJungle"
LABEL org.opencontainers.image.description="MCPJungle (kerem fork) — dashboard enabled in enterprise mode"
LABEL org.opencontainers.image.title="MCPJungle"
LABEL org.opencontainers.image.vendor="kerem fork of mcpjungle/MCPJungle"

COPY --from=backend /out/mcpjungle /mcpjungle

EXPOSE 8080
ENTRYPOINT ["/mcpjungle"]
CMD ["start"]
