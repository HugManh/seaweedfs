# Multi-stage build from THIS fork's Go source + Caddy single-port proxy for Render
# Routes on $PORT:
#   /healthz      -> 200 OK (Render health check)
#   /console/*    -> SeaweedFS Admin UI (127.0.0.1:12535, urlPrefix=/console)
#   /*            -> SeaweedFS S3 API Gateway (127.0.0.1:8333)

FROM golang:1.24-alpine AS builder

WORKDIR /src
ENV GOTOOLCHAIN=auto
ENV CGO_ENABLED=0

COPY go.mod go.sum ./
RUN go mod download

COPY . .
WORKDIR /src/weed
RUN go build -ldflags="-s -w" -o /out/weed .

FROM caddy:2-alpine AS caddy-bin

FROM alpine:3.21

RUN apk add --no-cache ca-certificates tzdata \
 && mkdir -p /data /etc/caddy /etc/seaweedfs

COPY --from=builder /out/weed /usr/local/bin/weed
COPY --from=caddy-bin /usr/bin/caddy /usr/local/bin/caddy
COPY deploy/render/Caddyfile /etc/caddy/Caddyfile
COPY deploy/render/entrypoint.sh /usr/local/bin/render-entrypoint.sh

RUN chmod +x /usr/local/bin/render-entrypoint.sh

ENV PORT=10000
ENV S3_BUCKET=torigo
ENV ADMIN_USER=admin
ENV ADMIN_URL_PREFIX=/console

EXPOSE 10000

ENTRYPOINT ["/usr/local/bin/render-entrypoint.sh"]

