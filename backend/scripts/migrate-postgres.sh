#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MIGRATIONS_DIR="$BACKEND_DIR/db/migrations"

: "${PGHOST:?Defina PGHOST para um PostgreSQL isolado}"
: "${PGDATABASE:?Defina PGDATABASE para o banco APO2}"
: "${PGUSER:?Defina PGUSER para o banco APO2}"
PGPORT="${PGPORT:-5432}"
export PGPORT

if ! command -v psql >/dev/null 2>&1; then
  echo "psql não encontrado" >&2
  exit 2
fi
if [[ ! -d "$MIGRATIONS_DIR" ]]; then
  echo "Diretório de migrations não encontrado: $MIGRATIONS_DIR" >&2
  exit 2
fi

shopt -s nullglob
MIGRATIONS=("$MIGRATIONS_DIR"/V*__*.sql)
if [[ ${#MIGRATIONS[@]} -eq 0 ]]; then
  echo "Nenhuma migration encontrada em $MIGRATIONS_DIR" >&2
  exit 2
fi

for migration in "${MIGRATIONS[@]}"; do
  filename="$(basename "$migration")"
  version="${filename%%__*}"
  table_exists="$(psql -X -A -tq -v ON_ERROR_STOP=1 \
    -c "SELECT to_regclass('public.apo2_schema_migrations') IS NOT NULL" 2>/dev/null || true)"
  if [[ "$table_exists" == "t" ]]; then
    applied="$(psql -X -A -tq -v ON_ERROR_STOP=1 \
      -c "SELECT EXISTS (SELECT 1 FROM public.apo2_schema_migrations WHERE version = '$version')")"
    if [[ "$applied" == "t" ]]; then
      echo "migration_${version,,}=already_applied"
      continue
    fi
  fi
  psql -X -v ON_ERROR_STOP=1 -f "$migration"
  echo "migration_${version,,}=applied"
done
