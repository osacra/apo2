#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${TOMCAT_HOME:?Defina TOMCAT_HOME para uma instalação Tomcat 9}"
: "${ZTF_FRAMEWORK_HOME:?Defina ZTF_FRAMEWORK_HOME para um ProjetoExemplo extraído}"
: "${PGHOST:?Defina PGHOST para um PostgreSQL isolado}"
: "${PGDATABASE:?Defina PGDATABASE para uma base de teste}"
: "${PGUSER:?Defina PGUSER para uma base de teste}"

if [[ "${APO2_ALLOW_DB_TESTS:-}" != "yes" || "$PGDATABASE" != *_test ]]; then
  echo "Proteção: defina APO2_ALLOW_DB_TESTS=yes e use PGDATABASE terminando em _test" >&2
  exit 2
fi
if [[ ! -x "$TOMCAT_HOME/bin/catalina.sh" || ! -f "$TOMCAT_HOME/lib/servlet-api.jar" ]]; then
  echo "TOMCAT_HOME não aponta para Tomcat 9" >&2
  exit 2
fi
if ! command -v psql >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1; then
  echo "psql e curl são necessários para este smoke" >&2
  exit 2
fi

export ZTF_FRAMEWORK_HOME TOMCAT_HOME
export PGPORT="${PGPORT:-5432}"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/apo2-domain-smoke.XXXXXX")"
CATALINA_BASE="$TMP_DIR/tomcat-base"
APO2_UPLOAD_DIR="$TMP_DIR/private-uploads"
export APO2_UPLOAD_DIR
TOMCAT_PID=""
TEST_USER_EMAIL=""
TEST_CRUD_CPF=""
TEST_DOMAIN_CPF=""
TEST_UI_CPF=""

cleanup() {
  local cpf
  if [[ -n "$TOMCAT_PID" ]]; then
    kill "$TOMCAT_PID" 2>/dev/null || true
    wait "$TOMCAT_PID" 2>/dev/null || true
  fi
  # Os CPFs são gerados por este smoke. Remova dependências mesmo se o script
  # foi interrompido antes de conseguir ler os IDs retornados pela API.
  for cpf in "$TEST_CRUD_CPF" "$TEST_DOMAIN_CPF" "$TEST_UI_CPF"; do
    if [[ "$cpf" =~ ^[0-9]{11}$ ]]; then
      psql -X -v ON_ERROR_STOP=1 -c \
        "DELETE FROM solicitacoes_liberacao WHERE motorista_id IN (SELECT id FROM motoristas WHERE cpf = '$cpf'); DELETE FROM arquivos_motorista WHERE motorista_id IN (SELECT id FROM motoristas WHERE cpf = '$cpf'); DELETE FROM motoristas WHERE cpf = '$cpf';" \
        >/dev/null 2>&1 || true
    fi
  done
  if [[ -n "$TEST_USER_EMAIL" ]]; then
    psql -X -v ON_ERROR_STOP=1 \
      -c "DELETE FROM solicitacoes_liberacao WHERE usuario_id IN (SELECT id FROM usuarios WHERE email = '$TEST_USER_EMAIL'); DELETE FROM usuarios WHERE email = '$TEST_USER_EMAIL';" \
      >/dev/null 2>&1 || true
  fi
  if [[ "${KEEP_SMOKE_TMP:-0}" != "1" ]]; then
    rm -rf "$TMP_DIR"
  else
    echo "Arquivos temporários preservados em: $TMP_DIR"
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

"$BACKEND_DIR/scripts/migrate-postgres.sh"
# Reaplicar para comprovar que versões registradas são ignoradas com segurança.
"$BACKEND_DIR/scripts/migrate-postgres.sh"
"$BACKEND_DIR/scripts/build-war.sh"
mapfile -t WAR_LIBS < <(jar tf "$BACKEND_DIR/build/apo2.war" \
  | grep -E '^WEB-INF/lib/[^/]+\.jar$' | sed 's#^WEB-INF/lib/##' | sort)
if [[ "${#WAR_LIBS[@]}" -ne 2 || ! "${WAR_LIBS[0]}" =~ ^gson-[0-9].*\.jar$ \
  || ! "${WAR_LIBS[1]}" =~ ^postgresql-[0-9].*\.jar$ ]]; then
  printf 'Dependências inesperadas no WAR: %s\n' "${WAR_LIBS[*]:-(nenhuma)}" >&2
  exit 1
fi
printf 'war_dependencies=passed (%s)\n' "${WAR_LIBS[*]}"

mkdir -p "$CATALINA_BASE" "$CATALINA_BASE/webapps" "$CATALINA_BASE/logs" \
  "$CATALINA_BASE/temp" "$CATALINA_BASE/work"
cp -a "$TOMCAT_HOME/conf" "$CATALINA_BASE/conf"

# Compile e execute cada teste Java existente, inclusive o probe JDBC ZTF.
TEST_CLASSES="$TMP_DIR/test-classes"
mkdir -p "$TEST_CLASSES"
TEST_CLASSPATH="$BACKEND_DIR/build/webapp/WEB-INF/classes:$BACKEND_DIR/build/webapp/WEB-INF/lib/*:$TOMCAT_HOME/lib/servlet-api.jar"
find "$BACKEND_DIR/src/test/java" -type f -name '*.java' -print0 \
  | xargs -0 javac --release 21 -encoding UTF-8 -cp "$TEST_CLASSPATH" -d "$TEST_CLASSES"
while IFS= read -r -d '' test_file; do
  relative="${test_file#"$BACKEND_DIR/src/test/java/"}"
  test_class="${relative%.java}"
  test_class="${test_class//\//.}"
  if [[ "$test_class" == "apo2.PostgresSmokeTest" ]]; then
    java -ea -cp "$TEST_CLASSES:$TEST_CLASSPATH" "$test_class" \
      "$BACKEND_DIR/src/main/webapp/WEB-INF/etc/config.example.json"
  else
    java -ea -cp "$TEST_CLASSES:$TEST_CLASSPATH" "$test_class"
  fi
done < <(find "$BACKEND_DIR/src/test/java" -type f -name '*.java' -print0 | sort -z)

# Usuário temporário de segundo perfil: senha derivada no formato usado pelo
# PasswordHasher.java (PBKDF2-HMAC-SHA256, 210000 iterações, salt individual).
TEST_USER_EMAIL="smoke-second-$(python3 - <<'PY'
import secrets
print(secrets.token_hex(8))
PY
)@apo2.local"
TEST_USER_HASH="$(python3 - <<'PY'
import base64
import hashlib
import secrets
password = b"Teste@apo2-2026!"
salt = secrets.token_bytes(16)
derived = hashlib.pbkdf2_hmac("sha256", password, salt, 210_000, dklen=32)
encode = lambda value: base64.urlsafe_b64encode(value).decode("ascii").rstrip("=")
print(f"pbkdf2-sha256$210000${encode(salt)}${encode(derived)}")
PY
)"
TEST_USER_ID="$(psql -X -A -tq -v ON_ERROR_STOP=1 \
  -c "INSERT INTO usuarios (nome, email, senha_hash, perfil, ativo) VALUES ('Smoke usuário temporário', '$TEST_USER_EMAIL', '$TEST_USER_HASH', 'USUARIO', TRUE) RETURNING id")"
if [[ ! "$TEST_USER_ID" =~ ^[0-9]+$ ]]; then
  echo "Não foi possível inserir o usuário temporário de teste" >&2
  exit 1
fi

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
BASE_URL="http://127.0.0.1:$PORT/apo2"

fail() {
  echo "$*" >&2
  if [[ -f "$TMP_DIR/tomcat.log" ]]; then cat "$TMP_DIR/tomcat.log" >&2; fi
  exit 1
}
assert_http() {
  local actual="$1" expected="$2" label="$3" body="${4:-}"
  if [[ "$actual" != "$expected" ]]; then
    [[ -z "$body" ]] || cat "$body" >&2
    fail "$label: esperado HTTP $expected, recebido $actual"
  fi
}
assert_json() {
  local body="$1" expected_status="$2" label="$3"
  python3 - "$body" "$expected_status" "$label" <<'PY'
import json
import pathlib
import sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert isinstance(payload, dict), (sys.argv[3], payload)
assert set(payload) == {"status", "message", "data"}, (sys.argv[3], payload)
assert payload["status"] in ("success", "error"), (sys.argv[3], payload)
assert payload["status"] == sys.argv[2], (sys.argv[3], payload)
assert isinstance(payload["message"], str) and payload["message"], (sys.argv[3], payload)
print(f"{sys.argv[3]}_json=passed")
PY
}
json_request() {
  local method="$1" url="$2" body_file="$3" output_file="$4" cookie_jar="${5:-}"
  local -a cookie_args=()
  if [[ -n "$cookie_jar" ]]; then cookie_args=(-b "$cookie_jar" -c "$cookie_jar"); fi
  if [[ "$method" == "GET" ]]; then
    curl -sS -o "$output_file" -w '%{http_code}' "${cookie_args[@]}" "$url"
  else
    curl -sS -o "$output_file" -w '%{http_code}' "${cookie_args[@]}" \
      -H 'Content-Type: application/json' -X "$method" --data-binary "@$body_file" "$url"
  fi
}

for _ in $(seq 1 60); do
  HTTP_CODE="$(curl -sS -o "$TMP_DIR/health.json" -w '%{http_code}' "$BASE_URL/api/health" 2>/dev/null || true)"
  if [[ "$HTTP_CODE" == "200" ]]; then break; fi
  if ! kill -0 "$TOMCAT_PID" 2>/dev/null; then fail "Tomcat terminou antes de responder"; fi
  sleep 1
done
assert_http "${HTTP_CODE:-}" 200 "GET /api/health" "$TMP_DIR/health.json"
assert_json "$TMP_DIR/health.json" success health
python3 - "$TMP_DIR/health.json" <<'PY'
import json, pathlib, sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload["data"]["status"] == "UP", payload
print("health_status=UP")
PY
APO2_BASE_URL="$BASE_URL" "$BACKEND_DIR/scripts/smoke-auth.sh"

# Confirma JSP de login, assets locais jQuery/Bootstrap e a proteção das views.
LOGIN_CODE="$(curl -sS -o "$TMP_DIR/login.html" -w '%{http_code}' "$BASE_URL/login")"
assert_http "$LOGIN_CODE" 200 "GET /login" "$TMP_DIR/login.html"
python3 - "$TMP_DIR/login.html" "$BASE_URL/login" <<'PY'
from html.parser import HTMLParser
from urllib.parse import urljoin, urlsplit
from urllib.request import urlopen
import sys
base = sys.argv[2]
class LocalAssets(HTMLParser):
    def __init__(self):
        super().__init__()
        self.paths = []
    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == "script" and attrs.get("src"):
            self.paths.append(attrs["src"])
        if tag == "link" and "stylesheet" in attrs.get("rel", "").split() and attrs.get("href"):
            self.paths.append(attrs["href"])
parser = LocalAssets()
with open(sys.argv[1], encoding="utf-8") as page:
    parser.feed(page.read())
assert parser.paths, "login.jsp não referencia assets"
resolved = []
for asset in parser.paths:
    url = urljoin(base, asset)
    parts = urlsplit(url)
    assert parts.netloc == urlsplit(base).netloc, f"asset externo: {asset}"
    with urlopen(url, timeout=8) as response:
        assert response.status == 200 and response.read(), (asset, response.status)
    resolved.append(parts.path)
for required in ("/assets/vendor/jquery.min.js", "/assets/vendor/bootstrap.bundle.min.js", "/assets/vendor/bootstrap.min.css"):
    assert any(path.endswith(required) for path in resolved), (required, resolved)
print(f"login_local_assets=passed ({len(resolved)} assets)")
PY
CHROMIUM="$(command -v chromium || command -v chromium-browser || command -v google-chrome || true)"
if [[ -n "$CHROMIUM" ]]; then
  DEPLOYED_APP="$CATALINA_BASE/webapps/apo2"
  [[ -d "$DEPLOYED_APP" ]] || fail "Tomcat não expandiu apo2.war para o teste AJAX real"
  cat >"$DEPLOYED_APP/smoke-ajax.jsp" <<'JSP'
<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><title>APO2 AJAX smoke</title></head>
<body><output id="result" data-state="waiting">Aguardando</output>
<script src="${pageContext.request.contextPath}/assets/vendor/jquery.min.js"></script>
<script>
$(function () {
  const context = '${pageContext.request.contextPath}';
  function fail(message) { $('#result').attr('data-state', 'failed').text(message); }
  $.ajax({url: context + '/api/auth/login', method: 'POST', contentType: 'application/json', dataType: 'json',
    data: JSON.stringify({email: 'admin@apo2.local', senha: 'Adm1n@APO2-2026'})
  }).done(function (login) {
    if (login.status !== 'success') { fail('login envelope inválido'); return; }
    $.getJSON(context + '/api/motoristas').done(function (rows) {
      if (rows.status !== 'success' || !Array.isArray(rows.data)) { fail('lista JSON inválida'); return; }
      $('#result').attr('data-state', 'passed').attr('data-api', 'json').text('motoristas=' + rows.data.length);
    }).fail(function () { fail('GET motoristas falhou'); });
  }).fail(function () { fail('login AJAX falhou'); });
});
</script></body></html>
JSP
  timeout 30s "$CHROMIUM" --headless --no-sandbox --disable-gpu --disable-dev-shm-usage \
    --user-data-dir="$TMP_DIR/chromium-profile" --virtual-time-budget=7000 --dump-dom \
    "$BASE_URL/smoke-ajax.jsp" >"$TMP_DIR/browser-dom.html" 2>"$TMP_DIR/chromium.log" || {
      cat "$TMP_DIR/chromium.log" >&2
      fail "Chromium não concluiu login e AJAX contra o backend"
    }
  grep -F 'data-state="passed"' "$TMP_DIR/browser-dom.html" >/dev/null \
    || { cat "$TMP_DIR/browser-dom.html" >&2; fail "Integração jQuery/API não chegou ao estado passed"; }
  grep -F 'data-api="json"' "$TMP_DIR/browser-dom.html" >/dev/null \
    || fail "Integração de frontend não confirmou o envelope JSON"
  echo "browser_jquery_backend=passed"
else
  echo "browser_jquery_backend=skipped_chromium_unavailable"
fi
WEBINF_CODE="$(curl -sS -o "$TMP_DIR/admin-jsp.html" -w '%{http_code}' "$BASE_URL/WEB-INF/views/admin.jsp")"
assert_http "$WEBINF_CODE" 404 "GET /WEB-INF/views/admin.jsp"
ADMIN_UI_ANON_CODE="$(curl -sS -o "$TMP_DIR/admin-anonymous.html" -w '%{http_code}' "$BASE_URL/admin")"
assert_http "$ADMIN_UI_ANON_CODE" 401 "GET /admin anônimo" "$TMP_DIR/admin-anonymous.html"

# Login inválido e acesso anônimo: também validam o envelope JSON textual.
printf '%s\n' '{"email":"invalido@apo2.local","senha":"senha-incorreta"}' >"$TMP_DIR/invalid-login.json"
INVALID_LOGIN_CODE="$(json_request POST "$BASE_URL/api/auth/login" "$TMP_DIR/invalid-login.json" "$TMP_DIR/invalid-login-response.json" "$TMP_DIR/invalid-login.cookies")"
assert_http "$INVALID_LOGIN_CODE" 401 "login inválido" "$TMP_DIR/invalid-login-response.json"
assert_json "$TMP_DIR/invalid-login-response.json" error invalid_login
ANON_DRIVER_CODE="$(json_request GET "$BASE_URL/api/motoristas" "" "$TMP_DIR/anonymous-drivers.json")"
assert_http "$ANON_DRIVER_CODE" 401 "GET /api/motoristas anônimo" "$TMP_DIR/anonymous-drivers.json"
assert_json "$TMP_DIR/anonymous-drivers.json" error anonymous_motoristas

cat >"$TMP_DIR/admin-login.json" <<'JSON'
{"email":"admin@apo2.local","senha":"Adm1n@APO2-2026"}
JSON
cat >"$TMP_DIR/user-login.json" <<'JSON'
{"email":"usuario@apo2.local","senha":"User@APO2-2026!"}
JSON
ADMIN_CODE="$(json_request POST "$BASE_URL/api/auth/login" "$TMP_DIR/admin-login.json" "$TMP_DIR/admin-login-response.json" "$TMP_DIR/admin.cookies")"
assert_http "$ADMIN_CODE" 200 "login Admin" "$TMP_DIR/admin-login-response.json"
assert_json "$TMP_DIR/admin-login-response.json" success admin_login
ADMIN_ID="$(python3 - "$TMP_DIR/admin-login-response.json" <<'PY'
import json, pathlib, sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload["data"]["usuario"]["perfil"] == "ADMIN", payload
assert payload["data"]["redirect"].endswith("/admin"), payload
print(payload["data"]["usuario"]["id"])
PY
)"
USER_CODE="$(json_request POST "$BASE_URL/api/auth/login" "$TMP_DIR/user-login.json" "$TMP_DIR/user-login-response.json" "$TMP_DIR/user.cookies")"
assert_http "$USER_CODE" 200 "login usuário comum" "$TMP_DIR/user-login-response.json"
assert_json "$TMP_DIR/user-login-response.json" success user_login
python3 - "$TMP_DIR/user-login-response.json" <<'PY'
import json, pathlib, sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload["data"]["usuario"]["perfil"] == "USUARIO", payload
assert payload["data"]["redirect"].endswith("/usuario"), payload
PY
ADMIN_UI_CODE="$(curl -sS -o "$TMP_DIR/admin-page.html" -w '%{http_code}' -b "$TMP_DIR/admin.cookies" "$BASE_URL/admin")"
assert_http "$ADMIN_UI_CODE" 200 "Admin abre sua JSP" "$TMP_DIR/admin-page.html"
grep -F 'id="adminApp"' "$TMP_DIR/admin-page.html" >/dev/null || fail "JSP Admin não foi renderizada"
USER_UI_CODE="$(curl -sS -o "$TMP_DIR/user-page.html" -w '%{http_code}' -b "$TMP_DIR/user.cookies" "$BASE_URL/usuario")"
assert_http "$USER_UI_CODE" 200 "Usuário abre sua JSP" "$TMP_DIR/user-page.html"
grep -F 'id="userApp"' "$TMP_DIR/user-page.html" >/dev/null || fail "JSP Usuário não foi renderizada"
USER_ADMIN_UI_CODE="$(curl -sS -o "$TMP_DIR/user-admin-page.json" -w '%{http_code}' -b "$TMP_DIR/user.cookies" "$BASE_URL/admin")"
assert_http "$USER_ADMIN_UI_CODE" 403 "Usuário não abre painel Admin" "$TMP_DIR/user-admin-page.json"

# Ambos os perfis autenticados consultam motoristas.
for role in admin user; do
  DRIVER_LIST_CODE="$(json_request GET "$BASE_URL/api/motoristas" "" "$TMP_DIR/$role-drivers.json" "$TMP_DIR/$role.cookies")"
  assert_http "$DRIVER_LIST_CODE" 200 "GET motoristas ($role)" "$TMP_DIR/$role-drivers.json"
  assert_json "$TMP_DIR/$role-drivers.json" success "${role}_motoristas"
  python3 - "$TMP_DIR/$role-drivers.json" <<'PY'
import json, pathlib, sys
assert isinstance(json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))["data"], list)
PY
done

TEST_SUFFIX="$(python3 - <<'PY'
import secrets
print(secrets.token_hex(6))
PY
)"
TEST_CRUD_CPF="$(python3 - <<'PY'
import secrets
print(f"{secrets.randbelow(10**11):011d}")
PY
)"
TEST_DOMAIN_CPF="$(python3 - <<'PY'
import secrets
print(f"{secrets.randbelow(10**11):011d}")
PY
)"
TEST_UI_CPF="$(python3 - <<'PY'
import secrets
print(f"{secrets.randbelow(10**11):011d}")
PY
)"
TEST_UI_NAME="Smoke UI $TEST_SUFFIX"
TEST_UI_UPDATED_NAME="Smoke UI atualizado $TEST_SUFFIX"
TEST_UI_FILE_NAME="smoke-ui-$TEST_SUFFIX.pdf"
cat >"$TMP_DIR/crud-driver.json" <<JSON
{"nome":"Smoke CRUD $TEST_SUFFIX","cpf":"$TEST_CRUD_CPF"}
JSON
DRIVER_URL="$BASE_URL/api/motoristas"
CREATE_DRIVER_CODE="$(json_request POST "$DRIVER_URL" "$TMP_DIR/crud-driver.json" "$TMP_DIR/create-driver.json" "$TMP_DIR/admin.cookies")"
assert_http "$CREATE_DRIVER_CODE" 201 "Admin cria motorista" "$TMP_DIR/create-driver.json"
assert_json "$TMP_DIR/create-driver.json" success admin_create_driver
CRUD_DRIVER_ID="$(python3 - "$TMP_DIR/create-driver.json" "$TEST_CRUD_CPF" <<'PY'
import json, pathlib, sys
row = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))["data"]
assert str(row["cpf"]) == sys.argv[2], row
print(row["id"])
PY
)"
cat >"$TMP_DIR/forbidden-driver.json" <<JSON
{"nome":"Não autorizado $TEST_SUFFIX","cpf":"$TEST_DOMAIN_CPF"}
JSON
USER_CREATE_CODE="$(json_request POST "$DRIVER_URL" "$TMP_DIR/forbidden-driver.json" "$TMP_DIR/user-create-driver.json" "$TMP_DIR/user.cookies")"
assert_http "$USER_CREATE_CODE" 403 "Usuário tenta POST motoristas" "$TMP_DIR/user-create-driver.json"
assert_json "$TMP_DIR/user-create-driver.json" error user_post_forbidden
USER_UPDATE_CODE="$(json_request PUT "$DRIVER_URL/$CRUD_DRIVER_ID" "$TMP_DIR/forbidden-driver.json" "$TMP_DIR/user-update-driver.json" "$TMP_DIR/user.cookies")"
assert_http "$USER_UPDATE_CODE" 403 "Usuário tenta PUT motorista" "$TMP_DIR/user-update-driver.json"
assert_json "$TMP_DIR/user-update-driver.json" error user_put_forbidden
USER_DELETE_CODE="$(curl -sS -o "$TMP_DIR/user-delete-driver.json" -w '%{http_code}' -b "$TMP_DIR/user.cookies" -c "$TMP_DIR/user.cookies" -X DELETE "$DRIVER_URL/$CRUD_DRIVER_ID")"
assert_http "$USER_DELETE_CODE" 403 "Usuário tenta DELETE motorista" "$TMP_DIR/user-delete-driver.json"
assert_json "$TMP_DIR/user-delete-driver.json" error user_delete_forbidden
cat >"$TMP_DIR/update-driver.json" <<JSON
{"nome":"Smoke CRUD atualizado $TEST_SUFFIX","cpf":"$TEST_CRUD_CPF"}
JSON
UPDATE_DRIVER_CODE="$(json_request PUT "$DRIVER_URL/$CRUD_DRIVER_ID" "$TMP_DIR/update-driver.json" "$TMP_DIR/update-driver-response.json" "$TMP_DIR/admin.cookies")"
assert_http "$UPDATE_DRIVER_CODE" 200 "Admin atualiza motorista" "$TMP_DIR/update-driver-response.json"
assert_json "$TMP_DIR/update-driver-response.json" success admin_update_driver
python3 - "$TMP_DIR/update-driver-response.json" "$TEST_CRUD_CPF" <<'PY'
import json, pathlib, sys
row = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))["data"]
assert row["nome"].startswith("Smoke CRUD atualizado ") and str(row["cpf"]) == sys.argv[2], row
PY
DELETE_DRIVER_CODE="$(curl -sS -o "$TMP_DIR/delete-driver.json" -w '%{http_code}' -b "$TMP_DIR/admin.cookies" -c "$TMP_DIR/admin.cookies" -X DELETE "$DRIVER_URL/$CRUD_DRIVER_ID")"
assert_http "$DELETE_DRIVER_CODE" 200 "Admin exclui motorista" "$TMP_DIR/delete-driver.json"
assert_json "$TMP_DIR/delete-driver.json" success admin_delete_driver

# Motorista próprio para anexos e solicitação; excluído pelo trap após limpar FKs.
cat >"$TMP_DIR/domain-driver.json" <<JSON
{"nome":"Smoke domínio $TEST_SUFFIX","cpf":"$TEST_DOMAIN_CPF"}
JSON
DOMAIN_DRIVER_CODE="$(json_request POST "$DRIVER_URL" "$TMP_DIR/domain-driver.json" "$TMP_DIR/domain-driver-response.json" "$TMP_DIR/admin.cookies")"
assert_http "$DOMAIN_DRIVER_CODE" 201 "Admin cria motorista para domínio" "$TMP_DIR/domain-driver-response.json"
assert_json "$TMP_DIR/domain-driver-response.json" success domain_create_driver
DOMAIN_DRIVER_ID="$(python3 - "$TMP_DIR/domain-driver-response.json" "$TEST_DOMAIN_CPF" <<'PY'
import json, pathlib, sys
row = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))["data"]
assert str(row["cpf"]) == sys.argv[2], row
print(row["id"])
PY
)"

if [[ -n "$CHROMIUM" ]]; then
  cat >"$CATALINA_BASE/webapps/apo2/smoke-admin-ui.jsp" <<'JSP'
<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><title>APO2 Admin UI smoke</title></head><body>
<div id="adminApp" data-context-path="${pageContext.request.contextPath}">
  <span id="adminUser"></span><div id="adminFeedback" class="d-none"></div>
  <table><tbody id="driverTableBody"></tbody></table>
  <h2 id="driverFormTitle"></h2>
  <form id="driverForm"><input id="driverId"><input id="driverName"><input id="driverCpf">
    <button id="saveDriver" type="submit">Salvar</button><button id="cancelEdit" type="button">Cancelar</button>
  </form>
  <button id="refreshDrivers" type="button">Atualizar</button><button id="logoutButton" type="button">Sair</button>
  <div id="attachmentLists"></div>
</div>
<div id="smokeConfig" data-name="__TEST_UI_NAME__" data-updated="__TEST_UI_UPDATED_NAME__"
     data-cpf="__TEST_UI_CPF__" data-driver-id="__DOMAIN_DRIVER_ID__" data-file="__TEST_UI_FILE_NAME__"></div>
<output id="result" data-state="waiting">Aguardando</output>
<script src="${pageContext.request.contextPath}/assets/vendor/jquery.min.js"></script>
<script>
(function () {
  const context = $('#adminApp').data('context-path');
  const config = $('#smokeConfig').data();
  const output = $('#result');
  function waitFor(predicate, label) {
    return new Promise(function (resolve, reject) {
      let attempts = 0;
      const timer = setInterval(function () {
        try {
          const value = predicate();
          if (value) { clearInterval(timer); resolve(value); return; }
        } catch (error) { clearInterval(timer); reject(error); return; }
        if (++attempts > 200) { clearInterval(timer); reject(new Error('timeout: ' + label)); }
      }, 100);
    });
  }
  function rowNamed(name) {
    return $('#driverTableBody tr').filter(function () { return $(this).children().first().text() === name; }).first();
  }
  async function run() {
    try {
      const login = await $.ajax({url: context + '/api/auth/login', method: 'POST', contentType: 'application/json', dataType: 'json',
        data: JSON.stringify({email: 'admin@apo2.local', senha: 'Adm1n@APO2-2026'})});
      if (login.status !== 'success') throw new Error('login Admin falhou');
      await $.getScript(context + '/assets/js/admin.js');
      await waitFor(function () { return $('#driverTableBody tr[data-id]').length > 0; }, 'lista Admin carregada');
      $('#driverName').val(config.name);
      $('#driverCpf').val(config.cpf);
      $('#driverForm').trigger('submit');
      await waitFor(function () { return rowNamed(config.name).length > 0; }, 'criação pelo formulário Admin');
      rowNamed(config.name).find('[data-action="edit"]').trigger('click');
      if ($('#driverName').val() !== config.name || $('#driverFormTitle').text() !== 'Editar motorista') throw new Error('edição não carregou os dados');
      $('#driverName').val(config.updated);
      $('#driverForm').trigger('submit');
      await waitFor(function () { return rowNamed(config.updated).length > 0; }, 'edição pelo formulário Admin');
      const uploadForm = await waitFor(function () {
        return document.querySelector('.file-upload-form[data-driver-id="' + config.driverId + '"]');
      }, 'formulário FormData Admin');
      const transfer = new DataTransfer();
      transfer.items.add(new File(['%PDF-1.4\n% APO2 browser smoke\n%%EOF\n'], config.file, {type: 'application/pdf'}));
      uploadForm.querySelector('input[name="arquivo"]').files = transfer.files;
      $(uploadForm).trigger('submit');
      const link = await waitFor(function () {
        const form = document.querySelector('.file-upload-form[data-driver-id="' + config.driverId + '"]');
        if (!form) return null;
        const panel = form.closest('.card-body');
        return Array.from(panel.querySelectorAll('.attachment-list a')).find(function (item) { return item.textContent === config.file; });
      }, 'anexo listado após upload via FormData');
      const download = await fetch(link.href, {credentials: 'same-origin'});
      if (download.status !== 200 || (await download.arrayBuffer()).byteLength === 0) throw new Error('download protegido da UI falhou');
      window.confirm = function () { return true; };
      rowNamed(config.updated).find('[data-action="delete"]').trigger('click');
      await waitFor(function () { return rowNamed(config.updated).length === 0; }, 'exclusão pelo formulário Admin');
      output.attr('data-state', 'passed').attr('data-tests', 'crud,formdata,download').text('Admin UI passed');
    } catch (error) {
      output.attr('data-state', 'failed').text(String(error && (error.stack || error.message) || error));
    }
  }
  $(run);
})();
</script></body></html>
JSP
  python3 - "$CATALINA_BASE/webapps/apo2/smoke-admin-ui.jsp" "$TEST_UI_NAME" "$TEST_UI_UPDATED_NAME" "$TEST_UI_CPF" "$DOMAIN_DRIVER_ID" "$TEST_UI_FILE_NAME" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
for marker, value in zip(("__TEST_UI_NAME__", "__TEST_UI_UPDATED_NAME__", "__TEST_UI_CPF__", "__DOMAIN_DRIVER_ID__", "__TEST_UI_FILE_NAME__"), sys.argv[2:]):
    text = text.replace(marker, value)
path.write_text(text, encoding="utf-8")
PY
  timeout 45s "$CHROMIUM" --headless --no-sandbox --disable-gpu --disable-dev-shm-usage \
    --user-data-dir="$TMP_DIR/chromium-admin-profile" --virtual-time-budget=30000 --dump-dom \
    "$BASE_URL/smoke-admin-ui.jsp" >"$TMP_DIR/browser-admin-ui.html" 2>"$TMP_DIR/chromium-admin-ui.log" || {
      cat "$TMP_DIR/chromium-admin-ui.log" >&2
      fail "Chromium não concluiu os fluxos da interface Admin real"
    }
  grep -F 'data-state="passed"' "$TMP_DIR/browser-admin-ui.html" >/dev/null \
    || { cat "$TMP_DIR/browser-admin-ui.html" >&2; cat "$TMP_DIR/chromium-admin-ui.log" >&2; fail "CRUD/FormData/download da interface Admin não passou"; }
  grep -F 'data-tests="crud,formdata,download"' "$TMP_DIR/browser-admin-ui.html" >/dev/null \
    || fail "Interface Admin não confirmou os fluxos CRUD, FormData e download"
  echo "browser_admin_ui_crud_formdata_download=passed"

  cat >"$CATALINA_BASE/webapps/apo2/smoke-user-ui.jsp" <<'JSP'
<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><title>APO2 User UI smoke</title></head><body>
<div id="userApp" data-context-path="${pageContext.request.contextPath}">
  <span id="userName"></span><div id="userFeedback" class="d-none"></div>
  <div id="motoristaCards"></div><button id="refreshMotoristas" type="button">Atualizar</button>
  <form id="requestForm"><select id="requestDriver"><option value="">Selecione</option></select>
    <textarea id="requestPurpose"></textarea><button id="sendRequest" type="submit">Enviar solicitação</button></form>
  <button id="refreshRequests" type="button">Atualizar solicitações</button>
  <table><tbody id="requestTableBody"></tbody></table><button id="logoutButton" type="button">Sair</button>
</div>
<div id="smokeConfig" data-email="__TEST_USER_EMAIL__" data-driver-id="__DOMAIN_DRIVER_ID__" data-purpose="Smoke UI solicitação __TEST_SUFFIX__"></div>
<output id="result" data-state="waiting">Aguardando</output>
<script src="${pageContext.request.contextPath}/assets/vendor/jquery.min.js"></script>
<script>
(function () {
  const context = $('#userApp').data('context-path');
  const config = $('#smokeConfig').data();
  const output = $('#result');
  function waitFor(predicate, label) {
    return new Promise(function (resolve, reject) {
      let attempts = 0;
      const timer = setInterval(function () {
        try {
          const value = predicate();
          if (value) { clearInterval(timer); resolve(value); return; }
        } catch (error) { clearInterval(timer); reject(error); return; }
        if (++attempts > 200) { clearInterval(timer); reject(new Error('timeout: ' + label)); }
      }, 100);
    });
  }
  async function run() {
    try {
      const login = await $.ajax({url: context + '/api/auth/login', method: 'POST', contentType: 'application/json', dataType: 'json',
        data: JSON.stringify({email: config.email, senha: 'Teste@apo2-2026!'})});
      if (login.status !== 'success') throw new Error('login Usuário falhou');
      await $.getScript(context + '/assets/js/usuario.js');
      await waitFor(function () {
        return $('#requestDriver option').filter(function () { return this.value === String(config.driverId); }).length > 0;
      }, 'lista de motoristas na interface Usuário');
      $('#requestDriver').val(String(config.driverId));
      $('#requestPurpose').val(config.purpose);
      $('#requestForm').trigger('submit');
      await waitFor(function () {
        return $('#requestTableBody tr').toArray().some(function (row) { return $(row).text().includes(config.purpose); });
      }, 'solicitação listada pela interface Usuário');
      output.attr('data-state', 'passed').attr('data-tests', 'request-create,request-list').text('User UI passed');
    } catch (error) {
      output.attr('data-state', 'failed').text(String(error && (error.stack || error.message) || error));
    }
  }
  $(run);
})();
</script></body></html>
JSP
  python3 - "$CATALINA_BASE/webapps/apo2/smoke-user-ui.jsp" "$TEST_USER_EMAIL" "$DOMAIN_DRIVER_ID" "$TEST_SUFFIX" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
for marker, value in zip(("__TEST_USER_EMAIL__", "__DOMAIN_DRIVER_ID__", "__TEST_SUFFIX__"), sys.argv[2:]):
    text = text.replace(marker, value)
path.write_text(text, encoding="utf-8")
PY
  timeout 45s "$CHROMIUM" --headless --no-sandbox --disable-gpu --disable-dev-shm-usage \
    --user-data-dir="$TMP_DIR/chromium-user-profile" --virtual-time-budget=30000 --dump-dom \
    "$BASE_URL/smoke-user-ui.jsp" >"$TMP_DIR/browser-user-ui.html" 2>"$TMP_DIR/chromium-user-ui.log" || {
      cat "$TMP_DIR/chromium-user-ui.log" >&2
      fail "Chromium não concluiu os fluxos da interface Usuário real"
    }
  grep -F 'data-state="passed"' "$TMP_DIR/browser-user-ui.html" >/dev/null \
    || { cat "$TMP_DIR/browser-user-ui.html" >&2; cat "$TMP_DIR/chromium-user-ui.log" >&2; fail "criação/listagem de solicitação na interface Usuário não passou"; }
  grep -F 'data-tests="request-create,request-list"' "$TMP_DIR/browser-user-ui.html" >/dev/null \
    || fail "Interface Usuário não confirmou criação e listagem da solicitação"
  echo "browser_user_ui_request_create_list=passed"
else
  echo "browser_admin_ui_crud_formdata_download=skipped_chromium_unavailable"
  echo "browser_user_ui_request_create_list=skipped_chromium_unavailable"
fi

python3 - "$TMP_DIR/valid.pdf" "$TMP_DIR/invalid.txt" <<'PY'
import pathlib, sys
pathlib.Path(sys.argv[1]).write_bytes(b"%PDF-1.4\n% APO2 smoke fixture\n1 0 obj\n<< /Type /Catalog >>\nendobj\n%%EOF\n")
pathlib.Path(sys.argv[2]).write_bytes(b"this is plain text, not an allowed document\n")
PY
UPLOAD_CODE="$(curl -sS -o "$TMP_DIR/upload-response.json" -w '%{http_code}' \
  -b "$TMP_DIR/admin.cookies" -c "$TMP_DIR/admin.cookies" \
  -F "motoristaId=$DOMAIN_DRIVER_ID" -F "arquivo=@$TMP_DIR/valid.pdf;type=application/pdf" \
  "$BASE_URL/api/arquivos")"
assert_http "$UPLOAD_CODE" 201 "upload PDF válido" "$TMP_DIR/upload-response.json"
assert_json "$TMP_DIR/upload-response.json" success upload_pdf
FILE_ID="$(python3 - "$TMP_DIR/upload-response.json" "$DOMAIN_DRIVER_ID" <<'PY'
import json, pathlib, sys
row = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))["data"]
assert str(row["motoristaId"]) == sys.argv[2], row
assert row["mimeType"] == "application/pdf" and row["nome"] == "valid.pdf", row
print(row["id"])
PY
)"
STORAGE_KEY="$(psql -X -A -tq -v ON_ERROR_STOP=1 -c "SELECT storage_key FROM arquivos_motorista WHERE id = $FILE_ID")"
DIRECT_FILE_CODE="$(curl -sS -o /dev/null -w '%{http_code}' "$BASE_URL/$STORAGE_KEY" 2>/dev/null || true)"
assert_http "$DIRECT_FILE_CODE" 404 "arquivo não tem URL estática pública"
USER_UPLOAD_CODE="$(curl -sS -o "$TMP_DIR/user-upload-response.json" -w '%{http_code}' \
  -b "$TMP_DIR/user.cookies" -c "$TMP_DIR/user.cookies" \
  -F "motoristaId=$DOMAIN_DRIVER_ID" -F "arquivo=@$TMP_DIR/valid.pdf;type=application/pdf" \
  "$BASE_URL/api/arquivos")"
assert_http "$USER_UPLOAD_CODE" 403 "Usuário não envia anexos" "$TMP_DIR/user-upload-response.json"
assert_json "$TMP_DIR/user-upload-response.json" error user_upload_forbidden
DOWNLOAD_ANON_CODE="$(curl -sS -o "$TMP_DIR/download-anonymous.json" -w '%{http_code}' "$BASE_URL/api/arquivos/$FILE_ID")"
assert_http "$DOWNLOAD_ANON_CODE" 401 "download anônimo" "$TMP_DIR/download-anonymous.json"
assert_json "$TMP_DIR/download-anonymous.json" error anonymous_download
DOWNLOAD_CODE="$(curl -sS -o "$TMP_DIR/downloaded.pdf" -w '%{http_code}' -b "$TMP_DIR/admin.cookies" -c "$TMP_DIR/admin.cookies" "$BASE_URL/api/arquivos/$FILE_ID")"
assert_http "$DOWNLOAD_CODE" 200 "download PDF autenticado" "$TMP_DIR/downloaded.pdf"
cmp -s "$TMP_DIR/valid.pdf" "$TMP_DIR/downloaded.pdf" || fail "Bytes do download diferem do PDF enviado"
USER_DOWNLOAD_CODE="$(curl -sS -o "$TMP_DIR/user-downloaded.pdf" -w '%{http_code}' -b "$TMP_DIR/user.cookies" -c "$TMP_DIR/user.cookies" "$BASE_URL/api/arquivos/$FILE_ID")"
assert_http "$USER_DOWNLOAD_CODE" 200 "Usuário autenticado baixa anexo" "$TMP_DIR/user-downloaded.pdf"
cmp -s "$TMP_DIR/valid.pdf" "$TMP_DIR/user-downloaded.pdf" || fail "Bytes do download do usuário diferem do PDF enviado"
USER_FILE_LIST_CODE="$(json_request GET "$BASE_URL/api/arquivos?motoristaId=$DOMAIN_DRIVER_ID" "" "$TMP_DIR/user-file-list.json" "$TMP_DIR/user.cookies")"
assert_http "$USER_FILE_LIST_CODE" 200 "Usuário consulta metadados de anexo" "$TMP_DIR/user-file-list.json"
python3 - "$TMP_DIR/user-file-list.json" "$FILE_ID" <<'PY'
import json, pathlib, sys
rows = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))["data"]
assert any(str(row["id"]) == sys.argv[2] for row in rows), rows
PY
echo "protected_download_bytes=passed"
INVALID_UPLOAD_CODE="$(curl -sS -o "$TMP_DIR/invalid-upload-response.json" -w '%{http_code}' \
  -b "$TMP_DIR/admin.cookies" -c "$TMP_DIR/admin.cookies" \
  -F "motoristaId=$DOMAIN_DRIVER_ID" -F "arquivo=@$TMP_DIR/invalid.txt;type=text/plain" \
  "$BASE_URL/api/arquivos")"
assert_http "$INVALID_UPLOAD_CODE" 400 "upload de tipo inválido" "$TMP_DIR/invalid-upload-response.json"
assert_json "$TMP_DIR/invalid-upload-response.json" error invalid_upload_type
python3 - "$TMP_DIR/oversized.pdf" <<'PY'
import pathlib, sys
pathlib.Path(sys.argv[1]).write_bytes(b"%PDF-1.4\n" + b"x" * (10 * 1024 * 1024))
PY
OVERSIZE_UPLOAD_CODE="$(curl --max-time 90 -sS -o "$TMP_DIR/oversize-upload-response.json" -w '%{http_code}' \
  -b "$TMP_DIR/admin.cookies" -c "$TMP_DIR/admin.cookies" \
  -F "motoristaId=$DOMAIN_DRIVER_ID" -F "arquivo=@$TMP_DIR/oversized.pdf;type=application/pdf" \
  "$BASE_URL/api/arquivos")"
assert_http "$OVERSIZE_UPLOAD_CODE" 413 "upload acima de 10 MiB" "$TMP_DIR/oversize-upload-response.json"
assert_json "$TMP_DIR/oversize-upload-response.json" error oversize_upload

# O userId enviado diverge do proprietário autenticado e deve ser ignorado.
cat >"$TMP_DIR/create-request.json" <<JSON
{"motoristaId":$DOMAIN_DRIVER_ID,"finalidade":"Smoke de ownership $TEST_SUFFIX","userId":$ADMIN_ID}
JSON
REQUEST_CREATE_CODE="$(json_request POST "$BASE_URL/api/solicitacoes-liberacao" "$TMP_DIR/create-request.json" "$TMP_DIR/request-create-response.json" "$TMP_DIR/user.cookies")"
assert_http "$REQUEST_CREATE_CODE" 201 "Usuário cria solicitação" "$TMP_DIR/request-create-response.json"
assert_json "$TMP_DIR/request-create-response.json" success user_create_request
REQUEST_ID="$(python3 - "$TMP_DIR/request-create-response.json" "$DOMAIN_DRIVER_ID" "$TEST_SUFFIX" <<'PY'
import json, pathlib, sys
row = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))["data"]
assert str(row["motoristaId"]) == sys.argv[2], row
assert row["status"] == "SOLICITADA" and row["criadaEm"], row
assert row["finalidade"] == "Smoke de ownership " + sys.argv[3], row
print(row["id"])
PY
)"
USER_READ_CODE="$(json_request GET "$BASE_URL/api/solicitacoes-liberacao/$REQUEST_ID" "" "$TMP_DIR/user-request-read.json" "$TMP_DIR/user.cookies")"
assert_http "$USER_READ_CODE" 200 "Usuário lê própria solicitação" "$TMP_DIR/user-request-read.json"
assert_json "$TMP_DIR/user-request-read.json" success user_read_own_request
USER_LIST_CODE="$(json_request GET "$BASE_URL/api/solicitacoes-liberacao" "" "$TMP_DIR/user-request-list.json" "$TMP_DIR/user.cookies")"
assert_http "$USER_LIST_CODE" 200 "Usuário lista próprias solicitações" "$TMP_DIR/user-request-list.json"
assert_json "$TMP_DIR/user-request-list.json" success user_list_own_requests
python3 - "$TMP_DIR/user-request-list.json" "$REQUEST_ID" <<'PY'
import json, pathlib, sys
rows = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))["data"]
assert any(str(row.get("id")) == sys.argv[2] for row in rows), rows
PY

cat >"$TMP_DIR/second-user-login.json" <<JSON
{"email":"$TEST_USER_EMAIL","senha":"Teste@apo2-2026!"}
JSON
SECOND_LOGIN_CODE="$(json_request POST "$BASE_URL/api/auth/login" "$TMP_DIR/second-user-login.json" "$TMP_DIR/second-user-login-response.json" "$TMP_DIR/second-user.cookies")"
assert_http "$SECOND_LOGIN_CODE" 200 "login segundo usuário temporário" "$TMP_DIR/second-user-login-response.json"
assert_json "$TMP_DIR/second-user-login-response.json" success second_user_login
python3 - "$TMP_DIR/second-user-login-response.json" <<'PY'
import json, pathlib, sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload["data"]["usuario"]["perfil"] == "USUARIO", payload
PY
SECOND_READ_CODE="$(json_request GET "$BASE_URL/api/solicitacoes-liberacao/$REQUEST_ID" "" "$TMP_DIR/second-user-request-read.json" "$TMP_DIR/second-user.cookies")"
assert_http "$SECOND_READ_CODE" 404 "Segundo usuário não lê solicitação alheia" "$TMP_DIR/second-user-request-read.json"
assert_json "$TMP_DIR/second-user-request-read.json" error second_user_foreign_request
SECOND_LIST_CODE="$(json_request GET "$BASE_URL/api/solicitacoes-liberacao" "" "$TMP_DIR/second-user-request-list.json" "$TMP_DIR/second-user.cookies")"
assert_http "$SECOND_LIST_CODE" 200 "Segundo usuário lista suas solicitações" "$TMP_DIR/second-user-request-list.json"
assert_json "$TMP_DIR/second-user-request-list.json" success second_user_request_list
python3 - "$TMP_DIR/second-user-request-list.json" "$REQUEST_ID" <<'PY'
import json, pathlib, sys
rows = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))["data"]
assert all(str(row.get("id")) != sys.argv[2] for row in rows), rows
PY

# HTTP cookiejars confirmam que logout invalida a sessão correspondente.
printf '%s\n' '{}' >"$TMP_DIR/logout.json"
for role in user admin second-user; do
  jar="$TMP_DIR/$role.cookies"
  LOGOUT_CODE="$(json_request POST "$BASE_URL/api/auth/logout" "$TMP_DIR/logout.json" "$TMP_DIR/$role-logout.json" "$jar")"
  assert_http "$LOGOUT_CODE" 200 "logout ($role)" "$TMP_DIR/$role-logout.json"
  assert_json "$TMP_DIR/$role-logout.json" success "${role}_logout"
  POST_LOGOUT_CODE="$(json_request GET "$BASE_URL/api/motoristas" "" "$TMP_DIR/$role-post-logout.json" "$jar")"
  assert_http "$POST_LOGOUT_CODE" 401 "sessão encerrada ($role)" "$TMP_DIR/$role-post-logout.json"
  assert_json "$TMP_DIR/$role-post-logout.json" error "${role}_post_logout"
done

printf 'HTTP smoke aprovado: saúde, JSP/assets, autenticação/sessões, autorização e CRUD de motoristas, ownership de solicitações e upload/download protegido. Tomcat port=%s\n' "$PORT"
