#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${TOMCAT_HOME:?Defina TOMCAT_HOME para uma instalação Tomcat 9 (Servlet 4 / javax.servlet)}"
: "${ZTF_FRAMEWORK_HOME:?Defina ZTF_FRAMEWORK_HOME para a pasta extraída do ZIP ZTF_J2EE}"
if [[ ! -x "$TOMCAT_HOME/bin/catalina.sh" || ! -f "$TOMCAT_HOME/lib/servlet-api.jar" ]]; then
  echo "TOMCAT_HOME não aponta para uma instalação Tomcat 9 válida" >&2
  exit 2
fi

"$BACKEND_DIR/scripts/build-war.sh"
python3 - "$BACKEND_DIR/build/apo2.war" <<'PY'
import sys
import zipfile

with zipfile.ZipFile(sys.argv[1]) as war:
    entries = set(war.namelist())
required = {
    "WEB-INF/classes/controllers/Controller.class",
    "WEB-INF/classes/apo2/controllers/HealthController.class",
    "WEB-INF/classes/apo2/controllers/AuthController.class",
    "WEB-INF/classes/apo2/controllers/ArquivosController.class",
    "WEB-INF/views/login.jsp",
    "WEB-INF/views/admin.jsp",
    "WEB-INF/views/usuario.jsp",
    "assets/vendor/jquery.min.js",
    "assets/vendor/bootstrap.min.css",
    "assets/vendor/bootstrap.bundle.min.js",
}
missing = sorted(required - entries)
assert not missing, f"Artefatos obrigatórios ausentes no WAR: {missing}"
demo = sorted(entry for entry in entries if entry.startswith("WEB-INF/classes/controllers/")
              and entry.endswith(".class") and entry != "WEB-INF/classes/controllers/Controller.class")
assert not demo, f"Controllers demonstrativos do ZTF incluídos no WAR: {demo}"
print("war_packaging=passed")
print("framework_demo_controllers=excluded")
PY

TMP_DIR="$(mktemp -d)"
CATALINA_BASE="$TMP_DIR/tomcat-base"
mkdir -p "$CATALINA_BASE" "$CATALINA_BASE/webapps" "$CATALINA_BASE/logs" "$CATALINA_BASE/temp" "$CATALINA_BASE/work"
cp -a "$TOMCAT_HOME/conf" "$CATALINA_BASE/conf"

PORT="$(python3 - <<'PY'
import socket
with socket.socket() as server:
    server.bind(("127.0.0.1", 0))
    print(server.getsockname()[1])
PY
)"
python3 - "$CATALINA_BASE/conf/server.xml" "$PORT" <<'PY'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
port = sys.argv[2]
text = path.read_text(encoding="utf-8")
text = re.sub(r'(<Server\s+port=")\d+("\s+shutdown=)', r'\g<1>0\g<2>', text, count=1)
text, changed = re.subn(r'(<Connector\s+port=")\d+("[^>]*protocol="HTTP/1\.1")', rf'\g<1>{port}\g<2>', text, count=1)
if changed != 1:
    raise SystemExit("Não foi possível definir porta HTTP temporária no server.xml")
path.write_text(text, encoding="utf-8")
PY
cp "$BACKEND_DIR/build/apo2.war" "$CATALINA_BASE/webapps/apo2.war"
export CATALINA_HOME="$TOMCAT_HOME" CATALINA_BASE
"$TOMCAT_HOME/bin/catalina.sh" run >"$TMP_DIR/tomcat.log" 2>&1 &
TOMCAT_PID=$!
cleanup() {
  kill "$TOMCAT_PID" 2>/dev/null || true
  wait "$TOMCAT_PID" 2>/dev/null || true
  if [[ "${KEEP_SMOKE_TMP:-0}" == "1" ]]; then
    echo "Logs temporários preservados em: $TMP_DIR"
  else
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT

BASE="http://127.0.0.1:$PORT/apo2"
HTTP_CODE=""
for _ in $(seq 1 60); do
  HTTP_CODE="$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/login" 2>/dev/null || true)"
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
  echo "Esperado HTTP 200 em $BASE/login; recebido '$HTTP_CODE'" >&2
  exit 1
fi

ROOT_CODE="$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/")"
if [[ "$ROOT_CODE" != "302" ]]; then
  echo "Esperado redirecionamento HTTP 302 na raiz; recebido '$ROOT_CODE'" >&2
  exit 1
fi
curl -sS "$BASE/login" -o "$TMP_DIR/login.html"
python3 - "$TMP_DIR/login.html" <<'PY'
from pathlib import Path
import sys
page = Path(sys.argv[1]).read_text(encoding="utf-8")
for expected in ("Entrar — APO2", "loginForm", "assets/vendor/jquery.min.js", "assets/vendor/bootstrap.min.css", "assets/js/login.js"):
    assert expected in page, f"Conteúdo JSP de login ausente: {expected}"
print("jsp_login=passed")
PY

for asset in assets/vendor/jquery.min.js assets/vendor/bootstrap.min.css assets/vendor/bootstrap.bundle.min.js assets/js/login.js; do
  CODE="$(curl -sS -o "$TMP_DIR/asset" -w '%{http_code}' "$BASE/$asset")"
  if [[ "$CODE" != "200" || ! -s "$TMP_DIR/asset" ]]; then
    echo "Asset $asset falhou: HTTP $CODE" >&2
    exit 1
  fi
done
printf 'jsp_assets=passed\n'

DIRECT_VIEW_CODE="$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/WEB-INF/views/admin.jsp" 2>/dev/null || true)"
if [[ "$DIRECT_VIEW_CODE" != "404" ]]; then
  echo "View admin.jsp deveria estar bloqueada pelo WEB-INF (HTTP 404), recebeu '$DIRECT_VIEW_CODE'" >&2
  exit 1
fi
ADMIN_PAGE_CODE="$(curl -sS -o "$TMP_DIR/admin-response" -w '%{http_code}' "$BASE/admin" 2>/dev/null || true)"
if [[ "$ADMIN_PAGE_CODE" != "401" ]]; then
  echo "Área admin anônima deveria responder HTTP 401, recebeu '$ADMIN_PAGE_CODE'" >&2
  exit 1
fi

HEALTH_CODE="$(curl -sS -o "$TMP_DIR/health.json" -w '%{http_code}' "$BASE/api/health")"
ANON_CODE="$(curl -sS -o "$TMP_DIR/anonymous.json" -w '%{http_code}' "$BASE/api/motoristas")"
ME_CODE="$(curl -sS -o "$TMP_DIR/me.json" -w '%{http_code}' "$BASE/api/auth/me")"
if [[ "$HEALTH_CODE" != "200" || "$ANON_CODE" != "401" || "$ME_CODE" != "401" ]]; then
  cat "$TMP_DIR/tomcat.log" >&2
  echo "Status inesperados: health=$HEALTH_CODE motoristas=$ANON_CODE me=$ME_CODE" >&2
  exit 1
fi
python3 - "$TMP_DIR/health.json" "$TMP_DIR/anonymous.json" "$TMP_DIR/me.json" <<'PY'
import json, pathlib, sys
health, anonymous, me = [json.loads(pathlib.Path(value).read_text(encoding="utf-8")) for value in sys.argv[1:]]
for name, payload in (("health", health), ("anonymous", anonymous), ("me", me)):
    assert set(("status", "message", "data")).issubset(payload), (name, payload)
assert health["status"] == "success" and health["data"]["service"] == "apo2-api", health
assert anonymous["status"] == "error" and anonymous["data"] is None, anonymous
assert me["status"] == "error" and me["data"] is None, me
print("api_json_envelope=passed")
PY

UNSAFE_CODE="$(curl -sS -o /dev/null -w '%{http_code}' "$BASE/api/consulta-direta" 2>/dev/null || true)"
if [[ "$UNSAFE_CODE" != "404" ]]; then
  echo "Rota demonstrativa do ZTF deveria estar ausente (HTTP 404), recebeu '$UNSAFE_CODE'" >&2
  exit 1
fi
printf 'HTTP smoke aprovado: JSP/Bootstrap/jQuery, WEB-INF, 401/404 e contrato JSON.\n'
