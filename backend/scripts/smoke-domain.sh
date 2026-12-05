#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${TOMCAT_HOME:?Defina TOMCAT_HOME para uma instalação Tomcat 9}"
: "${ZTF_FRAMEWORK_HOME:?Defina ZTF_FRAMEWORK_HOME para o ProjetoExemplo extraído}"
: "${PGHOST:?Defina PGHOST para um PostgreSQL isolado}"
: "${PGDATABASE:?Defina PGDATABASE para uma base de teste}"
: "${PGUSER:?Defina PGUSER para a base de teste}"

if [[ "${APO2_ALLOW_DB_TESTS:-}" != "yes" || "$PGDATABASE" != *_test ]]; then
  echo "Proteção: defina APO2_ALLOW_DB_TESTS=yes e use PGDATABASE terminando em _test" >&2
  exit 2
fi
if [[ ! -x "$TOMCAT_HOME/bin/catalina.sh" || ! -f "$TOMCAT_HOME/lib/servlet-api.jar" ]]; then
  echo "TOMCAT_HOME não aponta para Tomcat 9" >&2
  exit 2
fi

export ZTF_FRAMEWORK_HOME TOMCAT_HOME
"$BACKEND_DIR/scripts/migrate-postgres.sh"
"$BACKEND_DIR/scripts/build-war.sh"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/apo2-domain-smoke.XXXXXX")"
CATALINA_BASE="$TMP_DIR/tomcat-base"
TEST_DRIVER_ID=""
TEST_REQUEST_ID=""
mkdir -p "$CATALINA_BASE" "$CATALINA_BASE/webapps" "$CATALINA_BASE/logs" "$CATALINA_BASE/temp" "$CATALINA_BASE/work"
cp -a "$TOMCAT_HOME/conf" "$CATALINA_BASE/conf"

TEST_CLASSES="$TMP_DIR/test-classes"
mkdir -p "$TEST_CLASSES"
TEST_CLASSPATH="$BACKEND_DIR/build/webapp/WEB-INF/classes:$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib/*:$TOMCAT_HOME/lib/servlet-api.jar"
find "$BACKEND_DIR/src/test/java" -type f -name '*.java' -print0 \
  | xargs -0 javac --release 21 -encoding UTF-8 -cp "$TEST_CLASSPATH" -d "$TEST_CLASSES"
java -ea -cp "$TEST_CLASSES:$TEST_CLASSPATH" apo2.service.Apo2ValidationTest
java -ea -cp "$TEST_CLASSES:$TEST_CLASSPATH" apo2.service.Apo2PostgresRepositoryTest

PORT="$(python3 - <<'PY'
import socket
with socket.socket() as sock:
    sock.bind(("127.0.0.1", 0))
    print(sock.getsockname()[1])
PY
)"
python3 - "$CATALINA_BASE/conf/server.xml" "$PORT" <<'PY'
import pathlib
import re
import sys

path = pathlib.Path(sys.argv[1])
port = sys.argv[2]
text = path.read_text(encoding="utf-8")
text, server_count = re.subn(r'(<Server\s+port=")\d+("\s+shutdown=)', r'\g<1>0\g<2>', text, count=1)
text, connector_count = re.subn(r'(<Connector\s+port=")8080("[^>]*protocol="HTTP/1\.1")', rf'\g<1>{port}\g<2>', text, count=1)
if server_count != 1 or connector_count != 1:
    raise SystemExit("server.xml não contém os conectores esperados do Tomcat 9")
path.write_text(text, encoding="utf-8")
PY

cp "$BACKEND_DIR/build/apo2.war" "$CATALINA_BASE/webapps/apo2.war"
export CATALINA_HOME="$TOMCAT_HOME" CATALINA_BASE
"$TOMCAT_HOME/bin/catalina.sh" run >"$TMP_DIR/tomcat.log" 2>&1 &
TOMCAT_PID=$!
cleanup() {
  kill "$TOMCAT_PID" 2>/dev/null || true
  wait "$TOMCAT_PID" 2>/dev/null || true
  if [[ "$TEST_REQUEST_ID" =~ ^[0-9]+$ ]]; then
    psql -X -v ON_ERROR_STOP=1 -c "DELETE FROM solicitacoes_liberacao WHERE id = $TEST_REQUEST_ID" >/dev/null 2>&1 || true
  fi
  if [[ "$TEST_DRIVER_ID" =~ ^[0-9]+$ ]]; then
    psql -X -v ON_ERROR_STOP=1 -c "DELETE FROM motoristas WHERE id = $TEST_DRIVER_ID" >/dev/null 2>&1 || true
  fi
  if [[ "${KEEP_SMOKE_TMP:-0}" != "1" ]]; then
    rm -rf "$TMP_DIR"
  else
    echo "Logs temporários preservados em: $TMP_DIR"
  fi
}
trap cleanup EXIT

BASE_URL="http://127.0.0.1:$PORT/apo2"
for _ in $(seq 1 60); do
  HTTP_CODE="$(curl -sS -o "$TMP_DIR/health.json" -w '%{http_code}' "$BASE_URL/api/health" 2>/dev/null || true)"
  if [[ "$HTTP_CODE" == "200" ]]; then break; fi
  if ! kill -0 "$TOMCAT_PID" 2>/dev/null; then
    cat "$TMP_DIR/tomcat.log" >&2
    echo "Tomcat terminou antes de responder" >&2
    exit 1
  fi
  sleep 1
done
if [[ "$HTTP_CODE" != "200" ]]; then
  cat "$TMP_DIR/tomcat.log" >&2
  echo "Esperado HTTP 200 em $BASE_URL/api/health; recebido '$HTTP_CODE'" >&2
  exit 1
fi

FRONTEND_URL="$BASE_URL/"
FRONTEND_CODE="$(curl -sS -o "$TMP_DIR/index.html" -w '%{http_code}' "$FRONTEND_URL")"
if [[ "$FRONTEND_CODE" != "200" ]]; then
  cat "$TMP_DIR/tomcat.log" >&2
  echo "Esperado HTTP 200 na raiz React; recebido '$FRONTEND_CODE'" >&2
  exit 1
fi
python3 - "$TMP_DIR/index.html" "$FRONTEND_URL" <<'PY'
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urljoin
from urllib.request import urlopen
import sys

class Assets(HTMLParser):
    def __init__(self):
        super().__init__()
        self.root = False
        self.paths = []
    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == "div" and attrs.get("id") == "root": self.root = True
        if tag == "script" and attrs.get("type") == "module" and attrs.get("src"): self.paths.append(attrs["src"])
        if tag == "link" and "stylesheet" in attrs.get("rel", "").split() and attrs.get("href"): self.paths.append(attrs["href"])

parser = Assets()
parser.feed(Path(sys.argv[1]).read_text(encoding="utf-8"))
assert parser.root, "div#root ausente"
assert parser.paths, "assets não referenciados"
for asset in parser.paths:
    with urlopen(urljoin(sys.argv[2], asset), timeout=5) as response:
        assert response.status == 200 and response.read(), (asset, response.status)
print(f"frontend_assets=passed ({len(parser.paths)} arquivos)")
PY

# Dados sintéticos e descartáveis; CPF gerado aleatoriamente só para o smoke local.
TEST_SUFFIX="$(python3 - <<'PY'
import secrets
print(f"{secrets.randbelow(10**11):011d}")
PY
)"
TEST_NAME="Smoke Motorista $TEST_SUFFIX"
python3 - "$TEST_NAME" "$TEST_SUFFIX" "$TMP_DIR/motorista.json" <<'PY'
import json
import pathlib
import sys
pathlib.Path(sys.argv[3]).write_text(json.dumps({"nome": sys.argv[1], "cpf": sys.argv[2]}), encoding="utf-8")
PY

post_json() {
  local url="$1" payload="$2" body="$3"
  curl -sS -o "$body" -w '%{http_code}' -H 'Content-Type: application/json' \
    -X POST --data-binary "@$payload" "$url"
}
DRIVER_URL="$BASE_URL/api/motoristas"
DRIVER_CODE="$(post_json "$DRIVER_URL" "$TMP_DIR/motorista.json" "$TMP_DIR/motorista-response.json")"
if [[ "$DRIVER_CODE" != "201" ]]; then
  cat "$TMP_DIR/motorista-response.json" >&2
  echo "POST /api/motoristas esperado 201, recebeu $DRIVER_CODE" >&2
  exit 1
fi
TEST_DRIVER_ID="$(python3 - "$TMP_DIR/motorista-response.json" "$TEST_NAME" "$TEST_SUFFIX" <<'PY'
import json
import pathlib
import sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload.get("status") is True, payload
row = payload["data"]
assert row["nome"] == sys.argv[2] and row["cpf"] == sys.argv[3], row
print(int(row["id"]))
PY
)"

DUPLICATE_CODE="$(post_json "$DRIVER_URL" "$TMP_DIR/motorista.json" "$TMP_DIR/duplicate.json")"
[[ "$DUPLICATE_CODE" == "409" ]] || { cat "$TMP_DIR/duplicate.json" >&2; echo "CPF duplicado esperado 409, recebeu $DUPLICATE_CODE" >&2; exit 1; }
python3 - "$TMP_DIR/invalid-cpf.json" <<'PY'
import json
import pathlib
import sys
pathlib.Path(sys.argv[1]).write_text(json.dumps({"nome": "Entrada inválida", "cpf": "abc12345678901"}), encoding="utf-8")
PY
INVALID_CPF_CODE="$(post_json "$DRIVER_URL" "$TMP_DIR/invalid-cpf.json" "$TMP_DIR/invalid-cpf-response.json")"
[[ "$INVALID_CPF_CODE" == "400" ]] || { cat "$TMP_DIR/invalid-cpf-response.json" >&2; echo "CPF inválido esperado 400, recebeu $INVALID_CPF_CODE" >&2; exit 1; }

LIST_CODE="$(curl -sS -o "$TMP_DIR/motoristas.json" -w '%{http_code}' "$DRIVER_URL")"
[[ "$LIST_CODE" == "200" ]] || { cat "$TMP_DIR/motoristas.json" >&2; echo "GET /api/motoristas esperado 200, recebeu $LIST_CODE" >&2; exit 1; }
python3 - "$TMP_DIR/motoristas.json" "$TEST_DRIVER_ID" <<'PY'
import json
import pathlib
import sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload.get("status") is True and isinstance(payload.get("data"), list), payload
assert any(str(row.get("id")) == sys.argv[2] for row in payload["data"]), payload
print("motorista_list=passed")
PY

python3 - "$TEST_DRIVER_ID" "$TMP_DIR/solicitacao.json" <<'PY'
import json
import pathlib
import sys
pathlib.Path(sys.argv[2]).write_text(json.dumps({"motoristaId": int(sys.argv[1]), "finalidade": "Teste integrado local"}), encoding="utf-8")
PY
REQUEST_CREATE_CODE="$(post_json "$BASE_URL/api/solicitacoes-liberacao" "$TMP_DIR/solicitacao.json" "$TMP_DIR/solicitacao-response.json")"
if [[ "$REQUEST_CREATE_CODE" != "201" ]]; then
  cat "$TMP_DIR/solicitacao-response.json" >&2
  echo "POST /api/solicitacoes-liberacao esperado 201, recebeu $REQUEST_CREATE_CODE" >&2
  exit 1
fi
TEST_REQUEST_ID="$(python3 - "$TMP_DIR/solicitacao-response.json" "$TEST_DRIVER_ID" "$TEST_NAME" <<'PY'
import json
import pathlib
import sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload.get("status") is True, payload
row = payload["data"]
assert str(row["motoristaId"]) == sys.argv[2], row
assert row["motoristaNome"] == sys.argv[3], row
assert row["status"] == "SOLICITADA" and row["criadaEm"], row
print(int(row["id"]))
PY
)"

REQUEST_READ_CODE="$(curl -sS -o "$TMP_DIR/solicitacao-read.json" -w '%{http_code}' "$BASE_URL/api/solicitacoes-liberacao/$TEST_REQUEST_ID")"
[[ "$REQUEST_READ_CODE" == "200" ]] || { cat "$TMP_DIR/solicitacao-read.json" >&2; echo "GET solicitação esperado 200, recebeu $REQUEST_READ_CODE" >&2; exit 1; }
python3 - "$TMP_DIR/solicitacao-read.json" "$TEST_REQUEST_ID" <<'PY'
import json
import pathlib
import sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
row = payload.get("data", {})
assert payload.get("status") is True and str(row.get("id")) == sys.argv[2], payload
assert row.get("status") == "SOLICITADA" and row.get("finalidade") == "Teste integrado local", row
print("solicitacao_persistida=passed")
PY

INVALID_ID_CODE="$(curl -sS -o "$TMP_DIR/invalid-id.json" -w '%{http_code}' "$BASE_URL/api/solicitacoes-liberacao/nao-e-id")"
[[ "$INVALID_ID_CODE" == "400" ]] || { cat "$TMP_DIR/invalid-id.json" >&2; echo "ID malformado esperado 400, recebeu $INVALID_ID_CODE" >&2; exit 1; }
python3 - "$TMP_DIR/invalid-id.json" <<'PY'
import json
import pathlib
import sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert "id" in payload.get("message", "").lower(), payload
PY
MISSING_CODE="$(curl -sS -o "$TMP_DIR/not-found.json" -w '%{http_code}' "$BASE_URL/api/solicitacoes-liberacao/9223372036854775807")"
[[ "$MISSING_CODE" == "404" ]] || { cat "$TMP_DIR/not-found.json" >&2; echo "ID inexistente esperado 404, recebeu $MISSING_CODE" >&2; exit 1; }
printf 'driver_http=%s motoristas_list_http=%s duplicate_http=%s invalid_cpf_http=%s request_create_http=%s request_read_http=%s invalid_id_http=%s missing_http=%s\n' \
  "$DRIVER_CODE" "$LIST_CODE" "$DUPLICATE_CODE" "$INVALID_CPF_CODE" "$REQUEST_CREATE_CODE" "$REQUEST_READ_CODE" "$INVALID_ID_CODE" "$MISSING_CODE"

if command -v chromium >/dev/null 2>&1; then
  chromium --headless --no-sandbox --disable-dev-shm-usage --disable-gpu \
    --no-first-run --no-default-browser-check --virtual-time-budget=5000 \
    --dump-dom "$FRONTEND_URL" >"$TMP_DIR/browser-dom.html" 2>"$TMP_DIR/chromium.log"
  python3 - "$TMP_DIR/browser-dom.html" "$TEST_NAME" <<'PY'
import pathlib
import sys
html = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
assert "Motoristas e solicitações" in html, "React não renderizou a tela operacional"
assert sys.argv[2] in html, "React/Axios não apresentou o motorista retornado pela API real"
print("browser_react_axios_api=passed")
PY
else
  echo "browser_react_axios_api=skipped (chromium não instalado)"
fi

printf 'HTTP smoke de domínio aprovado: motoristas e solicitações persistidos em PostgreSQL; estado SOLICITADA; Tomcat=%s\n' "$PORT"
