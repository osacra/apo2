#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${TOMCAT_HOME:?Defina TOMCAT_HOME para uma instalação Tomcat 9 (Servlet 4 / javax.servlet)}"
if [[ ! -x "$TOMCAT_HOME/bin/catalina.sh" || ! -f "$TOMCAT_HOME/lib/servlet-api.jar" ]]; then
  echo "TOMCAT_HOME não aponta para uma instalação Tomcat 9 válida" >&2
  exit 2
fi

export ZTF_FRAMEWORK_HOME
: "${ZTF_FRAMEWORK_HOME:?Defina ZTF_FRAMEWORK_HOME para a pasta extraída do ZIP ZTF_J2EE}"
"$BACKEND_DIR/scripts/build-war.sh"

TMP_DIR="$(mktemp -d)"
CATALINA_BASE="$TMP_DIR/tomcat-base"
mkdir -p "$CATALINA_BASE" "$CATALINA_BASE/webapps" "$CATALINA_BASE/logs" "$CATALINA_BASE/temp" "$CATALINA_BASE/work"
cp -a "$TOMCAT_HOME/conf" "$CATALINA_BASE/conf"

PORT="$(python3 - <<'PY'
import socket
with socket.socket() as s:
    s.bind(("127.0.0.1", 0))
    print(s.getsockname()[1])
PY
)"
python3 - "$CATALINA_BASE/conf/server.xml" "$PORT" <<'PY'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
port = sys.argv[2]
text = path.read_text(encoding="utf-8")
text = re.sub(r'(<Server\s+port=")\d+("\s+shutdown=)', r'\g<1>0\g<2>', text, count=1)
text = re.sub(r'(<Connector\s+port=")8080("[^>]*protocol="HTTP/1\.1")', rf'\g<1>{port}\g<2>', text, count=1)
path.write_text(text, encoding="utf-8")
PY

cp "$BACKEND_DIR/build/apo2.war" "$CATALINA_BASE/webapps/apo2.war"
export CATALINA_HOME="$TOMCAT_HOME"
export CATALINA_BASE
"$TOMCAT_HOME/bin/catalina.sh" run >"$TMP_DIR/tomcat.log" 2>&1 &
TOMCAT_PID=$!
cleanup() {
  kill "$TOMCAT_PID" 2>/dev/null || true
  wait "$TOMCAT_PID" 2>/dev/null || true
  if [[ "${KEEP_SMOKE_TMP:-0}" != "1" ]]; then
    rm -rf "$TMP_DIR"
  else
    echo "Logs temporários preservados em: $TMP_DIR"
  fi
}
trap cleanup EXIT

URL="http://127.0.0.1:$PORT/apo2/api/health"
HTTP_CODE=""
for _ in $(seq 1 60); do
  HTTP_CODE="$(curl -sS -o "$TMP_DIR/response.json" -w '%{http_code}' "$URL" 2>/dev/null || true)"
  if [[ "$HTTP_CODE" == "200" ]]; then
    break
  fi
  if ! kill -0 "$TOMCAT_PID" 2>/dev/null; then
    cat "$TMP_DIR/tomcat.log" >&2
    echo "Tomcat terminou antes da resposta HTTP" >&2
    exit 1
  fi
  sleep 1
done
if [[ "$HTTP_CODE" != "200" ]]; then
  cat "$TMP_DIR/tomcat.log" >&2
  echo "Esperado HTTP 200 em $URL; recebido '$HTTP_CODE'" >&2
  exit 1
fi

UNSAFE_ROUTE_URL="http://127.0.0.1:$PORT/apo2/api/consulta-direta"
UNSAFE_ROUTE_CODE="$(curl -sS -o /dev/null -w '%{http_code}' "$UNSAFE_ROUTE_URL" 2>/dev/null || true)"
if [[ "$UNSAFE_ROUTE_CODE" != "404" ]]; then
  cat "$TMP_DIR/tomcat.log" >&2
  echo "A rota demonstrativa sem sessão deveria estar ausente (HTTP 404), recebeu '$UNSAFE_ROUTE_CODE'" >&2
  exit 1
fi

python3 - "$TMP_DIR/response.json" <<'PY'
import json, pathlib, sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload.get("status") is True, payload
assert payload.get("code") == 200, payload
assert payload.get("data", {}).get("service") == "apo2-api", payload
assert payload.get("data", {}).get("status") == "UP", payload
print(json.dumps(payload, ensure_ascii=False, sort_keys=True))
PY
printf 'HTTP smoke test aprovado: GET %s -> 200; consulta direta do exemplo -> 404\n' "$URL"
