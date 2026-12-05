#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MIGRATION="$BACKEND_DIR/db/migrations/V1__motoristas_e_solicitacoes.sql"

: "${PGHOST:?Defina PGHOST para um PostgreSQL isolado}"
: "${PGDATABASE:?Defina PGDATABASE para o banco APO2}"
: "${PGUSER:?Defina PGUSER para o banco APO2}"
PGPORT="${PGPORT:-5432}"
export PGPORT

if ! command -v psql >/dev/null 2>&1; then
  echo "psql não encontrado" >&2
  exit 2
fi
if [[ ! -f "$MIGRATION" ]]; then
  echo "Migration V1 não encontrada: $MIGRATION" >&2
  exit 2
fi

TABLE_EXISTS="$(psql -X -A -tq -v ON_ERROR_STOP=1 \
  -c "SELECT to_regclass('public.apo2_schema_migrations') IS NOT NULL" 2>/dev/null || true)"
if [[ "$TABLE_EXISTS" == "t" ]]; then
  APPLIED="$(psql -X -A -tq -v ON_ERROR_STOP=1 \
    -c "SELECT EXISTS (SELECT 1 FROM public.apo2_schema_migrations WHERE version = 'V1')")"
  if [[ "$APPLIED" == "t" ]]; then
    echo "migration_v1=already_applied"
    exit 0
  fi
fi

psql -X -v ON_ERROR_STOP=1 -f "$MIGRATION"
echo "migration_v1=applied"
