#!/bin/sh
set -eu

DATA_DIR="${SEAWEED_DATA_DIR:-/data}"
ADMIN_PREFIX="${ADMIN_URL_PREFIX:-/console}"
BUCKET_LIST="${S3_BUCKET:-torigo}"

mkdir -p "$DATA_DIR" /etc/seaweedfs

# If PG_HOST is configured, store Filer metadata in PostgreSQL instead of ephemeral LevelDB.
if [ -n "${PG_HOST:-}" ]; then
  PG_PORT_VAL="${PG_PORT:-5432}"
  PG_USER_VAL="${PG_USER:-postgres}"
  PG_PASS_VAL="${PG_PASSWORD:-}"
  PG_DB_VAL="${PG_DATABASE:-postgres}"
  PG_SCHEMA_VAL="${PG_SCHEMA:-seaweedfs}"
  PG_SSL_VAL="${PG_SSLMODE:-require}"
  PG_PGBOUNCER_VAL="${PG_PGBOUNCER:-true}"
  PG_MAX_OPEN_VAL="${PG_MAX_OPEN:-3}"
  PG_MAX_IDLE_VAL="${PG_MAX_IDLE:-2}"

  cat > /etc/seaweedfs/filer.toml <<EOF
[filer.options]
recursive_delete = false

[leveldb2]
enabled = false

[postgres2]
enabled = true
createTable = """
  CREATE TABLE IF NOT EXISTS "%s" (
    dirhash   BIGINT,
    name      VARCHAR(65535),
    directory VARCHAR(65535),
    meta      bytea,
    PRIMARY KEY (dirhash, name)
  );
"""
hostname = "${PG_HOST}"
port = ${PG_PORT_VAL}
username = "${PG_USER_VAL}"
password = "${PG_PASS_VAL}"
database = "${PG_DB_VAL}"
schema = "${PG_SCHEMA_VAL}"
sslmode = "${PG_SSL_VAL}"
connection_max_idle = ${PG_MAX_IDLE_VAL}
connection_max_open = ${PG_MAX_OPEN_VAL}
connection_max_lifetime_seconds = 300
pgbouncer_compatible = ${PG_PGBOUNCER_VAL}
EOF
  echo "[render-entrypoint] Configured PostgreSQL filer metadata store (${PG_HOST}:${PG_PORT_VAL}/${PG_DB_VAL} schema=${PG_SCHEMA_VAL})"
else
  rm -f /etc/seaweedfs/filer.toml
  echo "[render-entrypoint] PG_HOST not set -> using local leveldb2 in ${DATA_DIR}"
fi

set -- weed mini \
  "-dir=${DATA_DIR}" \
  "-ip=127.0.0.1" \
  "-ip.bind=127.0.0.1" \
  "-mq.broker=false" \
  "-admin.urlPrefix=${ADMIN_PREFIX}" \
  "-admin.user=${ADMIN_USER:-admin}"

if [ -n "${ADMIN_PASSWORD:-}" ]; then
  set -- "$@" "-admin.password=${ADMIN_PASSWORD}"
fi

if [ -n "${BUCKET_LIST}" ]; then
  set -- "$@" "-bucket=${BUCKET_LIST}"
fi

# Start SeaweedFS in background
"$@" &
WEED_PID=$!

trap 'kill -TERM "$WEED_PID" 2>/dev/null || true' INT TERM

# Start Caddy in foreground on $PORT (Render healthCheckPath=/healthz)
exec caddy run --config /etc/caddy/Caddyfile --adapter caddyfile
